"""College / institution gym features: lifetime-free gyms, hosteller vs day-scholar members (fee exemption),
duplicate UTR protection, bulk proof approval, dues reminders, fee reminder schedule, collection report and
bulk vacation freeze."""
import uuid
from datetime import date, datetime, timedelta, timezone

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.models.billing import GymSubscription
from app.models.communication import NotificationDelivery
from app.models.finance import Invoice, Payment
from app.models.member import Member, MemberStatus, Membership
from app.models.saas import SaasPlan, SaasSubscription
from app.services import jobs, lifetime_free
from tests.conftest import TestingSessionLocal
from tests.factories import make_gym
from tests.test_superadmin_control_center import hdr, make_admin

client = TestClient(app)
API = "/api/v1"
JPEG = b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x01\x00`\x00`\x00\x00\xff\xdb"


def _invoice(gym, member_id: str, amount: float = 1500.0, days_overdue: int = 0) -> str:
    db = TestingSessionLocal()
    try:
        inv = Invoice(workspace_id=gym.id, invoice_number=f"INV-T-{uuid.uuid4().hex[:6]}", member_id=member_id,
                      subtotal=amount, tax_amount=0.0, total_amount=amount, status="pending",
                      due_date=datetime.now(timezone.utc) - timedelta(days=days_overdue))
        db.add(inv)
        db.commit()
        return inv.id
    finally:
        db.close()


def _submit(gym, invoice_id: str, ref: str, role: str = "USER"):
    return client.post(f"{API}/payments/submissions", headers=gym.headers[role],
                       data={"invoice_id": invoice_id, "amount": "1500", "payment_method": "upi", "transaction_ref": ref},
                       files={"receipt_file": ("gpay.jpg", JPEG, "image/jpeg")})


def _deliveries(member_id: str, event: str):
    db = TestingSessionLocal()
    try:
        return db.query(NotificationDelivery).filter(NotificationDelivery.member_id == member_id,
                                                     NotificationDelivery.event_type == event).all()
    finally:
        db.close()


# ─── Lifetime-free gyms ────────────────────────────────────────────────


def test_superadmin_grants_and_revokes_lifetime_free():
    gym = make_gym("College Gym")
    root = hdr(make_admin(root=True))
    url = f"{API}/superadmin/gym-ops/{gym.id}/lifetime-free"

    assert client.post(url, headers=root, json={"enabled": True}).status_code == 422  # reason required
    analyst = hdr(make_admin(preset="analyst"))
    assert client.post(url, headers=analyst, json={"enabled": True, "reason": "pilot"}).status_code == 403
    assert client.post(url, headers=gym.headers["OWNER"], json={"enabled": True, "reason": "pilot"}).status_code in (401, 403)

    r = client.post(url, headers=root, json={"enabled": True, "reason": "Partner college gym pilot"})
    assert r.status_code == 200, r.text
    assert r.json()["lifetime_free"] is True
    detail = client.get(f"{API}/superadmin/gym-ops/{gym.id}", headers=root).json()
    assert detail["subscription"]["lifetime_free"] is True and detail["subscription"]["complimentary_until"] is None

    db = TestingSessionLocal()
    try:
        sub = db.query(GymSubscription).filter_by(workspace_id=gym.id).one()
        assert sub.is_complimentary and sub.complimentary_until is None and sub.plan.code == lifetime_free.LEGACY_TOP_PLAN
    finally:
        db.close()

    # The gym keeps working (member creation is a paid feature) and is never expired.
    created = client.post(f"{API}/members", headers=gym.headers["OWNER"], json={"first_name": "Asha", "phone": "+919811111111"})
    assert created.status_code == 201, created.text

    revoke = client.post(url, headers=root, json={"enabled": False, "reason": "Pilot finished"})
    assert revoke.status_code == 200 and revoke.json()["lifetime_free"] is False
    assert client.post(url, headers=root, json={"enabled": False, "reason": "again"}).status_code == 409
    events = client.get(f"{API}/superadmin/audit/events?action=GYM_LIFETIME_FREE_GRANTED", headers=root).json()
    assert any(e["resource_id"] == gym.id for e in events)


