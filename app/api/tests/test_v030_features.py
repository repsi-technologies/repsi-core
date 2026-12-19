"""v0.3.0: member photos and paid labels, mobile-number check-in tablets, gym events, birthdays, member breakdown."""
from datetime import date, datetime, timedelta, timezone

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.models.finance import Invoice
from app.models.member import Member, Membership, MemberStatus
from app.models.system import Notification
from app.models.user import User
from tests.conftest import TestingSessionLocal
from tests.factories import make_gym

client = TestClient(app)
API = "/api/v1"
PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64


def _pay_up(member_id: str) -> None:
    with TestingSessionLocal() as db:
        db.query(Membership).filter(Membership.member_id == member_id).update({"price_paid": 0})
        db.commit()


def _edit_member(member_id: str, **values) -> None:
    with TestingSessionLocal() as db:
        db.query(Member).filter(Member.id == member_id).update(values)
        db.commit()


def _upload(gym, role="STAFF", member_id=None, data=PNG):
    return client.post(f"{API}/members/{member_id or gym.member_id}/photo", headers=gym.headers[role],
                       files={"file": ("me.png", data, "image/png")})


# ─── Photos ────────────────────────────────────────────────────────────


def test_staff_upload_replace_and_remove_member_photo():
    gym = make_gym("Photo Gym")
    r = _upload(gym)
    assert r.status_code == 200, r.text
    first = r.json()["avatar_url"]
    assert client.get(first).content == PNG
    second = _upload(gym).json()["avatar_url"]
    assert second != first
    assert client.get(first).status_code == 404  # the replaced file is removed
    items = client.get(f"{API}/members", headers=gym.headers["OWNER"]).json()["items"]
    assert next(m for m in items if m["id"] == gym.member_id)["avatar_url"] == second
    assert client.delete(f"{API}/members/{gym.member_id}/photo", headers=gym.headers["OWNER"]).json()["avatar_url"] is None
    assert client.get(second).status_code == 404


def test_member_photo_rules():
    gym, other = make_gym("Photo A"), make_gym("Photo B")
    assert _upload(gym, "USER").status_code == 403
    assert _upload(gym, "TRAINER").status_code == 403
    assert _upload(other, "OWNER", gym.member_id).status_code == 404
    assert _upload(gym, data=b"not an image").status_code == 415


def test_members_own_account_photo_is_the_fallback():
    gym = make_gym("Fallback Gym")
    with TestingSessionLocal() as db:
        db.get(User, gym.user_ids["USER"]).avatar_url = "https://img.example/own.png"
        db.commit()
    url = f"{API}/members/{gym.member_id}"
    assert client.get(url, headers=gym.headers["OWNER"]).json()["avatar_url"] == "https://img.example/own.png"
    gym_photo = _upload(gym).json()["avatar_url"]
    assert client.get(url, headers=gym.headers["OWNER"]).json()["avatar_url"] == gym_photo


# ─── Paid label ────────────────────────────────────────────────────────


def test_payment_label_on_members_and_attendance():
    gym = make_gym("Label Gym")
    owner = gym.headers["OWNER"]

    def label(mid=gym.member_id, headers=owner):
        return client.get(f"{API}/members/{mid}", headers=headers).json()["payment"]

    due = label()  # the factory's membership costs 1500 and nothing was paid
    assert (due["status"], due["amount_due"], due["overdue"]) == ("due", 1500.0, True)
    assert label(gym.other_member_id)["status"] == "no_plan"
    _pay_up(gym.member_id)
    assert label() == {"status": "paid", "amount_due": 0, "overdue": False}

    assert client.post(f"{API}/attendance/check-in", headers=owner, json={"member_id": gym.member_id, "method": "manual"}).status_code == 201
    row = client.get(f"{API}/attendance", headers=owner).json()[0]
    assert row["payment"]["status"] == "paid" and "avatar_url" in row
    assert client.get(f"{API}/attendance/currently-inside", headers=owner).json()[0]["payment"]["status"] == "paid"
    page = client.get(f"{API}/attendance/history/page", headers=owner).json()
    assert page["items"][0]["payment"]["status"] == "paid"

    with TestingSessionLocal() as db:
        db.query(Membership).filter(Membership.member_id == gym.member_id).update({"end_date": date.today() - timedelta(days=2)})
        db.commit()
    assert label()["status"] == "expired"
    _edit_member(gym.member_id, fee_exempt=True)
    assert label()["status"] == "exempt"


