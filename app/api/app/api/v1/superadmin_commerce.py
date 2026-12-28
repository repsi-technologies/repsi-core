"""
Super admin commerce: subscriptions, payments, refunds, manual activation/extension, coupons,
and the shop/affiliate extras (approval workflow, categories, partners, performance).

Card or bank details are never stored by REPSI (the gateway holds them), so nothing here can expose them.
"""
import json
import uuid
from datetime import datetime, timedelta, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from pydantic import BaseModel, Field, field_validator, model_validator
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.models.billing import (
    GymSubscription, PaymentStatus, SubscriptionAuditLog, SubscriptionPayment, SubscriptionPlan, SubscriptionStatus,
)
from app.models.platform_admin import AffiliatePartner, PlatformCoupon, PlatformCouponRedemption, PlatformSetting
from app.models.saas import SaasRefund
from app.models.shop import SponsoredOffer, SponsoredOfferClick
from app.models.user import User, Workspace
from app.api.v1.shop import CATEGORIES as BUILTIN_CATEGORIES
from app.services import platform_analytics as pa
from app.services import platform_metrics, saas_coupons
from app.services import superadmin_rbac as rbac
from app.services.billing import BillingService, invalidate_entitlements
from app.services.superadmin_rbac import AdminContext, audit, require

router = APIRouter(prefix="/superadmin/commerce", tags=["Super Admin · Commerce"])


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _st(v) -> str:
    return platform_metrics._status(v)


# ─── Subscriptions ────────────────────────────────────────────────────────

GROUPS = {"active": ("active", "grace_period", "past_due"), "trial": ("trialing",), "expired": ("expired", "suspended"),
          "cancelled": ("cancelled", "canceled")}


@router.get("/subscriptions")
def subscriptions(response: Response, group: Optional[Literal["active", "trial", "expired", "cancelled"]] = None,
                  q: Optional[str] = Query(None, max_length=100), plan: Optional[str] = None,
                  limit: int = Query(25, ge=1, le=200), offset: int = Query(0, ge=0),
                  ctx: AdminContext = Depends(require("billing.read")), db: Session = Depends(get_db)):
    stmt = (select(GymSubscription, Workspace, SubscriptionPlan).join(Workspace, Workspace.id == GymSubscription.workspace_id)
            .join(SubscriptionPlan, SubscriptionPlan.id == GymSubscription.plan_id))
    if group:
        stmt = stmt.where(GymSubscription.status.in_(GROUPS[group]))
    if plan:
        stmt = stmt.where(SubscriptionPlan.code == plan)
    if q:
        like = f"%{q.strip().lower()}%"
        stmt = stmt.where(or_(func.lower(Workspace.name).like(like), func.lower(Workspace.slug).like(like)))
    response.headers["X-Total-Count"] = str(db.scalar(select(func.count()).select_from(stmt.subquery())) or 0)
    counts = {g: db.scalar(select(func.count(GymSubscription.id)).where(GymSubscription.status.in_(s))) or 0 for g, s in GROUPS.items()}
    response.headers["X-Group-Counts"] = json.dumps(counts)
    rows = db.execute(stmt.order_by(GymSubscription.updated_at.desc()).offset(offset).limit(limit)).all()
    return [{"workspace_id": w.id, "gym_name": w.name, "slug": w.slug, "plan": p.name, "plan_code": p.code, "status": _st(s.status),
             "billing_cycle": _st(s.billing_cycle), "mrr": platform_metrics.subscription_mrr(s, p), "period_end": s.current_period_end,
             "trial_ends_at": s.trial_ends_at or s.trial_end, "complimentary": bool(s.is_complimentary),
             "cancel_at_period_end": bool(s.cancel_at_period_end), "updated_at": s.updated_at} for s, w, p in rows]


class ExtendBody(BaseModel):
    days: int = Field(ge=1, le=3650)
    reason: str = Field(min_length=5, max_length=500)
    mode: Literal["extend", "activate"] = "extend"