def test_lifetime_free_saas_subscription_never_lapses():
    gym = make_gym("College SaaS Gym")
    db = TestingSessionLocal()
    try:
        tag = uuid.uuid4().hex[:6]
        plan = SaasPlan(code=f"t-basic-{tag}", name="Test Basic", rank=-100)
        db.add(plan)
        if db.query(SaasPlan).count() < 2:
            db.add(SaasPlan(code=f"t-top-{tag}", name="Test Top", rank=10_000))
        db.flush()
        top = db.query(SaasPlan).filter(SaasPlan.is_active.is_(True)).order_by(SaasPlan.rank.desc()).first()
        past = datetime.now(timezone.utc) - timedelta(days=1)
        db.add(SaasSubscription(workspace_id=gym.id, plan_id=plan.id, status="read_only", currency="INR",
                                read_only_since=past))
        db.commit()
        lifetime_free.grant(db, gym.id, None, "pilot")
        saas = db.query(SaasSubscription).filter_by(workspace_id=gym.id).one()
        assert saas.status == "active" and saas.is_complimentary and saas.paid_until is None
        assert saas.plan_id == top.id
        from app.services.saas_billing import lifecycle_tick

        lifecycle_tick(db, now=datetime.now(timezone.utc) + timedelta(days=4000))
        db.refresh(saas)
        assert saas.status == "active"
    finally:
        db.close()


# ─── Member categories and fee exemption ───────────────────────────────


def test_hosteller_is_fee_exempt_and_day_scholar_pays():
    gym = make_gym("Category Gym", with_membership=False)
    owner = gym.headers["OWNER"]
    h = client.post(f"{API}/members", headers=owner, json={
        "first_name": "Hari", "phone": "+919822222221", "member_category": "hosteller", "roll_number": "21CS001",
        "department": "CSE", "academic_year": "3", "hostel_name": "Block A", "plan_id": gym.plan_id})
    assert h.status_code == 201, h.text
    assert h.json()["fee_exempt"] is True and h.json()["roll_number"] == "21CS001"
    d = client.post(f"{API}/members", headers=owner, json={
        "first_name": "Divya", "phone": "+919822222222", "member_category": "day_scholar", "plan_id": gym.plan_id})
    assert d.status_code == 201 and d.json()["fee_exempt"] is False

    db = TestingSessionLocal()
    try:
        prices = {m.member_id: m.price_paid for m in db.query(Membership).filter(Membership.workspace_id == gym.id)}
    finally:
        db.close()
    assert prices[h.json()["id"]] == 0.0 and prices[d.json()["id"]] == 1500.0

    dues = client.get(f"{API}/payments/dues/outstanding", headers=owner).json()
    owing = {i["member_id"] for i in dues["items"]}
    assert d.json()["id"] in owing and h.json()["id"] not in owing

    hostellers = client.get(f"{API}/members", headers=owner, params={"category": "hosteller"}).json()
    assert [m["id"] for m in hostellers["items"]] == [h.json()["id"]]
    assert client.get(f"{API}/members", headers=owner, params={"query": "21CS001"}).json()["total"] == 1
    assert client.get(f"{API}/members", headers=owner, params={"category": "bogus"}).status_code == 422

    # Switching category re-applies the default unless the owner says otherwise.
    up = client.put(f"{API}/members/{d.json()['id']}", headers=owner, json={"member_category": "hosteller"})
    assert up.status_code == 200 and up.json()["fee_exempt"] is True
    up = client.put(f"{API}/members/{d.json()['id']}", headers=owner, json={"fee_exempt": False})
    assert up.json()["fee_exempt"] is False and up.json()["member_category"] == "hosteller"

    csv_text = client.get(f"{API}/members/export-csv", headers=owner).text
    assert "Category" in csv_text.splitlines()[0] and "21CS001" in csv_text


