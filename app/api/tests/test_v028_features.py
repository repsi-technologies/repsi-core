"""v0.2.8: section fees applied on join approval, reminders/export by section, payment proof reading
with reviewer flags, and the super admin app→web sign-in handoff."""
import uuid
from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient

from app.main import app
from app.models.member import MembershipPlan
from app.services import ai_core
from tests.conftest import TestingSessionLocal
from tests.factories import make_gym
from tests.test_college_gym import JPEG, _invoice
from tests.test_superadmin_control_center import hdr, make_admin

client = TestClient(app)
API = "/api/v1"


def _join(gym) -> str:
    uid = uuid.uuid4().hex[:6]
    solo = client.post(f"{API}/auth/register/member", json={
        "full_name": "Section Joiner", "email": f"sec-{uid}@example.com", "password": "Password123!",
        "account_type": "independent"}).json()
    join = client.post(f"{API}/invitations/join-by-code", headers={"Authorization": f"Bearer {solo['access_token']}"},
                       json={"code": gym.slug})
    assert join.status_code == 200, join.text
    return join.json()["request_id"]


def _plan(gym, months: int, price: float) -> str:
    db = TestingSessionLocal()
    try:
        plan = MembershipPlan(workspace_id=gym.id, name=f"{months} month", duration_months=months, price=price,
                              is_active=True)
        db.add(plan)
        db.commit()
        return plan.id
    finally:
        db.close()


# ─── Section fees ──────────────────────────────────────────────────────


def test_section_fee_is_listed_and_applied_on_approval():
    gym = make_gym("Section Fee Gym", with_membership=False)
    owner = gym.headers["OWNER"]
    created = client.post(f"{API}/member-sections", headers=owner,
                          json={"label": "Seniors 40+", "fee_amount": 700})
    assert created.status_code == 201, created.text
    key = created.json()["key"]
    assert created.json()["fee_amount"] == 700

    # Built-ins: only the fee can be set; renaming is refused.
    assert client.put(f"{API}/member-sections/day_scholar", headers=owner, json={"label": "X"}).status_code == 422
    r = client.put(f"{API}/member-sections/day_scholar", headers=owner, json={"fee_amount": 500})
    assert r.status_code == 200 and r.json()["fee_amount"] == 500 and r.json()["builtin"] is True
    listed = {s["key"]: s for s in client.get(f"{API}/member-sections", headers=owner).json()}
    assert listed["day_scholar"]["fee_amount"] == 500 and listed["day_scholar"]["label"] == "Day scholar"
    assert listed[key]["fee_amount"] == 700 and listed["general"]["fee_amount"] is None
    assert sum(1 for s in client.get(f"{API}/member-sections", headers=owner).json() if s["key"] == "day_scholar") == 1
    # Staff can't set fees.
    assert client.put(f"{API}/member-sections/day_scholar", headers=gym.headers["STAFF"],
                      json={"fee_amount": 1}).status_code == 403

    quarterly = _plan(gym, 3, 2400)
    approved = client.post(f"{API}/invitations/join-requests/{_join(gym)}/approve", headers=owner,
                           json={"plan_id": quarterly, "member_category": "day_scholar"})
    assert approved.status_code == 200, approved.text
    assert approved.json()["membership"]["amount_due"] == 1500  # ₹500 a month x 3 months

    approved = client.post(f"{API}/invitations/join-requests/{_join(gym)}/approve", headers=owner,
                           json={"plan_id": quarterly, "member_category": key, "amount_due": 100})
    assert approved.json()["membership"]["amount_due"] == 100  # the approver's amount wins

    approved = client.post(f"{API}/invitations/join-requests/{_join(gym)}/approve", headers=owner,
                           json={"plan_id": quarterly, "member_category": "hosteller"})
    assert approved.json()["membership"]["amount_due"] == 0  # fee-exempt section

    approved = client.post(f"{API}/invitations/join-requests/{_join(gym)}/approve", headers=owner,
                           json={"plan_id": quarterly, "member_category": "general"})
    assert approved.json()["membership"]["amount_due"] == 2400  # no section fee: plan price

    # Clearing the fee goes back to the plan price; other gyms are unaffected.
    assert client.put(f"{API}/member-sections/day_scholar", headers=owner,
                      json={"fee_amount": None}).json()["fee_amount"] is None
    other = make_gym("Section Fee Other", with_membership=False)
    others = {s["key"]: s for s in client.get(f"{API}/member-sections", headers=other.headers["OWNER"]).json()}
    assert key not in others and others["day_scholar"]["fee_amount"] is None


# ─── Bulk by section ───────────────────────────────────────────────────


def test_dues_reminder_and_export_by_section():
    gym = make_gym("Section Bulk Gym")
    owner = gym.headers["OWNER"]
    client.put(f"{API}/members/{gym.member_id}", headers=owner, json={"member_category": "day_scholar"})
    _invoice(gym, gym.member_id, 1500, days_overdue=3)
    _invoice(gym, gym.other_member_id, 900, days_overdue=3)

    r = client.post(f"{API}/payments/dues/remind", headers=owner, json={"member_category": "staff"})
    assert r.status_code == 200 and r.json()["queued"] == 0, r.text
    r = client.post(f"{API}/payments/dues/remind", headers=owner, json={"member_category": "day_scholar"})
    assert r.json()["queued"] == 1 and [x["member_id"] for x in r.json()["results"]] == [gym.member_id]
    r = client.post(f"{API}/payments/dues/remind", headers=owner,
                    json={"member_category": "day_scholar", "member_ids": [gym.other_member_id]})
    assert r.json()["results"][0]["reason"] == "is in another section"

    csv = client.get(f"{API}/members/export-csv?member_category=day_scholar", headers=owner)
    assert csv.status_code == 200
    assert "Mia" in csv.text and "Noor" not in csv.text
    everyone = client.get(f"{API}/members/export-csv", headers=owner).text
    assert "Mia" in everyone and "Noor" in everyone