@router.post("/subscriptions/{workspace_id}/extend")
def extend_subscription(workspace_id: str, body: ExtendBody, ctx: AdminContext = Depends(require("billing.write")),
                        db: Session = Depends(get_db)):
    """Manually activates (or extends) a gym's paid period. Recorded in the audit log and the subscription's own history."""
    ws = db.get(Workspace, workspace_id)
    if ws is None:
        raise HTTPException(status_code=404, detail="Gym not found.")
    sub = BillingService.get_or_create_workspace_subscription(db, workspace_id)
    now = _now()
    before = {"status": _st(sub.status), "period_end": sub.current_period_end.isoformat() if sub.current_period_end else None}
    base = sub.current_period_end if sub.current_period_end and sub.current_period_end > now and _st(sub.status) in ("active", "grace_period") else now
    sub.current_period_end = base + timedelta(days=body.days)
    sub.current_period_start = sub.current_period_start or now
    sub.status = SubscriptionStatus.ACTIVE.value
    sub.suspended_at = sub.suspension_reason = None
    after = {"status": "active", "period_end": sub.current_period_end.isoformat()}
    db.add(SubscriptionAuditLog(id=str(uuid.uuid4()), workspace_id=workspace_id, actor_user_id=ctx.id,
                                action="manual_activation" if body.mode == "activate" else "manual_extension",
                                old_value=json.dumps(before), new_value=json.dumps(after), reason=body.reason))
    audit(db, ctx, "SUBSCRIPTION_MANUAL_EXTENSION", resource_type="gym", resource_id=workspace_id, before=before, after=after, note=body.reason)
    db.commit()
    invalidate_entitlements(workspace_id)
    return {"status": "active", "period_end": sub.current_period_end}


@router.get("/individual-subscriptions")
def individual_subscriptions(ctx: AdminContext = Depends(require("billing.read"))):
    """Individual (independent-mode) accounts do not have a paid plan yet; this reports that instead of inventing numbers."""
    return {"available": False, "note": "Independent fitness accounts are free today. Paid subscriptions are billed per gym workspace."}


# ─── Payments & refunds ───────────────────────────────────────────────────

@router.get("/payments")
def payments(response: Response, status: Optional[Literal["success", "failed", "pending", "refunded"]] = None,
             q: Optional[str] = Query(None, max_length=100), start: Optional[str] = None, end: Optional[str] = None,
             limit: int = Query(25, ge=1, le=200), offset: int = Query(0, ge=0),
             ctx: AdminContext = Depends(require("billing.read")), db: Session = Depends(get_db)):
    stmt = select(SubscriptionPayment, Workspace).outerjoin(Workspace, Workspace.id == SubscriptionPayment.workspace_id)
    if status:
        stmt = stmt.where(SubscriptionPayment.status == PaymentStatus(status))
    if q:
        like = f"%{q.strip().lower()}%"
        stmt = stmt.where(or_(func.lower(func.coalesce(Workspace.name, "")).like(like), func.lower(func.coalesce(SubscriptionPayment.cashfree_order_id, "")).like(like)))
    if start:
        stmt = stmt.where(SubscriptionPayment.created_at >= pa.parse_day(start, _now()))
    if end:
        stmt = stmt.where(SubscriptionPayment.created_at < pa.parse_day(end, _now()) + timedelta(days=1))
    response.headers["X-Total-Count"] = str(db.scalar(select(func.count()).select_from(stmt.subquery())) or 0)
    rows = db.execute(stmt.order_by(SubscriptionPayment.created_at.desc()).offset(offset).limit(limit)).all()
    return [{"id": p.id, "gym_name": w.name if w else "Deleted gym", "workspace_id": p.workspace_id, "amount": p.amount, "currency": p.currency,
             "status": _st(p.status), "method": p.payment_method or "unknown", "gateway": "Cashfree" if (p.cashfree_order_id or p.cashfree_payment_id) else "Manual",
             "order_ref": p.cashfree_order_id, "failure_reason": p.failure_reason if _st(p.status) == "failed" else None, "created_at": p.created_at}
            for p, w in rows]


@router.get("/payments/summary")
def payments_summary(days: int = Query(30, ge=1, le=365), ctx: AdminContext = Depends(require("billing.read")), db: Session = Depends(get_db)):
    since = _now() - timedelta(days=days)
    by = {_st(k): (int(c), float(a or 0)) for k, c, a in db.execute(
        select(SubscriptionPayment.status, func.count(SubscriptionPayment.id), func.sum(SubscriptionPayment.amount))
        .where(SubscriptionPayment.created_at >= since).group_by(SubscriptionPayment.status))}
    ok, bad = by.get("success", (0, 0.0)), by.get("failed", (0, 0.0))
    return {"days": days, "by_status": {k: {"count": c, "amount": round(a, 2)} for k, (c, a) in by.items()},
            "collected": round(ok[1], 2), "failure_rate_pct": round(100.0 * bad[0] / (ok[0] + bad[0]), 1) if (ok[0] + bad[0]) else 0.0,
            "currency": "INR"}


