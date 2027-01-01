"""Check that Cashfree works, without moving money.

    python -m scripts.check_cashfree                      are the keys accepted?
    python -m scripts.check_cashfree --order 9999999999   can a payment be opened? (any 10-digit mobile number)

The first asks Cashfree for an order that can't exist: "not found" means the keys were accepted. The second opens
a one-rupee order the way checkout does and leaves it unpaid; it expires by itself and nobody is charged. Both then
list why the latest payments could not start, in Cashfree's own words. Never prints the keys or who tried to pay.
"""
import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.services.payment_check import check_keys, open_order  # noqa: E402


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
    ok, message = check_keys()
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
