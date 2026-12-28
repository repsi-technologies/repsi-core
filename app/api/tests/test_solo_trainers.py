"""Solo trainers: their own space, clients who accept, online sessions, reminders and what they can't open."""
import uuid
from datetime import date, datetime, timedelta, timezone

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.models.communication import NotificationDelivery
from app.models.member import Member
from app.models.system import Notification
from app.models.trainer import TrainerClient, TrainingSession
from app.models.user import User, Workspace
from app.services import coaching_space
from tests.conftest import TestingSessionLocal
from tests.factories import make_gym

client = TestClient(app)
API = "/api/v1"


def _account(account_type: str, name: str = "Asha Coach") -> dict:
    """A verified account with no gym yet, signed in the way the app is."""
    from app.services.auth import AuthService

    db = TestingSessionLocal()
    try:
        user = User(email=f"{account_type[:4]}-{uuid.uuid4().hex[:10]}@example.com", full_name=name, hashed_password="!",
                    is_active=True, email_verified=True, fitness_mode="independent" if account_type == "independent" else None)
        db.add(user)
        db.commit()
        token = AuthService(db).issue_session(user).access_token
        return {"email": user.email, "id": user.id, "rep_id": user.rep_id, "headers": {"Authorization": f"Bearer {token}"}}
    finally:
        db.close()


def _coach(link: str | None = None, name: str = "Asha Coach") -> dict:
    a = _account("trainer", name)
    r = client.post(f"{API}/onboarding/coaching", headers=a["headers"],
                    json={"phone": "98765 43210", "specialization": "Strength", "default_meeting_link": link})
    assert r.status_code == 200, r.text
    s = r.json()["session"]
    return {**a, "headers": {"Authorization": f"Bearer {s['access_token']}"}, "ws": r.json()["workspace_id"], "user": s["user"]}


def _client_of(coach: dict, account: dict) -> str:
    """Invites the account, accepts, and returns the new client's member id."""
    inv = client.post(f"{API}/invitations/invite-by-rep-id", headers=coach["headers"], json={"rep_id": account["rep_id"]})
    assert inv.status_code == 201, inv.text
    ok = client.post(f"{API}/invitations/my-invites/{inv.json()['invite_id']}/accept", headers=account["headers"])
    assert ok.status_code == 200, ok.text
    sw = client.post(f"{API}/auth/switch-workspace", headers=account["headers"], json={"workspace_id": coach["ws"]})
    account["headers"] = {"Authorization": f"Bearer {sw.json()['access_token']}"}
    db = TestingSessionLocal()
    try:
        return db.query(Member).filter_by(workspace_id=coach["ws"], user_id=account["id"]).one().id
    finally:
        db.close()


@pytest.fixture(scope="module")
def coach():
    return _coach("https://meet.google.com/abc-defg-hij")


@pytest.fixture(scope="module")
def pair(coach):
    person = _account("independent", "Ravi Client")
    return {"account": person, "member_id": _client_of(coach, person)}


def test_signing_up_as_a_trainer_opens_a_ready_coaching_space(coach):
    me = coach["user"]
    assert me["workspace_kind"] == "coaching" and me["role"] == "OWNER" and me["onboarding_required"] is False
    assert me["gym_name"] == "Asha Coach Coaching"
    assert {t["key"] for t in me["tools_off"]} >= {"turnstile", "team", "branches", "machines"}
    # Asking again gives the same space, not a second one.
    again = client.post(f"{API}/onboarding/coaching", headers=coach["headers"], json={"phone": "9876543210"})
    assert again.json()["created"] is False and again.json()["workspace_id"] == coach["ws"]
    db = TestingSessionLocal()
    try:
        assert db.get(User, coach["id"]).phone_e164 is None  # nobody has verified this number
    finally:
        db.close()