def test_payment_label_is_hidden_without_payment_access():
    gym = make_gym("Hidden Label Gym")
    _edit_member(gym.member_id, trainer_id=gym.trainer_id)
    items = client.get(f"{API}/members", headers=gym.headers["TRAINER"]).json()["items"]
    assert all(m["payment"] is None for m in items)
    _pay_up(gym.member_id)
    client.post(f"{API}/attendance/check-in", headers=gym.headers["OWNER"], json={"member_id": gym.member_id, "method": "manual"})
    own = client.get(f"{API}/attendance", headers=gym.headers["USER"]).json()
    assert own and all(r["payment"] is None for r in own)


def test_trainer_inside_does_not_break_the_inside_list():
    gym = make_gym("Trainer Inside Gym")
    r = client.post(f"{API}/attendance/check-in", headers=gym.headers["OWNER"], json={"trainer_id": gym.trainer_id, "method": "manual"})
    assert r.status_code == 201, r.text
    rows = client.get(f"{API}/attendance/currently-inside", headers=gym.headers["OWNER"])
    assert rows.status_code == 200
    assert rows.json()[0]["person_type"] == "trainer"


# ─── Check-in tablets ──────────────────────────────────────────────────


def _kiosk(gym, name="Front door"):
    r = client.post(f"{API}/attendance/kiosks", headers=gym.headers["OWNER"], json={"name": name})
    assert r.status_code == 201, r.text
    return r.json()["id"], {"X-Kiosk-Token": r.json()["token"]}


def _enter(kiosk, phone, path="check-in"):
    return client.post(f"{API}/kiosk/{path}", headers=kiosk, json={"phone": phone})


def test_kiosk_check_in_and_out_by_mobile_number():
    gym = make_gym("Kiosk Gym")
    _pay_up(gym.member_id)
    _, kiosk = _kiosk(gym)
    info = client.get(f"{API}/kiosk", headers=kiosk).json()
    assert info["gym_name"].startswith("Kiosk Gym")

    r = _enter(kiosk, "98000 00001")  # no country code needed
    assert r.status_code == 200, r.text
    assert (r.json()["result"], r.json()["first_name"]) == ("checked_in", "Mia")
    assert set(r.json()) == {"result", "message", "first_name", "photo_url", "time"}  # nothing about money
    assert _enter(kiosk, "9800000001").json()["result"] == "already_in"
    row = client.get(f"{API}/attendance", headers=gym.headers["OWNER"]).json()[0]
    assert row["member_id"] == gym.member_id and row["terminal_id"].startswith("kiosk:")
    assert _enter(kiosk, "9800000001", "check-out").json()["result"] == "checked_out"
    assert _enter(kiosk, "9800000001", "check-out").json()["result"] == "not_in"


def test_kiosk_refusal_gives_no_reason():
    gym = make_gym("Refusal Gym")
    _, kiosk = _kiosk(gym)
    r = _enter(kiosk, "9800000002")  # no membership
    assert r.status_code == 200
    assert r.json()["result"] == "see_front_desk"
    assert r.json()["message"] == "Please see the front desk."


@pytest.mark.parametrize("phone", ["00000001", "9800000", "980000000", "9111111111", ""])
def test_kiosk_needs_the_exact_number(phone):
    gym = make_gym("Exact Gym")
    _, kiosk = _kiosk(gym)
    r = _enter(kiosk, phone)
    assert r.status_code in (404, 422)
    assert "Mia" not in r.text


def test_kiosk_is_limited_to_its_own_gym_and_stops_when_revoked():
    a, b = make_gym("Kiosk A"), make_gym("Kiosk B")
    _edit_member(a.member_id, phone="+919811122233")
    kid, kiosk_b = _kiosk(b)
    assert _enter(kiosk_b, "9811122233").status_code == 404
    listed = client.get(f"{API}/attendance/kiosks", headers=b.headers["OWNER"]).json()
    assert [k["id"] for k in listed] == [kid] and "token" not in listed[0]
    assert client.delete(f"{API}/attendance/kiosks/{kid}", headers=a.headers["OWNER"]).status_code == 404
    assert client.delete(f"{API}/attendance/kiosks/{kid}", headers=b.headers["OWNER"]).status_code == 200
    assert _enter(kiosk_b, "9800000001").status_code == 401
    assert client.get(f"{API}/kiosk", headers={"X-Kiosk-Token": "nope"}).status_code == 401
    assert client.get(f"{API}/kiosk").status_code == 401
    # The tablet's key opens nothing else.
    assert client.get(f"{API}/members", headers=kiosk_b).status_code in (401, 403)


def test_only_attendance_admins_manage_kiosks_and_guessing_is_limited():
    gym = make_gym("Kiosk Roles")
    for role in ("STAFF", "TRAINER", "USER"):
        assert client.post(f"{API}/attendance/kiosks", headers=gym.headers[role], json={"name": "X1"}).status_code == 403
        assert client.get(f"{API}/attendance/kiosks", headers=gym.headers[role]).status_code == 403
    _, kiosk = _kiosk(gym)
    codes = [_enter(kiosk, f"98765{i:05d}").status_code for i in range(12)]
    assert codes[0] == 404 and codes[-1] == 429


