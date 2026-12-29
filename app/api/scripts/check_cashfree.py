"""Check that the Cashfree keys work, without creating an order or moving money.

    python -m scripts.check_cashfree

Asks Cashfree for an order that can't exist: "not found" means the keys were accepted. Then lists why the
latest payments could not start, in Cashfree's own words. Never prints the keys or who tried to pay.
"""
import sys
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


def refusals(db, limit: int = 5) -> list[str]:
    """Newest first: when a payment could not start, and why."""
    from app.models.saas import SaasAudit

    rows = (db.query(SaasAudit).filter_by(entity="order", to_state="failed", from_state="created")
            .order_by(SaasAudit.created_at.desc()).limit(limit))
    return [f"{r.created_at:%d %b %Y %H:%M} UTC  {r.reason}" for r in rows]


if __name__ == "__main__":
    ok, message = check()
    print(("OK     " if ok else "ERROR  ") + message)
    try:
        from app.core.database import SessionLocal
        with SessionLocal() as session:
            found = refusals(session)
        print("\n".join(["Latest payments that could not start:", *found]) if found else "No payment has failed to start.")
    except Exception as exc:  # the key check above is the answer that counts
        print(f"Could not read past payments: {type(exc).__name__}")
    sys.exit(0 if ok else 1)