def test_csv_import_reads_category_columns():
    gym = make_gym("Import Category Gym", with_membership=False)
    rows = [
        {"name": "Ravi K", "phone": "+919833333331", "category": "Hosteller", "roll_no": "22ME010", "hostel": "B"},
        {"name": "Sita L", "phone": "+919833333332", "category": "day scholar", "dept": "ECE"},
        {"name": "Bad Row", "phone": "+919833333333", "category": "alien"},
    ]
    r = client.post(f"{API}/members/import-batch", headers=gym.headers["OWNER"], json=rows)
    assert r.status_code == 200, r.text
    assert r.json()["imported"] == 2 and r.json()["errors"] == 1
    db = TestingSessionLocal()
    try:
        ravi = db.query(Member).filter(Member.workspace_id == gym.id, Member.roll_number == "22ME010").one()
        sita = db.query(Member).filter(Member.workspace_id == gym.id, Member.first_name == "Sita").one()
        assert ravi.member_category == "hosteller" and ravi.fee_exempt and ravi.hostel_name == "B"
        assert sita.member_category == "day_scholar" and not sita.fee_exempt and sita.department == "ECE"
    finally:
        db.close()


# ─── Payment proof: duplicate UTR, bulk approve, receipt ───────────────


def test_same_utr_cannot_pay_twice_and_bulk_approve():
    gym = make_gym("UTR Gym")
    inv1 = _invoice(gym, gym.member_id)
    first = _submit(gym, inv1, "4123 5678 9012")
    assert first.status_code == 201, first.text

    inv2 = _invoice(gym, gym.other_member_id)
    # Same UTR written differently, by staff on behalf of another member: refused.
    dup = _submit(gym, inv2, "412356789012", role="OWNER")
    assert dup.status_code == 409 and "already been used" in dup.json()["detail"]
    second = _submit(gym, inv2, "UTR-998877665544", role="OWNER")
    assert second.status_code == 201, second.text

    r = client.post(f"{API}/payments/submissions/bulk-approve", headers=gym.headers["OWNER"],
                    json={"submission_ids": [first.json()["id"], second.json()["id"], "missing-id"]})
    assert r.status_code == 200, r.text
    assert sorted(r.json()["approved"]) == sorted([first.json()["id"], second.json()["id"]])
    assert [f["id"] for f in r.json()["failed"]] == ["missing-id"]
    assert client.post(f"{API}/payments/submissions/bulk-approve", headers=gym.headers["USER"],
                       json={"submission_ids": [first.json()["id"]]}).status_code == 403

    # Approved payment's UTR stays blocked for any future proof.
    inv3 = _invoice(gym, gym.member_id)
    assert _submit(gym, inv3, "4123-5678-9012").status_code == 409

    # Receipt queued to the member (in-app + email) and the PDF names the approver.
    assert {d.channel for d in _deliveries(gym.member_id, "payment_receipt")} >= {"in_app", "email"}
    db = TestingSessionLocal()
    try:
        payment = db.query(Payment).filter(Payment.workspace_id == gym.id, Payment.member_id == gym.member_id).first()
    finally:
        db.close()
    pdf = client.get(f"{API}/payments/{payment.id}/receipt.pdf", headers=gym.headers["USER"])
    assert pdf.status_code == 200 and pdf.content.startswith(b"%PDF")

    report = client.get(f"{API}/payments/reports/collections", headers=gym.headers["OWNER"]).json()
    assert report["count"] == 2 and report["total"] == 3000.0
    assert set(report["by_approver"]) == {next(iter(report["by_approver"]))}  # one approver: the owner
    assert all(i["source"] == "proof_review" for i in report["items"])
    csv_resp = client.get(f"{API}/payments/reports/collections", headers=gym.headers["OWNER"], params={"format": "csv"})
    assert csv_resp.status_code == 200 and "Verified by" in csv_resp.text
    assert client.get(f"{API}/payments/reports/collections", headers=gym.headers["USER"]).status_code == 403
    assert client.get(f"{API}/payments/reports/collections", headers=gym.headers["OWNER"],
                      params={"start": "2026-02-01", "end": "2026-01-01"}).status_code == 422