# ─── Payment proof reading ─────────────────────────────────────────────


def _fake_ai(monkeypatch, data: dict):
    def run(db, ctx, feature, *, validate, fallback, images=None, **kw):
        assert feature == "payment_proof_read" and images
        return ai_core.AiResult(validate(data), "ai", "test-model")

    monkeypatch.setattr(ai_core, "run", run)


def test_proof_scan_reads_utr_and_amount(monkeypatch):
    gym = make_gym("Proof Scan Gym")
    _fake_ai(monkeypatch, {"is_payment": True, "utr": "4123 5678 9012", "amount": "₹1,500.00",
                           "paid_on": "2026-12-01", "status": "success", "payee": "Gym UPI"})
    r = client.post(f"{API}/payments/submissions/scan", headers=gym.headers["USER"],
                    files={"receipt_file": ("gpay.jpg", JPEG, "image/jpeg")})
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["read"] is True and body["utr"] == "412356789012" and body["amount"] == 1500
    assert body["paid_on"] == "2026-12-01"
    # A PDF isn't sent to the AI.
    pdf = client.post(f"{API}/payments/submissions/scan", headers=gym.headers["USER"],
                      files={"receipt_file": ("r.pdf", b"%PDF-1.4 test", "application/pdf")})
    assert pdf.status_code == 200 and pdf.json()["read"] is False


def test_proof_mismatch_is_flagged_but_still_submitted(monkeypatch):
    gym = make_gym("Proof Flag Gym")
    inv = _invoice(gym, gym.member_id, 1500)
    _fake_ai(monkeypatch, {"is_payment": True, "utr": "999988887777", "amount": 150, "status": "success"})
    r = client.post(f"{API}/payments/submissions", headers=gym.headers["USER"],
                    data={"invoice_id": inv, "amount": "1500", "payment_method": "upi", "transaction_ref": "111122223333"},
                    files={"receipt_file": ("gpay.jpg", JPEG, "image/jpeg")})
    assert r.status_code == 201, r.text
    check = r.json()["proof_check"]
    codes = {f["code"] for f in check["flags"]}
    assert codes == {"amount_differs_from_dues", "utr_differs"}, check
    assert check["read"]["utr"] == "999988887777"
    # The owner sees the same flags in the review queue.
    queue = client.get(f"{API}/payments/submissions?status=pending_review", headers=gym.headers["OWNER"]).json()
    assert {f["code"] for f in queue[0]["proof_check"]["flags"]} == codes


def test_proof_matching_has_no_flags_and_ai_failure_never_blocks(monkeypatch):
    gym = make_gym("Proof OK Gym")
    inv = _invoice(gym, gym.member_id, 1500)
    _fake_ai(monkeypatch, {"is_payment": True, "utr": "123456789012", "amount": 1500, "status": "success"})
    r = client.post(f"{API}/payments/submissions", headers=gym.headers["USER"],
                    data={"invoice_id": inv, "amount": "1500", "payment_method": "upi", "transaction_ref": "1234 5678 9012"},
                    files={"receipt_file": ("gpay.jpg", JPEG, "image/jpeg")})
    assert r.status_code == 201 and r.json()["proof_check"]["flags"] == [], r.text

    def boom(*a, **kw):
        raise RuntimeError("provider down")

    monkeypatch.setattr(ai_core, "run", boom)
    gym2 = make_gym("Proof Down Gym")
    inv2 = _invoice(gym2, gym2.member_id, 1500)
    r = client.post(f"{API}/payments/submissions", headers=gym2.headers["USER"],
                    data={"invoice_id": inv2, "amount": "1500", "payment_method": "upi"},
                    files={"receipt_file": ("gpay.jpg", JPEG, "image/jpeg")})
    assert r.status_code == 201 and r.json()["proof_check"] is None, r.text


# ─── Super admin handoff ───────────────────────────────────────────────


def test_superadmin_handoff_signs_in_once():
    admin = hdr(make_admin(root=True))
    r = client.post(f"{API}/auth/handoff", headers=admin)
    assert r.status_code == 200, r.text
    code = r.json()["code"]
    session = client.post(f"{API}/auth/handoff/consume", json={"code": code})
    assert session.status_code == 200, session.text
    assert session.json()["role"] == "SUPER_ADMIN" and session.json()["access_token"]
    again = client.post(f"{API}/auth/handoff/consume", json={"code": code})
    assert again.status_code == 401
    assert client.post(f"{API}/auth/handoff/consume", json={"code": "not-a-real-code"}).status_code == 401


def test_handoff_refused_for_gym_users_and_expires():
    from app.models.auth import LoginHandoffToken

    gym = make_gym("Handoff Gym")
    assert client.post(f"{API}/auth/handoff", headers=gym.headers["OWNER"]).status_code == 403
    admin = hdr(make_admin(root=True))
    code = client.post(f"{API}/auth/handoff", headers=admin).json()["code"]
    db = TestingSessionLocal()
    try:
        for row in db.query(LoginHandoffToken).filter(LoginHandoffToken.used_at.is_(None)).all():
            row.expires_at = datetime.now(timezone.utc) - timedelta(seconds=1)
        db.commit()
    finally:
        db.close()
    assert client.post(f"{API}/auth/handoff/consume", json={"code": code}).status_code == 401
