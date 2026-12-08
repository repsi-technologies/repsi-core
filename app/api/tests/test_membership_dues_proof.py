"""Dues set on a membership (e.g. when approving a join request) are what the member is asked to pay,
and approving their proof settles them in the owner's dues list."""
import io

from fastapi.testclient import TestClient

from app.main import app
from tests.factories import make_gym

client = TestClient(app)
API = "/api/v1"
PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64


def _owed(headers, member_id):
    r = client.get(f"{API}/payments/dues/outstanding", headers=headers)
    assert r.status_code == 200, r.text
    return round(sum(d["balance"] for d in r.json()["items"] if d["member_id"] == member_id), 2)


def _submit(headers, amount, ref):
    return client.post(
        f"{API}/payments/submissions", headers=headers,
        data={"invoice_id": "membership", "amount": str(amount), "payment_method": "upi", "transaction_ref": ref},
        files={"receipt_file": ("receipt.png", io.BytesIO(PNG), "image/png")},
    )


def test_membership_dues_shown_billed_and_settled():
    gym = make_gym("Dues Gym")
    owner, member = gym.headers["OWNER"], gym.headers["USER"]
    client.put(f"{API}/payments/settings", headers=owner, json={"upi_enabled": True, "upi_id": "gym@okaxis"})

    assert _owed(owner, gym.member_id) == 1500.0
    info = client.get(f"{API}/payments/instructions", headers=member).json()
    assert info["amount_due"] == 1500.0
    assert info["plan_name"].startswith("Monthly")
    assert "am=1500.00" in (info["upi"] or {}).get("payment_uri", "")

    # A wrong amount is refused and leaves nothing behind.
    assert _submit(member, 999, "UTR111111111").status_code == 400
    sub = _submit(member, 1500, "UTR222222222")
    assert sub.status_code == 201, sub.text
    assert sub.json()["reference_code"] == info["reference_code"]  # same code on both sides
    assert _owed(owner, gym.member_id) == 1500.0  # still owed (once) while the proof is under review

    # Reject, then resubmit against the same bill.
    rej = client.post(f"{API}/payments/submissions/{sub.json()['id']}/reject", headers=owner,
                      json={"decision": "reject", "rejection_reason": "Screenshot is blurry"})
    assert rej.status_code == 200, rej.text
    inbox = client.get(f"{API}/notifications", headers=member).json()
    items = inbox.get("items", inbox) if isinstance(inbox, dict) else inbox
    rejected = [n for n in items if "not accepted" in (n.get("title") or "")]
    assert rejected and "Screenshot is blurry" in rejected[0]["message"]
    assert rejected[0]["action_url"] == "/member/payments"
    again = _submit(member, 1500, "UTR333333333")
    assert again.status_code == 201, again.text
    assert again.json()["invoice_id"] == sub.json()["invoice_id"]

    ok = client.post(f"{API}/payments/submissions/{again.json()['id']}/approve", headers=owner)
    assert ok.status_code == 200, ok.text
    assert client.get(f"{API}/payments/instructions", headers=member).json()["amount_due"] == 0.0
    assert _owed(owner, gym.member_id) == 0.0