# ─── Events ────────────────────────────────────────────────────────────


def _event(gym, role="OWNER", **kw):
    body = {"title": "30-day challenge", "starts_at": (datetime.now(timezone.utc) + timedelta(days=3)).isoformat(), **kw}
    return client.post(f"{API}/events", headers=gym.headers[role], json=body)


def test_events_create_rsvp_capacity_and_cancel():
    gym = make_gym("Event Gym")
    r = _event(gym, capacity=1, notify_members=True)
    assert r.status_code == 201, r.text
    eid = r.json()["id"]
    with TestingSessionLocal() as db:
        assert db.query(Notification).filter(Notification.user_id == gym.user_ids["USER"], Notification.title.contains("30-day")).count() == 1
    me = client.post(f"{API}/events/{eid}/rsvp", headers=gym.headers["USER"], json={"going": True}).json()
    assert (me["going_count"], me["my_rsvp"]) == (1, True)
    again = client.post(f"{API}/events/{eid}/rsvp", headers=gym.headers["USER"], json={"going": True})
    assert again.json()["going_count"] == 1
    names = client.get(f"{API}/events/{eid}/attendees", headers=gym.headers["OWNER"]).json()
    assert [n["name"] for n in names] == ["Mia Member"]
    assert client.get(f"{API}/events/{eid}/attendees", headers=gym.headers["USER"]).status_code == 403

    # Full: a second member can't join until someone leaves.
    with TestingSessionLocal() as db:
        db.get(Member, gym.other_member_id).user_id = gym.user_ids["STAFF"]
        from app.models.user import UserRole, WorkspaceMember
        db.query(WorkspaceMember).filter(WorkspaceMember.user_id == gym.user_ids["STAFF"]).update({"role": UserRole.USER})
        db.commit()
    assert client.post(f"{API}/events/{eid}/rsvp", headers=gym.headers["STAFF"], json={"going": True}).status_code == 409
    assert client.post(f"{API}/events/{eid}/rsvp", headers=gym.headers["USER"], json={"going": False}).json()["going_count"] == 0
    assert client.post(f"{API}/events/{eid}/rsvp", headers=gym.headers["STAFF"], json={"going": True}).status_code == 200

    assert client.post(f"{API}/events/{eid}/cancel", headers=gym.headers["OWNER"]).json()["status"] == "cancelled"
    assert client.post(f"{API}/events/{eid}/rsvp", headers=gym.headers["USER"], json={"going": True}).status_code == 409


def test_events_are_per_gym_and_staff_only_to_edit():
    a, b = make_gym("Events A"), make_gym("Events B")
    eid = _event(a).json()["id"]
    assert client.get(f"{API}/events", headers=b.headers["OWNER"]).json() == []
    assert client.put(f"{API}/events/{eid}", headers=b.headers["OWNER"], json={"title": "Mine now"}).status_code == 404
    assert client.post(f"{API}/events/{eid}/rsvp", headers=b.headers["USER"], json={"going": True}).status_code == 404
    assert _event(a, "USER").status_code == 403
    assert _event(a, title=" ").status_code == 422
    past = (datetime.now(timezone.utc) - timedelta(days=3)).isoformat()
    assert _event(a, ends_at=past).status_code == 422
    assert client.put(f"{API}/events/{eid}", headers=a.headers["MANAGER"], json={"title": "Open day"}).json()["title"] == "Open day"
    assert len(client.get(f"{API}/events", headers=a.headers["USER"]).json()) == 1
    assert client.get(f"{API}/events?scope=past", headers=a.headers["USER"]).json() == []


# ─── Birthdays and breakdown ───────────────────────────────────────────


def test_birthday_wish_is_sent_once_in_app_only():
    from app.models.communication import NotificationDelivery
    from app.services.jobs import birthday_wishes

    gym = make_gym("Birthday Gym")
    morning = datetime(2027, 3, 9, 10, tzinfo=timezone.utc)
    _edit_member(gym.member_id, date_of_birth=date(1995, 3, 9))
    _edit_member(gym.other_member_id, date_of_birth=date(1995, 3, 10))
    with TestingSessionLocal() as db:
        birthday_wishes(db, now=morning.replace(hour=5))  # too early in the day
        q = db.query(NotificationDelivery).filter(NotificationDelivery.workspace_id == gym.id, NotificationDelivery.event_type == "birthday")
        assert q.count() == 0
        birthday_wishes(db, now=morning)
        birthday_wishes(db, now=morning + timedelta(hours=1))
        assert [(d.channel, d.member_id) for d in q.all()] == [("in_app", gym.member_id)]
        birthday_wishes(db, now=morning.replace(year=2028))
        assert q.count() == 2