@router.get("/refunds")
def refunds(limit: int = Query(50, ge=1, le=200), ctx: AdminContext = Depends(require("billing.read")), db: Session = Depends(get_db)):
    """Refunds recorded from verified gateway events, plus legacy payments marked refunded."""
    out = []
    for r, w in db.execute(select(SaasRefund, Workspace).outerjoin(Workspace, Workspace.id == SaasRefund.workspace_id)
                           .order_by(SaasRefund.created_at.desc()).limit(limit)).all():
        out.append({"id": r.id, "gym_name": w.name if w else None, "amount": r.amount_minor / 100.0, "currency": r.currency, "status": r.status,
                    "provider": r.provider, "created_at": r.created_at})
    for p, w in db.execute(select(SubscriptionPayment, Workspace).outerjoin(Workspace, Workspace.id == SubscriptionPayment.workspace_id)
                           .where(SubscriptionPayment.status == PaymentStatus.REFUNDED).order_by(SubscriptionPayment.created_at.desc()).limit(limit)).all():
        out.append({"id": p.id, "gym_name": w.name if w else None, "amount": p.amount, "currency": p.currency, "status": "refunded",
                    "provider": "legacy", "created_at": p.created_at})
    out.sort(key=lambda r: r["created_at"], reverse=True)
    return out[:limit]


# ─── Coupons ──────────────────────────────────────────────────────────────

class CouponIn(BaseModel):
    code: str = Field(min_length=3, max_length=40, pattern=r"^[A-Za-z0-9_-]+$")
    description: Optional[str] = Field(default=None, max_length=255)
    percent_off: Optional[float] = Field(default=None, gt=0, le=100)
    amount_off_inr: Optional[float] = Field(default=None, gt=0, le=1_000_000)
    plan_codes: Optional[list[str]] = None
    max_redemptions: Optional[int] = Field(default=None, ge=1)
    valid_from: Optional[datetime] = None
    valid_until: Optional[datetime] = None
    is_active: bool = True

    @model_validator(mode="after")
    def _one_kind(self):
        if (self.percent_off is None) == (self.amount_off_inr is None):
            raise ValueError("Set either a percentage or a fixed amount off, not both.")
        if self.valid_from and self.valid_until and self.valid_until <= self.valid_from:
            raise ValueError("The end date must be after the start date.")
        return self


def _coupon(c: PlatformCoupon) -> dict:
    return {"id": c.id, "code": c.code, "description": c.description, "percent_off": c.percent_off, "amount_off_inr": c.amount_off_inr,
            "plan_codes": c.plan_codes, "max_redemptions": c.max_redemptions, "redeemed_count": c.redeemed_count,
            "valid_from": c.valid_from, "valid_until": c.valid_until, "is_active": c.is_active, "created_at": c.created_at}


def _naive(dt):
    return dt.astimezone(timezone.utc).replace(tzinfo=None) if dt is not None and dt.tzinfo else dt


@router.get("/coupons")
def list_coupons(ctx: AdminContext = Depends(require("billing.read")), db: Session = Depends(get_db)):
    return [_coupon(c) for c in db.scalars(select(PlatformCoupon).order_by(PlatformCoupon.created_at.desc()))]


@router.post("/coupons", status_code=201)
def create_coupon(data: CouponIn, ctx: AdminContext = Depends(require("billing.write")), db: Session = Depends(get_db)):
    code = data.code.upper()
    if db.query(PlatformCoupon).filter(func.upper(PlatformCoupon.code) == code).first():
        raise HTTPException(status_code=409, detail="This coupon code already exists.")
    c = PlatformCoupon(**{**data.model_dump(), "code": code, "valid_from": _naive(data.valid_from), "valid_until": _naive(data.valid_until)}, created_by=ctx.id)
    db.add(c)
    db.flush()
    audit(db, ctx, "COUPON_CREATED", resource_type="coupon", resource_id=c.id, after=_coupon(c))
    db.commit()
    return _coupon(c)