def test_gym_only_tools_are_refused_by_the_server(coach):
    h = coach["headers"]
    for method, path in [("GET", "/branches"), ("GET", "/team"), ("GET", "/machines"), ("GET", "/attendance/biometric/devices"),
                         ("GET", "/staff-attendance/me"), ("GET", "/attendance/kiosks")]:
        r = client.request(method, API + path, headers=h)
        assert r.status_code == 403 and r.json()["detail"]["error_code"] == "GYM_ONLY_TOOL", (path, r.text)
    r = client.post(f"{API}/trainers", headers=h, json={"name": "Second Trainer", "phone": "9876500000", "email": "x@example.com"})
    assert r.status_code == 403
    someone = _account("independent")
    assert client.post(f"{API}/invitations/invite-by-rep-id", headers=h,
                       json={"rep_id": someone["rep_id"], "role": "trainer"}).status_code == 403
    assert client.post(f"{API}/invitations/direct-add", headers=h,
                       json={"name": "No Consent", "email": "nc@example.com", "role": "MEMBER"}).status_code in (403, 422)
    assert client.get(f"{API}/team/me/permissions", headers=h).status_code == 200


def test_a_gym_keeps_every_tool():
    gym = make_gym()
    assert client.get(f"{API}/branches", headers=gym.headers["OWNER"]).status_code == 200
    me = client.get(f"{API}/auth/me", headers=gym.headers["OWNER"]).json()
    assert me["workspace_kind"] == "gym" and me["tools_off"] == []
    assert client.get(f"{API}/coach/today", headers=gym.headers["OWNER"]).status_code == 404


def test_client_joins_only_after_accepting_and_is_on_the_list(coach, pair):
    clients = client.get(f"{API}/trainers/me/clients", headers=coach["headers"]).json()
    assert pair["member_id"] in {c["client_id"] for c in clients}
    db = TestingSessionLocal()
    try:
        links = db.query(TrainerClient).filter_by(workspace_id=coach["ws"], client_id=pair["member_id"]).all()
        assert len(links) == 1
    finally:
        db.close()

    unsure = _account("independent", "Not Yet")
    client.post(f"{API}/invitations/invite-by-rep-id", headers=coach["headers"], json={"rep_id": unsure["rep_id"]})
    sent = client.get(f"{API}/invitations/sent-invites", headers=coach["headers"]).json()["items"]
    assert [s["name"] for s in sent] == ["Not Yet"]
    clients = client.get(f"{API}/trainers/me/clients", headers=coach["headers"]).json()
    assert "Not Yet" not in {c["name"] for c in clients}
    assert client.post(f"{API}/invitations/sent-invites/{sent[0]['id']}/cancel", headers=coach["headers"]).status_code == 200
    assert client.get(f"{API}/invitations/my-invites", headers=unsure["headers"]).json()["items"] == []


def test_inviting_by_phone_needs_a_verified_number_and_hides_the_name(coach):
    person = _account("independent", "Hidden Name")
    ask = lambda: client.post(f"{API}/invitations/invite-by-rep-id", headers=coach["headers"], json={"rep_id": "91234 56780"})
    assert ask().status_code == 404  # typed on a profile, never verified
    db = TestingSessionLocal()
    try:
        db.get(User, person["id"]).phone_e164 = "+919123456780"
        db.commit()
    finally:
        db.close()
    r = ask()
    assert r.status_code == 201 and r.json()["user_name"] is None
    sent = client.get(f"{API}/invitations/sent-invites", headers=coach["headers"]).json()["items"]
    assert "Hidden Name" not in str(sent) and sent[0]["name"].endswith("780")