def test_leap_day_birthdays():
    from app.services.birthdays import has_birthday_on

    leap = date(2000, 2, 29)
    assert has_birthday_on(leap, date(2027, 2, 28)) and not has_birthday_on(leap, date(2027, 3, 1))
    assert has_birthday_on(leap, date(2028, 2, 29)) and not has_birthday_on(leap, date(2028, 2, 28))


def test_dashboard_member_breakdown():
    gym = make_gym("Breakdown Gym")
    today = date.today()
    _edit_member(gym.member_id, gender="Female", date_of_birth=today.replace(year=today.year - 65, day=min(today.day, 28)),
                 trainer_id=gym.trainer_id)
    _edit_member(gym.other_member_id, gender="male")
    b = client.get(f"{API}/dashboard/metrics", headers=gym.headers["OWNER"]).json()["member_breakdown"]
    assert (b["total"], b["male"], b["female"], b["not_set"], b["senior"], b["personal_training"]) == (2, 1, 1, 0, 1, 1)
    assert [p["value"] for p in b["by_plan"]] == [1]


# ─── Payments recorded without naming a membership ─────────────────────


def _pay(gym, amount, member_id=None, **extra):
    r = client.post(f"{API}/payments/", headers=gym.headers["OWNER"],
                    json={"member_id": member_id or gym.member_id, "amount": amount, "method": "cash", **extra})
    assert r.status_code == 201, r.text
    return r.json()


def _label(gym):
    return client.get(f"{API}/members/{gym.member_id}", headers=gym.headers["OWNER"]).json()["payment"]


def _membership_id(gym):
    with TestingSessionLocal() as db:
        return db.query(Membership.id).filter(Membership.member_id == gym.member_id).order_by(Membership.start_date).first()[0]


def test_a_payment_without_a_membership_settles_what_the_member_owes():
    gym = make_gym("Desk Pay Gym")
    _pay(gym, 500)
    assert (_label(gym)["status"], _label(gym)["amount_due"]) == ("due", 1000.0)
    detail = client.get(f"{API}/memberships/{_membership_id(gym)}", headers=gym.headers["OWNER"]).json()
    assert (detail["amount_paid"], detail["balance_due"], detail["payment_status"]) == (500.0, 1000.0, "partial")
    too_much = client.post(f"{API}/payments/", headers=gym.headers["OWNER"], json={
        "member_id": gym.member_id, "amount": 1500, "method": "cash", "membership_id": _membership_id(gym)})
    assert too_much.status_code == 422
    _pay(gym, 1000)
    assert _label(gym)["status"] == "paid"
    assert client.get(f"{API}/payments/summary", headers=gym.headers["OWNER"]).json()["pending_dues"] == 0


def test_unnamed_payments_go_to_the_oldest_membership_first_even_a_cancelled_one():
    gym = make_gym("Oldest First Gym")
    with TestingSessionLocal() as db:
        db.add(Membership(workspace_id=gym.id, member_id=gym.member_id, plan_id=gym.plan_id, price_paid=1500.0,
                          start_date=date.today() - timedelta(days=60), end_date=date.today() - timedelta(days=30),
                          status=MemberStatus.CANCELLED))
        db.commit()
    _pay(gym, 1500)  # paid for the old membership; the current one is still owed
    assert (_label(gym)["status"], _label(gym)["amount_due"]) == ("due", 1500.0)
    _pay(gym, 1500)
    assert _label(gym)["status"] == "paid"


def test_unnamed_payment_never_clears_another_members_dues():
    gym = make_gym("Other Payer Gym")
    _pay(gym, 1500, member_id=gym.other_member_id)
    assert _label(gym)["status"] == "due"


def test_unnamed_payment_reduces_a_membership_bill_the_member_already_raised():
    gym = make_gym("Raised Bill Gym")
    with TestingSessionLocal() as db:
        db.add(Invoice(workspace_id=gym.id, invoice_number=f"INV-{gym.slug}", member_id=gym.member_id, subtotal=1500,
                       membership_id=_membership_id(gym), total_amount=1500, status="pending", due_date=date.today()))
        db.commit()
    _pay(gym, 1500)
    assert _label(gym)["status"] == "paid"


def test_staff_payment_list_names_the_member_newest_first():
    gym = make_gym("Ledger Gym")
    _pay(gym, 300)
    _pay(gym, 200, member_id=gym.other_member_id)
    rows = client.get(f"{API}/payments/", headers=gym.headers["OWNER"]).json()
    assert [(r["member_name"], r["amount"]) for r in rows] == [("Noor Walkin", 200), ("Mia Member", 300)]