# ─── Reminders ─────────────────────────────────────────────────────────


def _set_end(gym, member_id: str, end: date, exempt: bool = False):
    db = TestingSessionLocal()
    try:
        m = db.query(Membership).filter(Membership.member_id == member_id).first()
        if m is None:
            m = Membership(workspace_id=gym.id, member_id=member_id, plan_id=gym.plan_id, start_date=end - timedelta(days=30),
                           end_date=end, status=MemberStatus.ACTIVE, price_paid=1500.0)
            db.add(m)
        m.start_date, m.end_date = end - timedelta(days=30), end
        db.get(Member, member_id).fee_exempt = exempt
        db.commit()
    finally:
        db.close()


def test_fee_reminder_schedule_and_hostellers_skipped():
    gym = make_gym("Reminder Gym")
    today = date.today()

    _set_end(gym, gym.member_id, today)
    jobs.membership_reminders(TestingSessionLocal())
    assert {d.channel for d in _deliveries(gym.member_id, "membership_due_today")} >= {"in_app", "email"}

    _set_end(gym, gym.member_id, today - timedelta(days=3))
    jobs.membership_reminders(TestingSessionLocal())
    jobs.membership_reminders(TestingSessionLocal())  # no duplicates
    overdue = [d for d in _deliveries(gym.member_id, "payment_overdue") if d.channel == "in_app"]
    assert len(overdue) == 1 and "3 day" in overdue[0].subject

    _set_end(gym, gym.member_id, today + timedelta(days=1))
    jobs.membership_reminders(TestingSessionLocal())
    assert any(d.channel == "in_app" and "1 day" in d.subject for d in _deliveries(gym.member_id, "membership_expiring"))

    # A fee-exempt hosteller gets none of these.
    _set_end(gym, gym.other_member_id, today, exempt=True)
    jobs.membership_reminders(TestingSessionLocal())
    assert _deliveries(gym.other_member_id, "membership_due_today") == []


def test_gym_links_whatsapp_template_to_due_reminder():
    from app.models.communication import NotificationPreference

    gym = make_gym("WhatsApp Reminder Gym")
    r = client.post(f"{API}/message-templates", headers=gym.headers["OWNER"], json={
        "name": "Fee due tomorrow", "channel": "whatsapp", "category": "membership_expiring",
        "body": "Hi {{first_name}}, your fee at {{gym_name}} is due on {{end_date}}.",
        "provider_template_name": "fee_due_v1"})
    assert r.status_code in (200, 201), r.text
    db = TestingSessionLocal()
    try:
        db.add(NotificationPreference(workspace_id=gym.id, user_id=gym.user_ids["USER"], whatsapp_enabled=True))
        db.commit()
    finally:
        db.close()
    _set_end(gym, gym.member_id, date.today() + timedelta(days=1))
    jobs.membership_reminders(TestingSessionLocal())
    wa = [d for d in _deliveries(gym.member_id, "membership_expiring") if d.channel == "whatsapp"]
    assert len(wa) == 1 and wa[0].status == "queued" and wa[0].provider_template_name == "fee_due_v1"
    assert wa[0].template_params[2] == "1"  # first name, gym name, then days


def test_remind_defaulters_now():
    gym = make_gym("Defaulter Gym", with_membership=False)
    _invoice(gym, gym.member_id, days_overdue=10)
    _invoice(gym, gym.other_member_id, days_overdue=1)
    owner = gym.headers["OWNER"]
    assert client.post(f"{API}/payments/dues/remind", headers=gym.headers["USER"], json={}).status_code == 403
    r = client.post(f"{API}/payments/dues/remind", headers=owner, json={"min_days_overdue": 7})
    assert r.status_code == 200 and r.json()["queued"] == 1, r.text
    assert any(d.channel == "in_app" for d in _deliveries(gym.member_id, "payment_due"))
    assert _deliveries(gym.other_member_id, "payment_due") == []
    # Same day again: de-duplicated per member per day.
    client.post(f"{API}/payments/dues/remind", headers=owner, json={"member_ids": [gym.member_id]})
    assert len([d for d in _deliveries(gym.member_id, "payment_due") if d.channel == "in_app"]) == 1


