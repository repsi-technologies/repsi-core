import logging
from typing import List, Optional
from datetime import datetime, date, timedelta, timezone
import uuid
from fastapi import APIRouter, Depends, HTTPException, Query, UploadFile, File, Form, status
from fastapi.responses import Response
from urllib.parse import quote
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session
from starlette.concurrency import run_in_threadpool
from app.services.membership_lifecycle import workspace_today
from app.core.audit import record_audit
from app.core.rate_limit import enforce_rate_limit
from app.core.database import get_db
from app.models.finance import CashReconciliation, Payment, PaymentStatus, Invoice, Refund
from app.core.permissions import has_permission, require_permission
from app.models.user import User, Workspace
from app.models.member import Member, Membership
from app.services import finance_ops, membership_lifecycle
from app.schemas.finance import (
    FinancialMetrics, InvoiceResponse, PaymentCreate, PaymentResponse, ReconciliationClose, ReconciliationReopen,
    ReconciliationResponse, RefundCreate, RefundResponse,
)
from app.schemas.payment_settings import (
    PaymentSettingsSchema,
    PaymentSettingsUpdate,
    PaymentInstructionsResponse,
    PaymentSubmissionResponse,
    PaymentSubmissionReview,
)
from app.services.manual_payment import ManualPaymentService
from app.repositories.base import BaseTenantRepository
from app.repositories.finance import FinanceRepository
from app.middleware.tenant import get_current_tenant, TenantContext

router = APIRouter(prefix="/payments", tags=["Payments"])
logger = logging.getLogger(__name__)


def _attachment_headers(filename: str, inline: bool = False) -> dict:
    """Content-Disposition that is safe for any filename (RFC 5987) and never cached by shared caches."""
    disposition = "inline" if inline else "attachment"
    return {
        "Content-Disposition": f"{disposition}; filename*=UTF-8''{quote(filename or 'file')}",
        "Cache-Control": "private, no-store",
        "X-Content-Type-Options": "nosniff",
    }


@router.get("/", response_model=List[PaymentResponse])
def get_payments(
    member_id: Optional[str] = None,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db)
):
    repo = BaseTenantRepository[Payment](Payment, db, tenant.workspace_id)
    if tenant.role == "USER":
        # Members see only their own payments, matched by the account linked to their member record.
        m = db.query(Member).filter(
            Member.workspace_id == tenant.workspace_id, Member.user_id == tenant.user_id
        ).first()
        if not m:
            return []
        return db.query(Payment).filter(
            Payment.workspace_id == tenant.workspace_id,
            Payment.member_id == m.id
        ).order_by(Payment.paid_at.desc()).limit(200).all()
    if tenant.role == "TRAINER":
        raise HTTPException(status_code=403, detail="Trainers can't view payment records.")
    if member_id:
        return repo.scoped_query().filter(Payment.member_id == member_id).order_by(Payment.paid_at.desc()).limit(200).all()
    rows = (
        db.query(Payment, Member)
        .join(Member, Member.id == Payment.member_id)
        .filter(Payment.workspace_id == tenant.workspace_id, Member.workspace_id == tenant.workspace_id)
        .order_by(Payment.paid_at.desc()).limit(200).all()
    )
    out = []
    for payment, m in rows:
        item = PaymentResponse.model_validate(payment)
        item.member_name = f"{m.first_name} {m.last_name or ''}".strip()
        out.append(item)
    return out


