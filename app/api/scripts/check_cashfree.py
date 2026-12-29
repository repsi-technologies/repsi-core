"""Check that Cashfree works, without moving money.

    python -m scripts.check_cashfree                      are the keys accepted?
    python -m scripts.check_cashfree --order 9999999999   can a payment be opened? (any 10-digit mobile number)

The first asks Cashfree for an order that can't exist: "not found" means the keys were accepted. The second opens
a one-rupee order the way checkout does and leaves it unpaid; it expires by itself and nobody is charged. Both then
list why the latest payments could not start, in Cashfree's own words. Never prints the keys or who tried to pay.
"""
import argparse
import sys
import uuid
from datetime import datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.core.config import settings  # noqa: E402
from app.services.payment_providers import ProviderError, ProviderNotConfigured, get_provider  # noqa: E402


def check() -> tuple[bool, str]:
    try:
        provider = get_provider()
    except ProviderNotConfigured:
        return False, "CASHFREE_APP_ID or CASHFREE_SECRET_KEY is empty."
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


def open_order(phone: str) -> tuple[bool, str]:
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
        return False, "CASHFREE_APP_ID or CASHFREE_SECRET_KEY is empty."
    except ProviderError as exc:
        return False, f"A payment can't be opened. {exc}"
    return True, f"Cashfree ({provider.environment}) opened a one-rupee payment page. Nothing was charged."


def refusals(db, limit: int = 5) -> list[str]:
    """Newest first: when a payment could not start, and why."""
    from app.models.saas import SaasAudit

    rows = (db.query(SaasAudit).filter_by(entity="order", to_state="failed", from_state="created")
            .order_by(SaasAudit.created_at.desc()).limit(limit))
    return [f"{r.created_at:%d %b %Y %H:%M} UTC  {r.reason}" for r in rows]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Check that Cashfree works, without moving money.")
    parser.add_argument("--order", metavar="MOBILE", help="also open a one-rupee order for this number and leave it unpaid")
    args = parser.parse_args()
    ok, message = check()
    print(("OK     " if ok else "ERROR  ") + message)
    if ok and args.order:
        ok, message = open_order(args.order)
        print(("OK     " if ok else "ERROR  ") + message)
    try:
        from app.core.database import SessionLocal
        with SessionLocal() as session:
            found = refusals(session)
        print("\n".join(["Latest payments that could not start:", *found]) if found else "No payment has failed to start.")
    except Exception as exc:  # the key check above is the answer that counts
        print(f"Could not read past payments: {type(exc).__name__}")
    sys.exit(0 if ok else 1)