def test_remind_explains_who_was_skipped_and_why():
    gym = make_gym("Reasons Gym", with_membership=False)
    _invoice(gym, gym.member_id, days_overdue=3)
    owner = gym.headers["OWNER"]
    r = client.post(f"{API}/payments/dues/remind", headers=owner,
                    json={"member_ids": [gym.member_id, gym.other_member_id]})
    assert r.status_code == 200, r.text
    rows = {x["member_id"]: x for x in r.json()["results"]}
    assert rows[gym.member_id]["status"] == "sent" and "in_app" in rows[gym.member_id]["reached"]
    assert rows[gym.other_member_id]["status"] == "skipped"
    assert rows[gym.other_member_id]["reason"] == "owes nothing right now"


def test_test_reminder_goes_only_to_the_owner():
    from app.models.system import Notification

    gym = make_gym("Test Reminder Gym", with_membership=False)
    assert client.post(f"{API}/payments/dues/remind/test", headers=gym.headers["USER"]).status_code == 403
    r = client.post(f"{API}/payments/dues/remind/test", headers=gym.headers["OWNER"])
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["body"] and "whatsapp" in body and isinstance(body["whatsapp"]["ready"], bool)
    db = TestingSessionLocal()
    try:
        notes = db.query(Notification).filter(Notification.workspace_id == gym.id).all()
        assert [n.user_id for n in notes if n.title.startswith("[Test]")] == [gym.user_ids["OWNER"]]
    finally:
        db.close()
    assert _deliveries(gym.member_id, "payment_due") == []


# ─── Bulk vacation freeze ──────────────────────────────────────────────


def test_bulk_freeze_by_category():
    gym = make_gym("Vacation Gym")
    owner = gym.headers["OWNER"]
    client.put(f"{API}/members/{gym.member_id}", headers=owner, json={"member_category": "day_scholar"})
    start, end = date.today() + timedelta(days=1), date.today() + timedelta(days=10)
    body = {"start_date": start.isoformat(), "end_date": end.isoformat(), "reason": "Semester vacation",
            "category": "day_scholar"}
    assert client.post(f"{API}/memberships/bulk-freeze", headers=gym.headers["USER"], json=body).status_code == 403
    r = client.post(f"{API}/memberships/bulk-freeze", headers=owner, json=body)
    assert r.status_code == 200, r.text
    assert r.json()["frozen"] == 1 and r.json()["failed"] == []
    again = client.post(f"{API}/memberships/bulk-freeze", headers=owner, json=body).json()
    assert again["frozen"] == 0 and len(again["failed"]) == 1  # already has a scheduled freeze
    other = make_gym("Vacation Other Gym")
    assert client.post(f"{API}/memberships/bulk-freeze", headers=other.headers["OWNER"],
                       json={**body, "member_ids": [gym.member_id]}).json()["frozen"] == 0


# ─── Join request approved with plan, trainer, dates and dues ──────────