@router.post("/", response_model=PaymentResponse, status_code=status.HTTP_201_CREATED)
def record_payment(
    data: PaymentCreate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db)
):
    if tenant.role not in ["OWNER", "ADMIN", "MANAGER", "STAFF", "SUPER_ADMIN"]:
        raise HTTPException(status_code=403, detail="Only gym staff or owners can record payments")
    member = db.query(Member).filter(
        Member.workspace_id == tenant.workspace_id, Member.id == data.member_id
    ).first()
    if not member:
        raise HTTPException(status_code=404, detail="Member not found")
    if data.membership_id:
        membership = db.query(Membership).filter(
            Membership.workspace_id == tenant.workspace_id,
            Membership.id == data.membership_id,
            Membership.member_id == member.id,
        ).first()
        if not membership:
            raise HTTPException(status_code=404, detail="Membership not found for this member")
        already_paid = membership_lifecycle.amount_paid(db, membership)
        remaining = round(max(0.0, (membership.price_paid or 0.0) - already_paid), 2)
        if data.amount > remaining + 1e-6:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
                detail=f"Amount exceeds remaining membership balance ({remaining:.2f}).",
            )

    ws = db.query(Workspace).filter(Workspace.id == tenant.workspace_id).first()
    currency = (data.currency or (ws.currency if ws else None) or "INR").upper()

    # Generate sequential/unique invoice number
    now = datetime.now(timezone.utc)
    inv_num = f"INV-{now.strftime('%Y%m')}-{uuid.uuid4().hex[:6].upper()}"
    
    invoice = Invoice(
        workspace_id=tenant.workspace_id,
        invoice_number=inv_num,
        member_id=data.member_id,
        membership_id=data.membership_id,
        subtotal=data.amount,
        tax_amount=0.0,
        total_amount=data.amount,
        status="paid",
        due_date=workspace_today(db, tenant.workspace_id),
        notes=f"Auto-generated receipt for {data.method.value.upper()} payment"
    )
    db.add(invoice)
    db.flush()

    repo = BaseTenantRepository[Payment](Payment, db, tenant.workspace_id)
    payment = repo.create(
        member_id=data.member_id,
        membership_id=data.membership_id,
        amount=data.amount,
        currency=currency,
        method=data.method,
        status=PaymentStatus.SUCCESS,
        transaction_ref=data.transaction_ref,
        invoice_id=invoice.id,
        paid_at=now,
        notes=data.notes,
        recorded_by_user_id=tenant.user_id,
    )
    invoice.amount_paid = data.amount
    finance_ops.on_payment_recorded(db, payment)
    db.commit()
    db.refresh(payment)
    return payment


@router.get("/summary", response_model=FinancialMetrics)
def get_financial_summary(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db)
):
    if tenant.role not in ["OWNER", "ADMIN", "STAFF", "SUPER_ADMIN"]:
        raise HTTPException(status_code=403, detail="Forbidden. Only staff/owners can view financial metrics.")

    repo = FinanceRepository(db, tenant.workspace_id)
    rev = repo.get_monthly_revenue()
    exp = repo.get_monthly_expenses()
    dues = finance_ops.outstanding_dues(db, tenant.workspace_id, membership_lifecycle.workspace_today(db, tenant.workspace_id))
    return FinancialMetrics(
        monthly_revenue=rev,
        monthly_expenses=exp,
        net_profit=rev - exp,
        pending_dues=round(sum(d["balance"] for d in dues), 2)
    )


def _format_invoice(inv: Invoice) -> InvoiceResponse:
    amount_paid = getattr(inv, "amount_paid", 0.0) or (inv.total_amount if inv.status == "paid" else 0.0)
    outstanding = max(0.0, round(inv.total_amount - amount_paid, 2))
    return InvoiceResponse(
        id=inv.id,
        workspace_id=inv.workspace_id,
        invoice_number=inv.invoice_number,
        member_id=inv.member_id,
        membership_id=getattr(inv, "membership_id", None),
        subtotal=inv.subtotal,
        tax_amount=inv.tax_amount,
        total_amount=inv.total_amount,
        amount_paid=amount_paid,
        outstanding_balance=outstanding,
        status=inv.status,
        due_date=inv.due_date,
        notes=inv.notes,
    )


@router.get("/invoices", response_model=List[InvoiceResponse])
def get_invoices(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db)
):
    repo = BaseTenantRepository[Invoice](Invoice, db, tenant.workspace_id)
    if tenant.role == "USER":
        # Members see only their own invoices, via the account link (matching on email/phone could
        # pick another member's record, e.g. NULL phone == NULL phone).
        from app.models.member import Member
        m = db.query(Member).filter(
            Member.workspace_id == tenant.workspace_id, Member.user_id == tenant.user_id,
        ).first()
        if not m:
            return []
        invoices = db.query(Invoice).filter(
            Invoice.workspace_id == tenant.workspace_id,
            Invoice.member_id == m.id
        ).order_by(Invoice.created_at.desc()).all()
        return [_format_invoice(inv) for inv in invoices]
    invoices = repo.get_multi(limit=50) or []
    return [_format_invoice(inv) for inv in invoices]


@router.get("/invoices/{invoice_id}", response_model=InvoiceResponse)
def get_invoice_by_id(
    invoice_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db)
):
    repo = BaseTenantRepository[Invoice](Invoice, db, tenant.workspace_id)
    inv = repo.get(invoice_id)
    if not inv or not _member_may_see_invoice(db, tenant, inv):
        raise HTTPException(status_code=404, detail="Invoice not found")
    return _format_invoice(inv)