@router.patch("/coupons/{coupon_id}")
def update_coupon(coupon_id: str, data: dict, ctx: AdminContext = Depends(require("billing.write")), db: Session = Depends(get_db)):
    c = db.get(PlatformCoupon, coupon_id)
    if c is None:
        raise HTTPException(status_code=404, detail="Coupon not found.")
    allowed = {"description", "is_active", "max_redemptions", "valid_until", "plan_codes"}
    before = _coupon(c)
    for k, v in data.items():
        if k not in allowed:
            raise HTTPException(status_code=422, detail=f"'{k}' cannot be changed. Create a new coupon instead.")
        if k == "valid_until" and v:
            v = _naive(datetime.fromisoformat(str(v).replace("Z", "+00:00")))
        if k == "max_redemptions" and v is not None and (isinstance(v, bool) or not isinstance(v, int) or v < 1):
            raise HTTPException(status_code=422, detail="Total uses must be a whole number of 1 or more.")
        setattr(c, k, v)
    audit(db, ctx, "COUPON_UPDATED", resource_type="coupon", resource_id=c.id, before=before, after=_coupon(c))
    db.commit()
    return _coupon(c)


class ValidateBody(BaseModel):
    code: str
    plan_code: str


@router.post("/coupons/validate")
def validate_coupon(body: ValidateBody, ctx: AdminContext = Depends(require("billing.read")), db: Session = Depends(get_db)):
    """What a coupon takes off a plan's monthly price, by the same rules as checkout."""
    from app.models.saas import SaasPlan, SaasPlanPrice

    c = saas_coupons.find(db, body.code)
    plan = db.query(SaasPlan).filter_by(code=body.plan_code).first()
    row = db.query(SaasPlanPrice).filter_by(plan_id=plan.id, billing_cycle="monthly", currency="INR").first() if plan else None
    if c is None or row is None:
        raise HTTPException(status_code=404, detail="Coupon or plan not found.")
    why = saas_coupons.problem(db, c, plan.code)
    off = saas_coupons.discount_minor(c, row.amount_minor)
    return {"valid": why is None, "reasons": [why] if why else [], "price": row.amount_minor / 100, "discount": off / 100,
            "final": (row.amount_minor - off) / 100}


@router.get("/coupons/{coupon_id}/uses")
def coupon_uses(coupon_id: str, ctx: AdminContext = Depends(require("billing.read")), db: Session = Depends(get_db)):
    """Which gyms used a coupon, and what it took off."""
    rows = db.execute(select(PlatformCouponRedemption, Workspace).outerjoin(Workspace, Workspace.id == PlatformCouponRedemption.workspace_id)
                      .where(PlatformCouponRedemption.coupon_id == coupon_id).order_by(PlatformCouponRedemption.redeemed_at.desc()).limit(500)).all()
    return [{"gym_name": w.name if w else "Deleted gym", "workspace_id": r.workspace_id, "discount_minor": r.discount_minor,
             "redeemed_at": r.redeemed_at} for r, w in rows]


# ─── Shop: approval workflow, categories, partners, performance ───────────

def custom_categories(db: Session) -> list[str]:
    row = db.query(PlatformSetting).filter_by(key="shop_categories").first()
    try:
        return list(json.loads(row.value)) if row and row.value else []
    except ValueError:
        return []


@router.get("/shop/pending")
def pending_products(ctx: AdminContext = Depends(require("shop.read")), db: Session = Depends(get_db)):
    rows = db.scalars(select(SponsoredOffer).where(SponsoredOffer.approval_status == "pending").order_by(SponsoredOffer.created_at)).all()
    names = {u.id: u.full_name for u in db.scalars(select(User).where(User.id.in_({r.submitted_by_user_id for r in rows if r.submitted_by_user_id} or {"-"})))}
    return [{"id": o.id, "title": o.title, "partner_name": o.partner_name, "merchant": o.merchant, "category": o.category,
             "destination_url": o.destination_url, "submitted_by": names.get(o.submitted_by_user_id), "created_at": o.created_at} for o in rows]


class ReviewBody(BaseModel):
    decision: Literal["approve", "reject"]
    reason: Optional[str] = Field(default=None, max_length=300)


@router.post("/shop/offers/{offer_id}/review")
def review_product(offer_id: str, body: ReviewBody, ctx: AdminContext = Depends(require("shop.approve")), db: Session = Depends(get_db)):
    o = db.get(SponsoredOffer, offer_id)
    if o is None:
        raise HTTPException(status_code=404, detail="Product not found.")
    if o.approval_status != "pending":
        raise HTTPException(status_code=409, detail="This product is not waiting for approval.")
    if body.decision == "reject" and not (body.reason or "").strip():
        raise HTTPException(status_code=422, detail="A reason is required to reject a product.")
    o.approval_status = "approved" if body.decision == "approve" else "rejected"
    if body.decision == "reject":
        o.is_active = False
    audit(db, ctx, f"PRODUCT_{body.decision.upper()}D", resource_type="product", resource_id=o.id, after={"title": o.title, "status": o.approval_status}, note=body.reason)
    db.commit()
    return {"approval_status": o.approval_status}