def test_owner_sets_plan_trainer_dates_and_dues_while_approving_join():
    gym = make_gym("Join Setup Gym", with_membership=False)
    uid = uuid.uuid4().hex[:6]
    solo = client.post(f"{API}/auth/register/member", json={
        "full_name": "Asha Student", "email": f"join-{uid}@example.com", "password": "Password123!",
        "account_type": "independent"}).json()
    join = client.post(f"{API}/invitations/join-by-code", headers={"Authorization": f"Bearer {solo['access_token']}"},
                       json={"code": gym.slug})
    assert join.status_code == 200, join.text
    req_id = join.json()["request_id"]

    start, due = date.today() - timedelta(days=5), date.today() + timedelta(days=20)
    # A due date without a plan, and a trainer from another gym, are refused (nothing approved).
    bad = client.post(f"{API}/invitations/join-requests/{req_id}/approve", headers=gym.headers["OWNER"],
                      json={"end_date": due.isoformat()})
    assert bad.status_code == 422, bad.text
    other = make_gym("Other Join Gym", with_membership=False)
    bad = client.post(f"{API}/invitations/join-requests/{req_id}/approve", headers=gym.headers["OWNER"],
                      json={"trainer_id": other.trainer_id})
    assert bad.status_code == 404, bad.text

    r = client.post(f"{API}/invitations/join-requests/{req_id}/approve", headers=gym.headers["OWNER"], json={
        "plan_id": gym.plan_id, "start_date": start.isoformat(), "end_date": due.isoformat(), "amount_due": 999,
        "trainer_id": gym.trainer_id, "member_category": "day_scholar", "roll_number": "21CS042"})
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["membership"]["end_date"] == due.isoformat() and body["membership"]["amount_due"] == 999

    db = TestingSessionLocal()
    try:
        member = db.get(Member, body["member_id"])
        assert member.trainer_id == gym.trainer_id and member.joined_date == start
        assert member.member_category == "day_scholar" and member.roll_number == "21CS042" and not member.fee_exempt
        ms = db.query(Membership).filter(Membership.member_id == member.id).one()
        assert (ms.start_date, ms.end_date, ms.price_paid) == (start, due, 999)
    finally:
        db.close()


def test_plain_approval_still_works_without_setup():
    gym = make_gym("Plain Join Gym", with_membership=False)
    uid = uuid.uuid4().hex[:6]
    solo = client.post(f"{API}/auth/register/member", json={
        "full_name": "Plain Joiner", "email": f"plain-{uid}@example.com", "password": "Password123!",
        "account_type": "independent"}).json()
    join = client.post(f"{API}/invitations/join-by-code", headers={"Authorization": f"Bearer {solo['access_token']}"},
                       json={"code": gym.slug}).json()
    r = client.post(f"{API}/invitations/join-requests/{join['request_id']}/approve", headers=gym.headers["OWNER"])
    assert r.status_code == 200 and r.json()["membership"] is None, r.text


# ─── Platform WhatsApp reminder (remainder_before_due) ─────────────────


def _whatsapp_consent(gym):
    from app.models.communication import NotificationPreference

    db = TestingSessionLocal()
    try:
        db.add(NotificationPreference(workspace_id=gym.id, user_id=gym.user_ids["USER"], whatsapp_enabled=True))
        db.commit()
    finally:
        db.close()


def test_platform_due_tomorrow_whatsapp_uses_campaign_without_variables():
    gym = make_gym("Platform WA Gym")
    _whatsapp_consent(gym)
    _set_end(gym, gym.member_id, date.today() + timedelta(days=3))
    jobs.membership_reminders(TestingSessionLocal())
    assert not [d for d in _deliveries(gym.member_id, "membership_expiring") if d.channel == "whatsapp"]

    _set_end(gym, gym.member_id, date.today() + timedelta(days=1))
    jobs.membership_reminders(TestingSessionLocal())
    wa = [d for d in _deliveries(gym.member_id, "membership_expiring") if d.channel == "whatsapp"]
    assert len(wa) == 1 and wa[0].provider_template_name == "remainder_before_due" and wa[0].template_params == []


def test_gym_template_param_count_trims_whatsapp_params():
    gym = make_gym("Param Count Gym")
    _whatsapp_consent(gym)
    r = client.post(f"{API}/message-templates", headers=gym.headers["OWNER"], json={
        "name": "Due soon", "channel": "whatsapp", "category": "membership_due_today",
        "body": "Hi {{first_name}}, your fee is due today.", "provider_template_name": "due_today_v1",
        "whatsapp_param_count": 1})
    assert r.status_code in (200, 201) and r.json()["whatsapp_param_count"] == 1, r.text
    _set_end(gym, gym.member_id, date.today())
    jobs.membership_reminders(TestingSessionLocal())
    wa = [d for d in _deliveries(gym.member_id, "membership_due_today") if d.channel == "whatsapp"]
    assert len(wa) == 1 and len(wa[0].template_params) == 1