def _member_may_see_invoice(db: Session, tenant: TenantContext, inv: Invoice) -> bool:
    """Members only reach their own invoices; other roles are scoped by workspace already."""
    if tenant.role != "USER":
        return True
    from app.models.member import Member
    own = db.query(Member.id).filter(Member.workspace_id == tenant.workspace_id,
                                     Member.user_id == tenant.user_id).first()
    return bool(own) and inv.member_id == own[0]


from pydantic import BaseModel
import hmac
import hashlib
import httpx
from app.core.config import settings
from app.models.finance import PaymentMethod


class CashfreeOrderRequest(BaseModel):
    amount: float
    currency: str = "INR"
    member_id: Optional[str] = None
    membership_id: Optional[str] = None
    notes: Optional[dict] = None
    customer_phone: Optional[str] = "9999999999"
    customer_email: Optional[str] = "billing@repsi.app"
    customer_name: Optional[str] = "Repsi Customer"


# Alias for backward compatibility
RazorpayOrderRequest = CashfreeOrderRequest


class CashfreeVerifyPayload(BaseModel):
    cashfree_order_id: Optional[str] = None
    order_id: Optional[str] = None
    cashfree_payment_id: Optional[str] = None
    payment_id: Optional[str] = None
    signature: Optional[str] = None
    razorpay_order_id: Optional[str] = None
    razorpay_payment_id: Optional[str] = None
    razorpay_signature: Optional[str] = None
    amount: float
    member_id: Optional[str] = None
    membership_id: Optional[str] = None


# Alias for backward compatibility
RazorpayVerifyPayload = CashfreeVerifyPayload


@router.post("/cashfree/create-order")
@router.post("/cashfree/order")
@router.post("/razorpay/create-order")
@router.post("/razorpay/order")
async def create_cashfree_order(
    payload: CashfreeOrderRequest,
    tenant: TenantContext = Depends(get_current_tenant),
):
    """Cashfree checkout stays disabled until orders are persisted and verified."""
    raise HTTPException(
        status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
        detail="Online payments are temporarily unavailable. Use the manual payment workflow.",
    )


# Alias function name
create_razorpay_order = create_cashfree_order


@router.post("/cashfree/verify")
@router.post("/razorpay/verify")
def verify_cashfree_payment(
    payload: CashfreeVerifyPayload,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db)
):
    """Never trust client supplied payment IDs or amounts as proof of payment."""
    raise HTTPException(
        status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
        detail="Online payment verification is unavailable. No payment was recorded.",
    )


# Alias function name
verify_razorpay_payment = verify_cashfree_payment


@router.post("/cashfree/webhook")
@router.post("/razorpay/webhook")
def cashfree_webhook(
    request_body: dict,
    db: Session = Depends(get_db)
):
    """Reject unverified callbacks until raw-body signature verification is wired."""
    raise HTTPException(
        status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
        detail="Online payment callbacks are disabled until signature verification is configured.",
    )


# Alias function name
razorpay_webhook = cashfree_webhook


# ─── OWNER MANUAL PAYMENT SETTINGS ──────────────────────────────────────────