class MerchBody(BaseModel):
    is_active: Optional[bool] = None
    is_featured: Optional[bool] = None
    rank: Optional[int] = Field(default=None, ge=0, le=10000)
    goal_tags: Optional[str] = Field(default=None, max_length=200)


@router.patch("/shop/offers/{offer_id}/merchandising")
def merchandising(offer_id: str, body: MerchBody, ctx: AdminContext = Depends(require("shop.write")), db: Session = Depends(get_db)):
    """Visibility, featured flag, ranking and recommendation goals without re-submitting the whole product."""
    o = db.get(SponsoredOffer, offer_id)
    if o is None:
        raise HTTPException(status_code=404, detail="Product not found.")
    if o.approval_status != "approved" and body.is_active:
        raise HTTPException(status_code=409, detail="Only approved products can be made visible.")
    changes = body.model_dump(exclude_unset=True)
    before = {k: getattr(o, k) for k in changes}
    for k, v in changes.items():
        setattr(o, k, v)
    audit(db, ctx, "PRODUCT_MERCHANDISING_CHANGED", resource_type="product", resource_id=o.id, before=before, after=changes)
    db.commit()
    return {"id": o.id, **{k: getattr(o, k) for k in changes}}


@router.get("/shop/categories")
def categories(ctx: AdminContext = Depends(require("shop.read")), db: Session = Depends(get_db)):
    counts = dict(db.execute(select(SponsoredOffer.category, func.count(SponsoredOffer.id)).group_by(SponsoredOffer.category)).all())
    custom = custom_categories(db)
    return [{"name": c, "builtin": c in BUILTIN_CATEGORIES, "products": int(counts.get(c, 0))} for c in list(BUILTIN_CATEGORIES) + custom]


class CategoryIn(BaseModel):
    name: str = Field(min_length=2, max_length=30, pattern=r"^[a-z0-9_]+$")


@router.post("/shop/categories", status_code=201)
def add_category(body: CategoryIn, ctx: AdminContext = Depends(require("shop.write")), db: Session = Depends(get_db)):
    existing = custom_categories(db)
    if body.name in BUILTIN_CATEGORIES or body.name in existing:
        raise HTTPException(status_code=409, detail="This category already exists.")
    row = db.query(PlatformSetting).filter_by(key="shop_categories").first()
    value = json.dumps(existing + [body.name])
    if row is None:
        db.add(PlatformSetting(key="shop_categories", value=value, updated_by=ctx.id))
    else:
        row.value, row.updated_by = value, ctx.id
    audit(db, ctx, "SHOP_CATEGORY_ADDED", resource_type="category", resource_id=body.name)
    db.commit()
    return {"name": body.name}


@router.delete("/shop/categories/{name}")
def remove_category(name: str, ctx: AdminContext = Depends(require("shop.write")), db: Session = Depends(get_db)):
    existing = custom_categories(db)
    if name not in existing:
        raise HTTPException(status_code=404, detail="Only custom categories can be removed.")
    if db.scalar(select(func.count(SponsoredOffer.id)).where(SponsoredOffer.category == name)):
        raise HTTPException(status_code=409, detail="Move or remove the products in this category first.")
    row = db.query(PlatformSetting).filter_by(key="shop_categories").first()
    row.value = json.dumps([c for c in existing if c != name])
    audit(db, ctx, "SHOP_CATEGORY_REMOVED", resource_type="category", resource_id=name)
    db.commit()
    return {"status": "removed"}


