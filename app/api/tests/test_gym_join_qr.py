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


def test_independent_trainer_requests_to_coach_and_owner_adds_trainer_by_id():
    uid = uuid.uuid4().hex[:6]
    owner = client.post("/api/v1/auth/register", json={
        "full_name": "Coach Owner", "email": f"tr-owner-{uid}@example.com", "password": "Password123!",
        "gym_name": f"Coach Gym {uid}",
    }).json()
    h_owner = _h(owner["access_token"])
    slug = owner["workspace_slug"]

    # 1) An independent trainer asks to coach here with the gym code; the owner approves.
    coach = _independent(f"tr-coach-{uid}@example.com")
    join = client.post("/api/v1/invitations/join-by-code", headers=_h(coach["access_token"]),
                       json={"code": slug, "as_role": "trainer"})
    assert join.status_code == 200 and join.json()["status"] == "pending", join.text
    pending = client.get("/api/v1/invitations/join-requests", headers=h_owner).json()["items"]
    row = next(p for p in pending if p["id"] == join.json()["request_id"])
    assert row["requested_role"] == "trainer"
    assert client.post(f"/api/v1/invitations/join-requests/{row['id']}/approve", headers=h_owner).status_code == 200
    trainers = client.get("/api/v1/trainers", headers=h_owner).json()
    items = trainers.get("items", trainers) if isinstance(trainers, dict) else trainers
    assert any(t.get("user_id") == coach["user"]["id"] for t in items)
    with TestingSessionLocal() as db:  # trainers are not added to the member list
        assert db.query(Member).filter(Member.workspace_id == owner["workspace_id"],
                                       Member.user_id == coach["user"]["id"]).count() == 0

    # 2) The owner adds another independent trainer directly by their REPSI ID.
    other = _independent(f"tr-other-{uid}@example.com")
    res = client.post("/api/v1/invitations/add-trainer-by-id", headers=h_owner, json={"user_ref": other["user"]["id"]})
    assert res.status_code == 201, res.text
    assert client.post("/api/v1/invitations/add-trainer-by-id", headers=h_owner,
                       json={"user_ref": "usr_does_not_exist"}).status_code == 404
    # A member can't add trainers.
    assert client.post("/api/v1/invitations/add-trainer-by-id", headers=_h(other["access_token"]),
                       json={"user_ref": coach["user"]["id"]}).status_code == 403