def test_online_sessions_need_an_https_link(coach, pair):
    h, when = coach["headers"], (datetime.now(timezone.utc) + timedelta(days=3)).replace(microsecond=0)
    me = client.get(f"{API}/trainers/me", headers=h).json()
    body = {"trainer_id": me["id"], "member_id": pair["member_id"], "starts_at": when.isoformat(), "online": True}
    for bad in ("http://meet.google.com/abc", "javascript:alert(1)", "https://", "https://user@evil.com/x", "meet.google.com/a"):
        assert client.post(f"{API}/appointments", headers=h, json={**body, "meeting_link": bad}).status_code == 422, bad
    r = client.post(f"{API}/appointments", headers=h, json=body)
    assert r.status_code == 201, r.text
    assert r.json()["meeting_link"] == "https://meet.google.com/abc-defg-hij"
    opens = datetime.fromisoformat(r.json()["join_opens_at"])
    assert (when - opens) == timedelta(minutes=15)
    mine = client.get(f"{API}/appointments", headers=pair["account"]["headers"]).json()
    assert [s["meeting_link"] for s in mine] == [r.json()["meeting_link"]] and mine[0]["trainer_name"] == "Asha Coach"

    later = when + timedelta(hours=5)
    assert client.post(f"{API}/appointments/{r.json()['id']}/reschedule", headers=pair["account"]["headers"],
                       json={"starts_at": later.isoformat()}).status_code == 403
    moved = client.post(f"{API}/appointments/{r.json()['id']}/reschedule", headers=h, json={"starts_at": later.isoformat()})
    assert moved.status_code == 200 and moved.json()["meeting_link"] == r.json()["meeting_link"]
    assert datetime.fromisoformat(moved.json()["starts_at"]) == later
    other = client.post(f"{API}/appointments", headers=h, json={**body, "starts_at": when.isoformat()})
    clash = client.post(f"{API}/appointments/{other.json()['id']}/reschedule", headers=h, json={"starts_at": later.isoformat()})
    assert clash.status_code == 409
    client.post(f"{API}/appointments/{other.json()['id']}/cancel", headers=h, json={"reason": "test"})

    plain = _coach(None, "No Link")
    pid = client.get(f"{API}/trainers/me", headers=plain["headers"]).json()["id"]
    r = client.post(f"{API}/appointments", headers=plain["headers"], json={
        "trainer_id": pid, "starts_at": when.isoformat(), "online": True})
    assert r.status_code == 422 and "meeting link" in r.json()["detail"]
    assert client.put(f"{API}/coach/settings", headers=plain["headers"], json={"default_meeting_link": "ftp://x.y"}).status_code == 422


def test_today_shows_sessions_plans_ending_and_fees(coach, pair):
    h = coach["headers"]
    plan = client.post(f"{API}/memberships/plans", headers=h, json={"name": "PT monthly", "price": 4000, "duration_months": 1})
    assert plan.status_code in (200, 201), plan.text
    start = date.today() - timedelta(days=27)
    r = client.post(f"{API}/memberships/", headers=h, json={
        "member_id": pair["member_id"], "plan_id": plan.json()["id"], "start_date": start.isoformat()})
    assert r.status_code in (200, 201), r.text
    db = TestingSessionLocal()
    try:
        me = coaching_space.me(db, coach["ws"])
        db.add(TrainingSession(workspace_id=coach["ws"], trainer_id=me.id, client_id=pair["member_id"], title="Leg day",
                               scheduled_at=datetime.now(timezone.utc), duration_minutes=60))
        db.commit()
    finally:
        db.close()
    t = client.get(f"{API}/coach/today", headers=h).json()
    assert [s["title"] for s in t["sessions"]] == ["Leg day"] and t["sessions"][0]["member_name"] == "Ravi Client"
    assert [p["plan_name"] for p in t["plans_ending"]] == ["PT monthly"]
    assert t["fees_due_total"] == 4000 and t["fees_due"][0]["member_id"] == pair["member_id"]
    assert client.get(f"{API}/coach/today", headers=pair["account"]["headers"]).status_code == 403


def test_form_checks_and_injuries_stay_between_trainer_and_client(coach, pair):
    mine, h = pair["account"]["headers"], coach["headers"]
    assert client.post(f"{API}/coach/form-checks", headers=mine, json={"exercise": "Squat", "video_url": "http://x.com/v"}).status_code == 422
    f = client.post(f"{API}/coach/form-checks", headers=mine, json={"exercise": "Squat", "video_url": "https://youtu.be/abc", "note": "Knees ok?"})
    assert f.status_code == 201, f.text
    done = client.post(f"{API}/coach/form-checks/{f.json()['id']}/feedback", headers=h, json={"feedback": "Sit back a little more."})
    assert done.status_code == 200
    assert client.post(f"{API}/coach/form-checks/{f.json()['id']}/feedback", headers=mine, json={"feedback": "x y"}).status_code == 403
    assert client.get(f"{API}/coach/form-checks", headers=mine).json()[0]["feedback"] == "Sit back a little more."

    url = f"{API}/coach/clients/{pair['member_id']}/injuries"
    assert client.put(url, headers=h, json={"injuries": "Left knee"}).status_code == 200
    assert client.get(url, headers=mine).json()["injuries"] == "Left knee"
    assert client.get(f"{API}/coach/clients/me/injuries", headers=mine).json()["injuries"] == "Left knee"
    assert client.get(f"{API}/coach/clients/me/injuries", headers=h).status_code == 404

    other = _account("independent", "Other Client")
    _client_of(coach, other)
    assert client.get(url, headers=other["headers"]).status_code == 404
    assert client.get(f"{API}/coach/form-checks", headers=other["headers"]).json() == []
    stranger = _coach(None, "Another Coach")
    assert client.get(url, headers=stranger["headers"]).status_code == 404
    assert client.post(f"{API}/coach/form-checks/{f.json()['id']}/feedback", headers=stranger["headers"], json={"feedback": "hello"}).status_code == 404


