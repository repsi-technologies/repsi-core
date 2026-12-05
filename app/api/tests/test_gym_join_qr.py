"""An independent user joins a gym (request -> owner approves) and checks in by scanning the
entrance QR straight from personal mode. Non-members are told to join; nothing is auto-granted."""
import uuid

from fastapi.testclient import TestClient

from app.main import app
from app.models.member import Member
from tests.conftest import TestingSessionLocal, give_active_membership

client = TestClient(app)


def _h(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _independent(email: str) -> dict:
    res = client.post("/api/v1/auth/register/member", json={
        "full_name": "Solo Lifter", "email": email, "password": "Password123!", "account_type": "independent",
    })
    assert res.status_code == 201, res.text
    return res.json()


def test_independent_user_joins_gym_then_checks_in_by_qr_from_personal_mode():
    uid = uuid.uuid4().hex[:6]
    owner = client.post("/api/v1/auth/register", json={
        "full_name": "QR Owner", "email": f"qr-owner-{uid}@example.com", "password": "Password123!",
        "gym_name": f"QR Gym {uid}",
    }).json()
    h_owner = _h(owner["access_token"])
    ws_id, slug = owner["workspace_id"], owner["workspace_slug"]
    qr = client.get("/api/v1/attendance/qr", headers=h_owner).json()
    payload = f"repsi://gym/checkin?token={qr['token']}&gym_id={ws_id}"

    solo = _independent(f"qr-solo-{uid}@example.com")
    h_solo = _h(solo["access_token"])

    # Not a member yet: scanning tells them how to join and grants nothing.
    r = client.post("/api/v1/attendance/qr-check-in", headers=h_solo, json={"qr": payload})
    assert r.status_code == 403, r.text
    detail = r.json()["detail"]
    assert detail["code"] == "not_a_member" and detail["join_code"] == slug

    # Join request -> visible to the owner -> approved.
    join = client.post("/api/v1/invitations/join-by-code", headers=h_solo, json={"code": slug})
    assert join.status_code == 200 and join.json()["status"] == "pending", join.text
    pending = client.get("/api/v1/invitations/join-requests", headers=h_owner).json()
    assert any(p["id"] == join.json()["request_id"] for p in (pending.get("items", pending) if isinstance(pending, dict) else pending))
    assert client.post(f"/api/v1/invitations/join-requests/{join.json()['request_id']}/approve",
                       headers=h_owner).status_code == 200

    # Still in personal mode (no workspace switch); give them an active plan, then scan.
    with TestingSessionLocal() as db:
        member = db.query(Member).filter(Member.workspace_id == ws_id, Member.user_id == solo["user"]["id"]).one()
        member_id = member.id
    give_active_membership(ws_id, member_id)
    r = client.post("/api/v1/attendance/qr-check-in", headers=h_solo, json={"qr": payload})
    assert r.status_code == 201, r.text
    body = r.json()
    assert body["workspace_id"] == ws_id and body["attendance"]["member_id"] == member_id

    # The owner sees them inside; a forged or inactive token is refused.
    inside = client.get("/api/v1/attendance/currently-inside", headers=h_owner).json()
    assert any(row.get("member_id") == member_id for row in inside)
    bad = client.post("/api/v1/attendance/qr-check-in", headers=h_solo, json={"qr": "repsi://gym/checkin?token=rep_fake"})
    assert bad.status_code == 400

    # The owner's own QR can't be used against another gym's workspace context.
    other = client.post("/api/v1/auth/register", json={
        "full_name": "Other", "email": f"qr-other-{uid}@example.com", "password": "Password123!", "gym_name": f"Other {uid}",
    }).json()
    wrong = client.post("/api/v1/attendance/check-in", headers=_h(other["access_token"]),
                        json={"qr_token": payload, "member_id": member_id})
    assert wrong.status_code in (400, 404)


def test_owner_dashboard_shows_join_requests_and_inside_now():
    uid = uuid.uuid4().hex[:6]
    owner = client.post("/api/v1/auth/register", json={
        "full_name": "Dash Owner", "email": f"dash-owner-{uid}@example.com", "password": "Password123!",
        "gym_name": f"Dash Gym {uid}",
    }).json()
    h_owner = _h(owner["access_token"])
    before = client.get("/api/v1/dashboard/metrics", headers=h_owner).json()
    assert before["pending_join_requests"] == 0 and before["inside_now"] == 0

    solo = _independent(f"dash-solo-{uid}@example.com")
    assert client.post("/api/v1/invitations/join-by-code", headers=_h(solo["access_token"]),
                       json={"code": owner["workspace_slug"]}).json()["status"] == "pending"
    after = client.get("/api/v1/dashboard/metrics", headers=h_owner).json()
    assert after["pending_join_requests"] == 1
    for key in ("new_members_this_month", "checkins_this_week", "checkins_last_week"):
        assert isinstance(after[key], int)


def test_trainer_code_and_rep_id_invites_need_acceptance():
    uid = uuid.uuid4().hex[:6]
    owner = client.post("/api/v1/auth/register", json={
        "full_name": "Coach Owner", "email": f"tr-owner-{uid}@example.com", "password": "Password123!",
        "gym_name": f"Coach Gym {uid}",
    }).json()
    h_owner = _h(owner["access_token"])
    ws_id, slug = owner["workspace_id"], owner["workspace_slug"]

    # 1) Trainer code "TR-<gym code>" -> trainer request -> owner approves -> trainer, not a member.
    coach = _independent(f"tr-coach-{uid}@example.com")
    join = client.post("/api/v1/invitations/join-by-code", headers=_h(coach["access_token"]), json={"code": f"TR-{slug}"})
    assert join.status_code == 200 and join.json()["requested_role"] == "trainer", join.text
    rows = client.get("/api/v1/invitations/join-requests", headers=h_owner).json()["items"]
    assert next(p for p in rows if p["id"] == join.json()["request_id"])["requested_role"] == "trainer"
    assert client.post(f"/api/v1/invitations/join-requests/{join.json()['request_id']}/approve", headers=h_owner).status_code == 200
    trainers = client.get("/api/v1/trainers", headers=h_owner).json()
    items = trainers.get("items", trainers) if isinstance(trainers, dict) else trainers
    assert any(t.get("user_id") == coach["user"]["id"] for t in items)
    with TestingSessionLocal() as db:
        assert db.query(Member).filter(Member.workspace_id == ws_id, Member.user_id == coach["user"]["id"]).count() == 0

    # 2) Invite by REP ID: nothing is granted until the person accepts; they see it in-app.
    other = _independent(f"tr-other-{uid}@example.com")
    h_other = _h(other["access_token"])
    rep_id = client.get("/api/v1/auth/me", headers=h_other).json()["rep_id"]
    assert rep_id and rep_id.startswith("REP")
    inv = client.post("/api/v1/invitations/invite-by-rep-id", headers=h_owner, json={"rep_id": rep_id.lower(), "role": "member"})
    assert inv.status_code == 201, inv.text
    assert client.post(f"/api/v1/invitations/join-requests/{inv.json()['invite_id']}/approve", headers=h_owner).status_code in (404, 409)
    with TestingSessionLocal() as db:
        assert db.query(Member).filter(Member.workspace_id == ws_id, Member.user_id == other["user"]["id"]).count() == 0
    notes = client.get("/api/v1/notifications", headers=h_other).json()
    assert notes["unread_count"] >= 1 and "invited you" in notes["items"][0]["title"]
    mine = client.get("/api/v1/invitations/my-invites", headers=h_other).json()["items"]
    assert [i["id"] for i in mine] == [inv.json()["invite_id"]]
    assert client.post(f"/api/v1/invitations/my-invites/{mine[0]['id']}/accept", headers=h_other).json()["status"] == "joined"
    with TestingSessionLocal() as db:
        assert db.query(Member).filter(Member.workspace_id == ws_id, Member.user_id == other["user"]["id"]).count() == 1
    assert client.post("/api/v1/invitations/invite-by-rep-id", headers=h_owner,
                       json={"rep_id": "REPNOPE00"}).status_code == 404
    assert client.post("/api/v1/invitations/invite-by-rep-id", headers=h_other,
                       json={"rep_id": rep_id}).status_code == 403
