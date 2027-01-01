"""Does Cashfree take payments right now? Used by the super admin's health page and scripts/check_cashfree.py.

Never returns the keys or who tried to pay, and never moves money.
"""
import json
import uuid
from datetime import datetime, timedelta, timezone
from typing import Optional

from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.saas import SaasAudit
from app.models.system import AuditLog
from app.services.payment_providers import ProviderError, ProviderNotConfigured, get_provider

NO_KEYS = "CASHFREE_APP_ID or CASHFREE_SECRET_KEY is empty."
CHECKED = "PAYMENTS_CHECKED"
TEST_PHONE = "9999999999"  # an order needs a mobile number; nobody is contacted for one that stays unpaid


def check_keys() -> tuple[bool, str]:
    """Asks for an order that can't exist: "not found" means the keys were accepted."""
    try:
        provider = get_provider()
    except ProviderNotConfigured:
        return False, NO_KEYS
    accepted = f"Cashfree accepted the {provider.environment} keys."
    try:
        provider.fetch_payments("repsi_key_check_0")
    except ProviderError as exc:
        if "HTTP 404" in str(exc):
            return True, accepted
        if "HTTP 401" in str(exc) or "HTTP 403" in str(exc):
            return False, (f"Cashfree refused the {provider.environment} keys. Check both keys, and that "
                           f"CASHFREE_ENV={settings.CASHFREE_ENV} matches them.")
        return False, str(exc)
    return True, accepted


def open_order(phone: str = TEST_PHONE) -> tuple[bool, str]:
    """Opens a one-rupee order the way checkout does and leaves it unpaid; it expires by itself."""
    from app.services.saas_payments import checkout_urls

    ref = f"repsi_check_{uuid.uuid4().hex[:16]}"
    try:
        provider = get_provider()
        provider.create_order(
            order_ref=ref, amount_minor=100, currency="INR", customer_id="repsicheck", customer_phone=phone,
            customer_email=None, customer_name=None, **checkout_urls(ref),
            expires_at=datetime.now(timezone.utc) + timedelta(minutes=settings.SAAS_ORDER_TTL_MINUTES))
        provider.fetch_payments(ref)
    except ProviderNotConfigured:
        return False, NO_KEYS
    except ProviderError as exc:
        return False, f"A payment can't be opened. {exc}"
    return True, f"Cashfree ({provider.environment}) opened a one-rupee payment page. Nothing was charged."


def _aware(at: datetime) -> datetime:
    return at if at.tzinfo else at.replace(tzinfo=timezone.utc)


def status(db: Session) -> dict:
    """What happened the last time a payment page was opened, by a gym or by a check. `working` is None when
    nobody has tried yet."""
    tried: list[tuple[datetime, bool, Optional[str]]] = []
    # An order can also fail on our side first (no phone number); that says nothing about Cashfree.
    order = (db.query(SaasAudit).filter(
                SaasAudit.entity == "order", SaasAudit.from_state == "created",
                or_(SaasAudit.to_state == "pending", (SaasAudit.to_state == "failed") & SaasAudit.reason.like("Cashfree%")))
             .order_by(SaasAudit.created_at.desc()).first())
    if order is not None:
        tried.append((_aware(order.created_at), order.to_state == "pending", order.reason))
    check = db.query(AuditLog).filter(AuditLog.action == CHECKED).order_by(AuditLog.created_at.desc()).first()
    if check is not None:
        tried.append((_aware(check.created_at), check.outcome == "success", json.loads(check.details or "{}").get("note")))
    at, ok, why = max(tried, key=lambda t: t[0]) if tried else (None, None, None)
    try:
        environment = get_provider().environment
    except ProviderError:
        environment = None
    return {"configured": environment is not None, "environment": environment,
            "working": ok if environment else False, "last_tried_at": at, "reason": None if ok else why}
