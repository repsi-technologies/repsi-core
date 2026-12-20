"""Check that the Cashfree keys work, without creating an order or moving money.

    python -m scripts.check_cashfree

Asks Cashfree for an order that can't exist: "not found" means the keys were accepted. Never prints the keys.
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


if __name__ == "__main__":
    ok, message = check()
    print(("OK     " if ok else "ERROR  ") + message)
    sys.exit(0 if ok else 1)