class PartnerIn(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    merchant: Literal["amazon", "nutrabay", "other"] = "other"
    website_url: Optional[str] = Field(default=None, max_length=500)
    tracking_tag: Optional[str] = Field(default=None, max_length=120)
    commission_rate_pct: Optional[float] = Field(default=None, ge=0, le=100)
    contact_email: Optional[str] = Field(default=None, max_length=255)
    is_active: bool = True
    notes: Optional[str] = Field(default=None, max_length=1000)

    @field_validator("website_url")
    @classmethod
    def _https(cls, v):
        if v and not v.lower().startswith("https://"):
            raise ValueError("Website must start with https://")
        return v or None


def _partner(p: AffiliatePartner) -> dict:
    return {"id": p.id, "name": p.name, "merchant": p.merchant, "website_url": p.website_url, "tracking_tag": p.tracking_tag,
            "commission_rate_pct": p.commission_rate_pct, "contact_email": p.contact_email, "is_active": p.is_active, "notes": p.notes}


@router.get("/affiliates/partners")
def list_partners(ctx: AdminContext = Depends(require("shop.read")), db: Session = Depends(get_db)):
    products = dict(db.execute(select(SponsoredOffer.partner_id, func.count(SponsoredOffer.id)).where(SponsoredOffer.partner_id.is_not(None))
                               .group_by(SponsoredOffer.partner_id)).all())
    return [{**_partner(p), "products": int(products.get(p.id, 0))} for p in db.scalars(select(AffiliatePartner).order_by(AffiliatePartner.name))]


@router.post("/affiliates/partners", status_code=201)
def create_partner(data: PartnerIn, ctx: AdminContext = Depends(require("shop.write")), db: Session = Depends(get_db)):
    if db.query(AffiliatePartner).filter(func.lower(AffiliatePartner.name) == data.name.strip().lower()).first():
        raise HTTPException(status_code=409, detail="A partner with this name already exists.")
    p = AffiliatePartner(**{**data.model_dump(), "name": data.name.strip()})
    db.add(p)
    db.flush()
    audit(db, ctx, "AFFILIATE_PARTNER_CREATED", resource_type="partner", resource_id=p.id, after=_partner(p))
    db.commit()
    return _partner(p)


@router.put("/affiliates/partners/{partner_id}")
def update_partner(partner_id: str, data: PartnerIn, ctx: AdminContext = Depends(require("shop.write")), db: Session = Depends(get_db)):
    p = db.get(AffiliatePartner, partner_id)
    if p is None:
        raise HTTPException(status_code=404, detail="Partner not found.")
    before = _partner(p)
    for k, v in data.model_dump().items():
        setattr(p, k, v.strip() if k == "name" else v)
    audit(db, ctx, "AFFILIATE_PARTNER_UPDATED", resource_type="partner", resource_id=p.id, before=before, after=_partner(p))
    db.commit()
    return _partner(p)


@router.get("/affiliates/performance")
def performance(start: Optional[str] = None, end: Optional[str] = None, ctx: AdminContext = Depends(require("shop.read")),
                db: Session = Depends(get_db)):
    """Clicks are counted by REPSI. Conversions and commission are what an admin entered from the partner dashboards."""
    s, e = pa.window(start, end, 30)
    click_rows = db.execute(select(SponsoredOffer.id, SponsoredOffer.title, SponsoredOffer.merchant, SponsoredOffer.category,
                                   SponsoredOffer.conversions, SponsoredOffer.commission_total, func.count(SponsoredOfferClick.id))
                            .outerjoin(SponsoredOfferClick, (SponsoredOfferClick.offer_id == SponsoredOffer.id)
                                       & (SponsoredOfferClick.created_at >= s) & (SponsoredOfferClick.created_at < e))
                            .group_by(SponsoredOffer.id)).all()
    products, by_merchant = [], {}
    for oid, title, merchant, category, conv, comm, clicks in click_rows:
        products.append({"id": oid, "title": title, "merchant": merchant, "category": category, "clicks": int(clicks),
                         "conversions": int(conv or 0), "commission": round(float(comm or 0), 2),
                         "conversion_rate_pct": round(100.0 * (conv or 0) / clicks, 1) if clicks else None})
        m = by_merchant.setdefault(merchant or "other", {"merchant": merchant or "other", "clicks": 0, "conversions": 0, "commission": 0.0})
        m["clicks"] += int(clicks)
        m["conversions"] += int(conv or 0)
        m["commission"] = round(m["commission"] + float(comm or 0), 2)
    products.sort(key=lambda p: -p["clicks"])
    series = pa._series(pa._day_counts(db, SponsoredOfferClick.created_at, s, e), s, e)
    return {"range": {"start": s.strftime("%Y-%m-%d"), "end": (e - timedelta(days=1)).strftime("%Y-%m-%d")},
            "clicks": sum(p["value"] for p in series), "series": series, "by_merchant": list(by_merchant.values()),
            "products": products[:50],
            "note": "Orders and commission come from the Amazon Associates and Nutrabay dashboards; enter them on each product."}