def test_a_client_can_have_a_gym_and_a_trainer_and_neither_sees_the_other(coach):
    gym = make_gym("Iron House")
    db = TestingSessionLocal()
    try:
        account = {"id": gym.user_ids["USER"], "rep_id": db.get(User, gym.user_ids["USER"]).rep_id, "headers": gym.headers["USER"]}
    finally:
        db.close()
    member_id = _client_of(coach, account)
    kinds = {w["workspace_id"]: w["kind"] for w in client.get(f"{API}/auth/me/workspaces", headers=account["headers"]).json()}
    assert kinds == {gym.id: "gym", coach["ws"]: "coaching"}
    assert client.get(f"{API}/members/{gym.member_id}", headers=coach["headers"]).status_code == 404
    assert client.get(f"{API}/members/{member_id}", headers=gym.headers["OWNER"]).status_code == 404


def test_reminders_go_out_once_a_day_before_and_an_hour_before(coach, pair):
    db = TestingSessionLocal()
    try:
        me = coaching_space.me(db, coach["ws"])
        start = datetime.now(timezone.utc) + timedelta(days=10)
        appt = TrainingSession(workspace_id=coach["ws"], trainer_id=me.id, client_id=pair["member_id"], title="Pull day",
                               scheduled_at=start, duration_minutes=60)
        gym = make_gym()
        elsewhere = TrainingSession(workspace_id=gym.id, trainer_id=gym.trainer_id, client_id=gym.member_id, title="Gym PT",
                                    scheduled_at=start, duration_minutes=60)
        db.add_all([appt, elsewhere])
        db.commit()
        for hours in (20, 19, 0.5, 0.4):
            coaching_space.send_session_reminders(db, now=start - timedelta(hours=hours))
        rows = db.query(NotificationDelivery).filter_by(event_type="session_reminder", channel="in_app", member_id=pair["member_id"])
        assert rows.count() == 2
        assert db.query(NotificationDelivery).filter_by(event_type="session_reminder", workspace_id=gym.id).count() == 0
        assert db.query(Notification).filter(Notification.user_id == coach["id"], Notification.title.like("Session soon%")).count() == 1
        appt.status = "CANCELLED"
        db.commit()
    finally:
        db.close()


def test_diet_plans_are_part_of_the_price_for_solo_trainers(coach, monkeypatch):
    from app.core.config import settings
    from app.middleware.entitlements import has_addon

    monkeypatch.setattr(settings, "SAAS_BILLING_ENABLED", True)
    gym = make_gym()
    db = TestingSessionLocal()
    try:
        from app.core import saas_catalog
        from app.models.saas import SaasPlan
        from app.services.saas_billing import saas_subscription_if_enabled, sync_catalog

        sync_catalog(db)
        for ws_id, expected in ((coach["ws"], True), (gym.id, False)):
            sub = saas_subscription_if_enabled(db, ws_id)
            flex = db.query(SaasPlan).filter_by(code=saas_catalog.FLEX_PLAN_CODE).first()
            sub.plan_id, sub.status, sub.addons = flex.id, "active", None
            db.flush()
            assert has_addon(db, ws_id, "diet_plans") is expected
    finally:
        db.rollback()
        db.close()