@router.get("/settings", response_model=PaymentSettingsSchema)
def get_payment_settings(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Returns owner's configured manual payment methods (UPI, QR, Phone, Bank).
    """
    svc = ManualPaymentService(db, tenant.workspace_id)
    return svc.get_or_create_settings()


@router.put("/settings", response_model=PaymentSettingsSchema)
def update_payment_settings(
    data: PaymentSettingsUpdate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Update owner payment configuration. Restricted to OWNER, ADMIN, SUPER_ADMIN.
    """
    if tenant.role not in ["OWNER", "ADMIN", "SUPER_ADMIN"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only business owners or administrators can configure payment details.",
        )

    user = db.query(User).filter(User.id == tenant.user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    svc = ManualPaymentService(db, tenant.workspace_id)
    return svc.update_settings(user, data)


@router.post("/settings/qr-code", response_model=PaymentSettingsSchema)
async def upload_merchant_qr(
    file: UploadFile = File(...),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Upload merchant UPI / Bank QR image. Validates image type, size, and magic bytes.
    """
    if tenant.role not in ["OWNER", "ADMIN", "SUPER_ADMIN"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only business owners or administrators can upload merchant QR codes.",
        )

    user = db.query(User).filter(User.id == tenant.user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    file_bytes = await file.read()
    svc = ManualPaymentService(db, tenant.workspace_id)
    return svc.upload_merchant_qr(user, file_bytes, file.filename or "qr.png")


@router.delete("/settings/qr-code", response_model=PaymentSettingsSchema)
def delete_merchant_qr(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Removes merchant QR code.
    """
    if tenant.role not in ["OWNER", "ADMIN", "SUPER_ADMIN"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only business owners or administrators can modify merchant QR codes.",
        )

    user = db.query(User).filter(User.id == tenant.user_id).first()
    svc = ManualPaymentService(db, tenant.workspace_id)
    return svc.remove_merchant_qr(user)


@router.get("/settings/qr-code")
def get_merchant_qr_image(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Authenticated retrieval of the gym's merchant QR image.
    """
    svc = ManualPaymentService(db, tenant.workspace_id)
    data, filename, media_type = svc.get_qr_file()
    return Response(content=data, media_type=media_type, headers=_attachment_headers(filename, inline=True))


# ─── MEMBER PAYMENT INSTRUCTIONS & SUBMISSIONS ────────────────────────────

@router.get("/instructions", response_model=PaymentInstructionsResponse)
def get_general_payment_instructions(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Fetches general gym payment instructions, copyable UPI/bank details, QR code,
    and narration reference for the current workspace.
    """
    svc = ManualPaymentService(db, tenant.workspace_id)
    return svc.get_payment_instructions("general", tenant.user_id)


@router.get("/invoices/{invoice_id}/instructions", response_model=PaymentInstructionsResponse)
def get_invoice_payment_instructions(
    invoice_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Fetches exact payment instructions, copyable UPI/bank details, QR code,
    and unique transfer narration reference for an authorized invoice.
    """
    inv = db.query(Invoice).filter(Invoice.workspace_id == tenant.workspace_id, Invoice.id == invoice_id).first()
    if not inv or not _member_may_see_invoice(db, tenant, inv):
        raise HTTPException(status_code=404, detail="Invoice not found")
    svc = ManualPaymentService(db, tenant.workspace_id)
    return svc.get_payment_instructions(invoice_id, tenant.user_id)


@router.post("/submissions", response_model=PaymentSubmissionResponse, status_code=status.HTTP_201_CREATED)
async def submit_payment_receipt(
    invoice_id: str = Form(...),
    amount: float = Form(...),
    payment_method: str = Form("upi"),
    transaction_ref: Optional[str] = Form(None),
    payment_date: Optional[str] = Form(None),
    notes: Optional[str] = Form(None),
    receipt_file: UploadFile = File(...),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Member submits payment proof (receipt/screenshot) against their membership invoice.
    Validates invoice ownership, amount, file authenticity, and sets status to pending_review.
    """
    parsed_date = None
    if payment_date:
        try:
            parsed_date = datetime.fromisoformat(payment_date.replace("Z", "+00:00"))
        except Exception:
            parsed_date = datetime.now(timezone.utc)

    file_bytes = await receipt_file.read()
    proof_read = await run_in_threadpool(_read_proof_safely, db, tenant, file_bytes)
    svc = ManualPaymentService(db, tenant.workspace_id)
    sub = svc.submit_receipt(
        user_id=tenant.user_id,
        user_role=tenant.role or "USER",
        invoice_id=invoice_id,
        amount=amount,
        payment_method=payment_method,
        transaction_ref=transaction_ref,
        payment_date=parsed_date,
        notes=notes,
        file_bytes=file_bytes,
        original_filename=receipt_file.filename or "receipt.jpg",
        proof_read=proof_read,
    )
    return svc.get_submission(sub.id, tenant.user_id, tenant.role or "USER")


def _read_proof_safely(db: Session, tenant: TenantContext, file_bytes: bytes) -> Optional[dict]:
    """The screenshot's UTR and amount, or None. Never fails the upload: reading is a convenience."""
    from app.api.v1.ai import ai_context
    from app.services import proof_check

    if len(file_bytes) > 10 * 1024 * 1024:
        return None
    try:
        return proof_check.read_proof(db, ai_context(tenant, db), file_bytes)
    except Exception:  # noqa: BLE001 - a provider or parsing problem must not lose the member's proof
        logger.warning("Payment proof read failed", exc_info=True)
        db.rollback()
        return None


@router.post("/submissions/scan")
async def scan_payment_proof(
    receipt_file: UploadFile = File(...),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Reads the UTR, amount and date from a payment screenshot so the app can fill the proof form.
    Stores nothing; the screenshot goes only to the AI provider."""
    enforce_rate_limit(f"proof-scan:{tenant.user_id}", 20, 3600)
    file_bytes = await receipt_file.read()
    if len(file_bytes) > 10 * 1024 * 1024:
        raise HTTPException(status_code=413, detail="Receipt file exceeds maximum allowed size of 10MB.")
    read = await run_in_threadpool(_read_proof_safely, db, tenant, file_bytes)
    if read is None:
        return {"read": False, "utr": None, "amount": None, "paid_on": None, "status": None, "payee": None,
                "notice": "Couldn't read this screenshot. Type the UTR and amount instead."}
    return read


@router.get("/submissions", response_model=List[PaymentSubmissionResponse])
def list_payment_submissions(
    status: Optional[str] = Query(None),
    search: Optional[str] = Query(None),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=100),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Lists payment submissions. Members view their own history; owners/trainers view the review queue.
    """
    svc = ManualPaymentService(db, tenant.workspace_id)
    return svc.list_submissions(
        user_id=tenant.user_id,
        user_role=tenant.role or "USER",
        status_filter=status,
        search=search,
        skip=skip,
        limit=limit,
    )


@router.get("/submissions/{submission_id}", response_model=PaymentSubmissionResponse)
def get_payment_submission(
    submission_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    View individual payment submission details and status.
    """
    svc = ManualPaymentService(db, tenant.workspace_id)
    return svc.get_submission(submission_id, tenant.user_id, tenant.role or "USER")


@router.get("/submissions/{submission_id}/receipt")
def get_submission_receipt_file(
    submission_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Secure authenticated delivery of private receipt images or PDFs.
    Access restricted to the submitting member or authorized gym staff.
    """
    svc = ManualPaymentService(db, tenant.workspace_id)
    data, filename, media_type = svc.get_receipt_file(
        submission_id,
        tenant.user_id,
        tenant.role or "USER",
    )
    return Response(content=data, media_type=media_type, headers=_attachment_headers(filename, inline=True))


@router.post("/submissions/{submission_id}/approve", response_model=PaymentSubmissionResponse)
def approve_payment_submission(
    submission_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Atomically approve a submitted manual payment:
    1. Verifies reviewer permissions and tenant isolation.
    2. Updates submission status to 'approved'.
    3. Records payment entry in financial ledger.
    4. Marks invoice as 'paid'.
    5. Activates / restores member access.
    6. Logs audit trail and notifies member.
    """
    user = db.query(User).filter(User.id == tenant.user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="Reviewer user not found")

    svc = ManualPaymentService(db, tenant.workspace_id)
    svc.approve_submission(
        submission_id=submission_id,
        reviewer_user=user,
        reviewer_role=tenant.role or "STAFF",
    )
    return svc.get_submission(submission_id, tenant.user_id, tenant.role or "STAFF")


class BulkApproveRequest(BaseModel):
    submission_ids: List[str] = Field(min_length=1, max_length=100)


@router.post("/submissions/bulk-approve")
def bulk_approve_payment_submissions(
    data: BulkApproveRequest,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Approve several pending payment proofs at once. Each one is approved on its own (same checks,
    ledger entry, receipt and member message as a single approval); failures are reported, not fatal."""
    user = db.query(User).filter(User.id == tenant.user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="Reviewer user not found")
    svc = ManualPaymentService(db, tenant.workspace_id)
    approved, failed = [], []
    for sid in dict.fromkeys(data.submission_ids):
        try:
            svc.approve_submission(submission_id=sid, reviewer_user=user, reviewer_role=tenant.role or "STAFF")
            approved.append(sid)
        except HTTPException as exc:
            db.rollback()
            if exc.status_code == 403:
                raise
            failed.append({"id": sid, "error": exc.detail if isinstance(exc.detail, str) else "Could not approve"})
    return {"approved": approved, "failed": failed}


@router.post("/submissions/{submission_id}/reject", response_model=PaymentSubmissionResponse)
def reject_payment_submission(
    submission_id: str,
    payload: PaymentSubmissionReview,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """
    Rejects a submitted manual payment:
    1. Requires explicit rejection reason.
    2. Keeps invoice unpaid.
    3. Preserves member restrictions.
    4. Notifies member with rejection reason.
    """
    user = db.query(User).filter(User.id == tenant.user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="Reviewer user not found")

    svc = ManualPaymentService(db, tenant.workspace_id)
    svc.reject_submission(
        submission_id=submission_id,
        reviewer_user=user,
        reviewer_role=tenant.role or "STAFF",
        rejection_reason=payload.rejection_reason or "",
    )
    return svc.get_submission(submission_id, tenant.user_id, tenant.role or "STAFF")




# ─── Receipts, refunds, dues and day-end reconciliation ────────────────


def _payment_for_caller(db: Session, tenant: TenantContext, payment_id: str) -> Payment:
    payment = db.query(Payment).filter(Payment.workspace_id == tenant.workspace_id, Payment.id == payment_id).first()
    if payment is None:
        raise HTTPException(status_code=404, detail="Payment not found")
    if tenant.role == "USER":
        mine = db.query(Member.id).filter(Member.workspace_id == tenant.workspace_id, Member.user_id == tenant.user_id).first()
        if not mine or payment.member_id != mine[0]:
            raise HTTPException(status_code=404, detail="Payment not found")
    elif not has_permission(db, tenant, "payments.view"):
        raise HTTPException(status_code=403, detail="You don't have permission to view payments.")
    return payment


@router.get("/{payment_id}/receipt.pdf")
def download_receipt(payment_id: str, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """Printable PDF receipt (members get their own; staff with payments.view any)."""
    payment = _payment_for_caller(db, tenant, payment_id)
    if payment.status not in (PaymentStatus.SUCCESS, PaymentStatus.REFUNDED):
        raise HTTPException(status_code=409, detail="Receipts exist only for completed payments.")
    if not payment.receipt_number:
        finance_ops.assign_receipt_number(db, payment)
        db.commit()
    pdf = finance_ops.receipt_pdf(db, payment)
    return Response(content=pdf, media_type="application/pdf",
                    headers=_attachment_headers(f"{payment.receipt_number}.pdf"))


@router.get("/{payment_id}/refunds", response_model=List[RefundResponse])
def list_payment_refunds(payment_id: str, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    payment = _payment_for_caller(db, tenant, payment_id)
    return db.query(Refund).filter(Refund.payment_id == payment.id).order_by(Refund.processed_at).all()


@router.post("/{payment_id}/refunds", response_model=RefundResponse, status_code=status.HTTP_201_CREATED)
def create_refund(
    payment_id: str,
    data: RefundCreate,
    tenant: TenantContext = Depends(require_permission("payments.manage")),
    db: Session = Depends(get_db),
):
    payment = db.query(Payment).filter(Payment.workspace_id == tenant.workspace_id, Payment.id == payment_id).first()
    if payment is None:
        raise HTTPException(status_code=404, detail="Payment not found")
    method = payment.method.value if data.method == "original_method" and hasattr(payment.method, "value") else data.method
    refund = finance_ops.refund_payment(db, payment, data.amount, data.reason, method, tenant.user_id, data.reference)
    db.commit()
    db.refresh(refund)
    return refund


@router.get("/refunds/all", response_model=List[RefundResponse])
def list_refunds(
    start: Optional[date] = None,
    end: Optional[date] = None,
    tenant: TenantContext = Depends(require_permission("payments.view")),
    db: Session = Depends(get_db),
):
    q = db.query(Refund).filter(Refund.workspace_id == tenant.workspace_id)
    if start:
        q = q.filter(Refund.processed_at >= datetime.combine(start, datetime.min.time(), tzinfo=timezone.utc))
    if end:
        q = q.filter(Refund.processed_at < datetime.combine(end + timedelta(days=1), datetime.min.time(), tzinfo=timezone.utc))
    return q.order_by(Refund.processed_at.desc()).limit(500).all()


@router.get("/dues/outstanding")
def list_outstanding_dues(tenant: TenantContext = Depends(require_permission("payments.view")), db: Session = Depends(get_db)):
    items = finance_ops.outstanding_dues(db, tenant.workspace_id, membership_lifecycle.workspace_today(db, tenant.workspace_id))
    buckets: dict[str, float] = {}
    for d in items:
        buckets[d["age_bucket"]] = round(buckets.get(d["age_bucket"], 0) + d["balance"], 2)
    return {"total": round(sum(d["balance"] for d in items), 2), "by_age": buckets, "items": items}


class DuesReminderRequest(BaseModel):
    # Empty = every member who currently owes money (fee-exempt members never do).
    member_ids: List[str] = Field(default_factory=list, max_length=500)
    min_days_overdue: int = Field(0, ge=0, le=3650)
    # Only members of this section (e.g. "day_scholar"); empty = every section.
    member_category: Optional[str] = Field(None, pattern=r"^[a-z0-9_]{2,30}$")


@router.post("/dues/remind")
def remind_outstanding_dues(
    data: DuesReminderRequest,
    tenant: TenantContext = Depends(require_permission("payments.manage")),
    db: Session = Depends(get_db),
):
    """Queue a payment reminder (in-app, email, and WhatsApp where the gym linked an approved template)
    to members with outstanding dues. At most one reminder per member per day."""
    from app.services.notify import reach_report, safe_notify

    today = membership_lifecycle.workspace_today(db, tenant.workspace_id)
    wanted = set(data.member_ids)
    dedupe = f"manual:{today.isoformat()}"
    results: list[dict] = []
    owed: dict[str, dict] = {}
    for d in finance_ops.outstanding_dues(db, tenant.workspace_id, today):
        if (wanted and d["member_id"] not in wanted) or d["days_overdue"] < data.min_days_overdue:
            continue
        if data.member_category and d["member_category"] != data.member_category:
            continue
        row = owed.setdefault(d["member_id"], {"balance": 0.0, "due_date": d["due_date"]})
        row["balance"] = round(row["balance"] + d["balance"], 2)
        if d["due_date"] and (row["due_date"] is None or d["due_date"] < row["due_date"]):
            row["due_date"] = d["due_date"]
    members = {m.id: m for m in db.query(Member).filter(
        Member.workspace_id == tenant.workspace_id, Member.id.in_(list(owed) or ["-"])).all()}
    currency = finance_ops.workspace_currency(db, tenant.workspace_id)
    queued = already = 0
    for member_id, row in owed.items():
        member = members.get(member_id)
        if member is None:
            continue
        due = date.fromisoformat(row["due_date"]).strftime("%d %b %Y") if row["due_date"] else "now"
        written = safe_notify(db, member, "payment_due", dedupe, action_url="/member/payments",
                              variables={"amount": finance_ops.money(row["balance"], currency), "due_date": due})
        if written:
            queued += 1
        else:
            already += 1  # reminded earlier today: one reminder per member per day
        name = f"{member.first_name} {member.last_name or ''}".strip()
        results.append({"member_id": member_id, "name": name, "status": "sent" if written else "already_reminded_today",
                        **reach_report(db, member, "payment_due", dedupe)})
    # Members picked by hand who were not reminded, and why.
    for member_id in sorted(wanted - set(owed)):
        member = db.query(Member).filter(Member.workspace_id == tenant.workspace_id, Member.id == member_id).first()
        if member is None:
            reason = "not a member of this gym"
        elif getattr(member, "fee_exempt", False):
            reason = "pays no fee (fee-exempt section)"
        elif data.member_category and member.member_category != data.member_category:
            reason = "is in another section"
        elif data.min_days_overdue:
            reason = f"owes nothing overdue by {data.min_days_overdue}+ days"
        else:
            reason = "owes nothing right now"
        results.append({"member_id": member_id, "status": "skipped", "reason": reason,
                        "name": f"{member.first_name} {member.last_name or ''}".strip() if member else None})
    record_audit(db, tenant.workspace_id, tenant.user_id, "dues_reminders_sent", resource_type="payments",
                 details={"members": queued, "already_reminded": already, "selected": len(wanted),
                          "min_days_overdue": data.min_days_overdue, "member_category": data.member_category})
    db.commit()
    return {"queued": queued, "already_reminded_today": already,
            "skipped": max(0, len(wanted) - queued - already) if wanted else 0, "results": results}


@router.post("/dues/remind/test")
def test_dues_reminder(
    tenant: TenantContext = Depends(require_permission("payments.manage")),
    db: Session = Depends(get_db),
):
    """Sends the dues reminder to the person pressing the button (in-app), with sample values,
    so the owner sees exactly what members get and whether WhatsApp is ready. Messages no member."""
    from app.models.system import Notification
    from app.services.notify import preview_copy

    user = db.get(User, tenant.user_id)
    first = ((user.full_name or "").split() or ["there"])[0] if user else "there"
    sample = {"first_name": first, "amount": finance_ops.money(1500, finance_ops.workspace_currency(db, tenant.workspace_id)),
              "due_date": workspace_today(db, tenant.workspace_id).strftime("%d %b %Y")}
    preview = preview_copy(db, tenant.workspace_id, "payment_due", sample, getattr(user, "preferred_language", None))
    db.add(Notification(workspace_id=tenant.workspace_id, user_id=tenant.user_id,
                        title=f"[Test] {preview['subject']}"[:255], message=preview["body"], is_read=False))
    db.commit()
    return preview


@router.get("/reports/collections")
def collections_report(
    start: Optional[date] = None,
    end: Optional[date] = None,
    format: str = Query("json", pattern="^(json|csv)$"),
    tenant: TenantContext = Depends(require_permission("payments.view")),
    db: Session = Depends(get_db),
):
    """Daily collection report: each payment with who verified it, and totals per day, method,
    member category and approver. `format=csv` downloads it for the accounts office."""
    end = end or membership_lifecycle.workspace_today(db, tenant.workspace_id)
    start = start or end
    if start > end:
        raise HTTPException(status_code=422, detail="Start date must be on or before the end date.")
    if (end - start).days > 366:
        raise HTTPException(status_code=422, detail="Pick a range of one year or less.")
    report = finance_ops.collections_report(db, tenant.workspace_id, start, end)
    if format == "json":
        return report
    import csv
    import io

    out = io.StringIO()
    w = csv.writer(out)
    w.writerow(["Date", "Receipt", "Member", "Roll number", "Category", "Method", "Reference", "Amount", "Refunded",
                "Net", "Verified by"])
    for i in report["items"]:
        w.writerow([i["day"], i["receipt_number"] or "", i["member_name"], i["roll_number"] or "", i["member_category"],
                    i["method"], i["reference"] or "", i["amount"], i["refunded"], i["net"], i["verified_by"]])
    w.writerow([])
    w.writerow(["Total", "", "", "", "", "", "", "", "", report["total"], ""])
    return Response(content=out.getvalue(), media_type="text/csv",
                    headers=_attachment_headers(f"collections_{start.isoformat()}_{end.isoformat()}.csv"))


@router.get("/reconciliation/expected")
def reconciliation_expected(
    business_date: date,
    tenant: TenantContext = Depends(require_permission("payments.manage")),
    db: Session = Depends(get_db),
):
    expected = finance_ops.expected_collections(db, tenant.workspace_id, business_date)
    return {"business_date": business_date, "expected": expected, "total": round(sum(expected.values()), 2)}


@router.post("/reconciliation/close", response_model=ReconciliationResponse, status_code=status.HTTP_201_CREATED)
def reconciliation_close(
    data: ReconciliationClose,
    tenant: TenantContext = Depends(require_permission("payments.manage")),
    db: Session = Depends(get_db),
):
    if data.business_date > membership_lifecycle.workspace_today(db, tenant.workspace_id):
        raise HTTPException(status_code=422, detail="You can't close a future day.")
    rec = finance_ops.close_day(db, tenant.workspace_id, data.business_date, data.counted, tenant.user_id, data.notes)
    db.commit()
    db.refresh(rec)
    return rec


@router.post("/reconciliation/reopen", response_model=ReconciliationResponse)
def reconciliation_reopen(
    data: ReconciliationReopen,
    tenant: TenantContext = Depends(require_permission("payments.manage")),
    db: Session = Depends(get_db),
):
    rec = finance_ops.reopen_day(db, tenant.workspace_id, data.business_date, tenant.user_id, data.reason)
    db.commit()
    db.refresh(rec)
    return rec


@router.get("/reconciliation/history", response_model=List[ReconciliationResponse])
def reconciliation_history(
    start: Optional[date] = None,
    end: Optional[date] = None,
    tenant: TenantContext = Depends(require_permission("payments.view")),
    db: Session = Depends(get_db),
):
    q = db.query(CashReconciliation).filter(CashReconciliation.workspace_id == tenant.workspace_id)
    if start:
        q = q.filter(CashReconciliation.business_date >= start)
    if end:
        q = q.filter(CashReconciliation.business_date <= end)
    return q.order_by(CashReconciliation.business_date.desc(), CashReconciliation.closed_at.desc()).limit(400).all()
