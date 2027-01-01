"""Per-plan usage limits: every path that adds a member, trainer, staff account or branch respects the quota."""
import hashlib
import uuid
from datetime import date

from fastapi.testclient import TestClient

from app.main import app
from app.models.billing import GymSubscription
from app.models.invitation import GymInvitation, InvitationStatus
from app.models.member import Member, Membership, MemberStatus
from app.services.billing import BillingService
from tests.conftest import TestingSessionLocal

client = TestClient(app)
API = "/api/v1"


def uid() -> str:
    return uuid.uuid4().hex[:8]


def register_owner(prefix: str) -> tuple[dict, str]:
    res = client.post(f"{API}/auth/register", json={
        "full_name": f"{prefix} Owner",
        "email": f"{prefix}.{uid()}@example.com",
        "password": "Password123!",
        "gym_name": f"{prefix} Gym {uid()}",
        "gym_phone": "+91 99999 00000",
        "gym_city": "Pune",
    })
    assert res.status_code == 201, res.text
    body = res.json()
    return {"Authorization": f"Bearer {body['access_token']}"}, body["workspace_id"]


def set_limits(workspace_id: str, **limits) -> None:
    db = TestingSessionLocal()
    try:
        sub = BillingService.get_or_create_workspace_subscription(db, workspace_id)
        for key, value in limits.items():
            setattr(sub, f"custom_{key}_limit", value)
        db.commit()
    finally:
        db.close()


def usage(headers: dict) -> dict:
    res = client.get(f"{API}/billing/entitlements", headers=headers)
    assert res.status_code == 200, res.text
    return res.json()["usage"]


def add_member(headers: dict, n: int):
    return client.post(f"{API}/members", headers=headers, json={
        "first_name": f"Limit{n}", "last_name": "Member",
        "email": f"limit{n}.{uid()}@example.com", "phone": f"+91 98{uid()[:3].replace('a', '1')}{n:05d}"[:17],
    })


def test_gym_members_do_not_consume_staff_quota():
    headers, ws = register_owner("staffcount")
    set_limits(ws, member=50)
    for n in range(3):
        assert add_member(headers, n).status_code == 201
    u = usage(headers)
    assert u["members"]["current"] == 3
    assert u["staff"]["current"] == 0  # owner and USER-role members are not staff


def test_member_limit_blocks_create_import_and_reactivation():
    headers, ws = register_owner("memberlimit")
    set_limits(ws, member=2)
    first = add_member(headers, 1)
    assert first.status_code == 201, first.text
    assert add_member(headers, 2).status_code == 201

    blocked = add_member(headers, 3)
    assert blocked.status_code == 409
    assert blocked.json()["detail"]["error_code"] == "PLAN_LIMIT_REACHED"

    # CSV/batch import records a per-row error instead of silently exceeding the quota.
    res = client.post(f"{API}/members/import-batch", headers=headers, json=[
        {"first_name": "Over", "last_name": "Quota", "phone": "+919811100001", "email": f"over.{uid()}@example.com"},
    ])
    assert res.status_code == 200, res.text
    body = res.json()
    assert body.get("imported", 0) == 0
    assert any("Limit reached" in (d.get("message") or "") for d in body["details"])

    # Deactivate one member, fill the freed slot, then reactivation must be refused.
    member_id = first.json()["id"]
    r = client.post(f"{API}/members/{member_id}/status", headers=headers, json={"status": "inactive", "reason": "Left"})
    assert r.status_code == 200, r.text
    assert add_member(headers, 4).status_code == 201
    r = client.post(f"{API}/members/{member_id}/status", headers=headers, json={"status": "active"})
    assert r.status_code == 409
    assert r.json()["detail"]["resource"] == "members"


def test_direct_add_member_respects_limit():
    headers, ws = register_owner("directadd")
    set_limits(ws, member=0)
    r = client.post(f"{API}/invitations/direct-add", headers=headers, json={
        "name": "Direct Member", "email": f"direct.{uid()}@example.com", "role": "member",
    })
    assert r.status_code == 409
    assert r.json()["detail"]["error_code"] == "PLAN_LIMIT_REACHED"


def _reissue_token(email: str) -> str:
    db = TestingSessionLocal()
    try:
        inv = (
            db.query(GymInvitation)
            .filter(GymInvitation.email == email.lower(), GymInvitation.status == InvitationStatus.PENDING)
            .order_by(GymInvitation.created_at.desc())
            .first()
        )
        raw = f"limit-token-{uid()}{uid()}"
        inv.token_hash = hashlib.sha256(raw.encode()).hexdigest()
        db.commit()
        return raw
    finally:
        db.close()


def test_staff_invitation_accept_respects_staff_limit():
    headers, ws = register_owner("stafflimit")
    set_limits(ws, staff=0)
    email = f"desk.{uid()}@example.com"
    inv = client.post(f"{API}/invitations", headers=headers, json={"name": "Front Desk", "email": email, "role": "staff"})
    assert inv.status_code == 201, inv.text
    r = client.post(f"{API}/invitations/accept", json={"token": _reissue_token(email), "password": "DeskPass123!"})
    assert r.status_code == 409, r.text
    assert r.json()["detail"]["resource"] == "staff"

    # Raising the limit lets the same invitation through; the rejected attempt left no partial rows.
    set_limits(ws, staff=1)
    r = client.post(f"{API}/invitations/accept", json={"token": _reissue_token(email), "password": "DeskPass123!"})
    assert r.status_code == 200, r.text
    assert usage(headers)["staff"]["current"] == 1


def test_branch_creation_respects_branch_limit():
    headers, ws = register_owner("branchlimit")
    set_limits(ws, branch=1)
    r = client.post(f"{API}/branches", headers=headers, json={"name": f"Second Branch {uid()}"})
    assert r.status_code == 409, r.text
    assert r.json()["detail"]["resource"] == "branches"


def test_custom_limit_is_resolved_per_workspace():
    _, ws_a = register_owner("isoA")
    headers_b, ws_b = register_owner("isoB")
    set_limits(ws_a, member=0)
    # Workspace B is unaffected by A's override.
    assert add_member(headers_b, 7).status_code == 201
    db = TestingSessionLocal()
    try:
        sub_b = db.query(GymSubscription).filter(GymSubscription.workspace_id == ws_b).first()
        assert sub_b.custom_member_limit is None
    finally:
        db.close()


def _join(headers: dict, role: str) -> str:
    """Adds someone to the team through an invitation and returns their team id."""
    email = f"{role}.{uid()}@example.com"
    inv = client.post(f"{API}/invitations", headers=headers, json={"name": f"New {role}", "email": email, "role": role})
    assert inv.status_code == 201, inv.text
    r = client.post(f"{API}/invitations/accept", json={"token": _reissue_token(email), "password": "TeamPass123!"})
    assert r.status_code == 200, r.text
    return next(m["id"] for m in client.get(f"{API}/team", headers=headers).json() if m["email"] == email)


def test_switching_staff_back_on_respects_staff_limit():
    headers, ws = register_owner("staffback")
    set_limits(ws, staff=1)
    first = _join(headers, "staff")
    assert client.put(f"{API}/team/{first}", headers=headers, json={"is_active": False}).status_code == 200
    second = _join(headers, "staff")  # takes the only place
    r = client.put(f"{API}/team/{first}", headers=headers, json={"is_active": True})
    assert r.status_code == 409, r.text
    assert r.json()["detail"]["resource"] == "staff"
    assert usage(headers)["staff"]["current"] == 1
    # Changes that add nobody still work at the limit.
    assert client.put(f"{API}/team/{second}", headers=headers, json={"branch_ids": []}).status_code == 200


def test_changing_a_role_to_trainer_respects_trainer_limit():
    headers, ws = register_owner("roleswap")
    set_limits(ws, staff=2, trainer=0)
    member = _join(headers, "staff")
    r = client.put(f"{API}/team/{member}", headers=headers, json={"role": "TRAINER"})
    assert r.status_code == 409, r.text
    assert r.json()["detail"]["resource"] == "trainers"
    set_limits(ws, trainer=1)
    assert client.put(f"{API}/team/{member}", headers=headers, json={"role": "TRAINER"}).status_code == 200


def test_switching_a_trainer_back_on_respects_trainer_limit():
    headers, ws = register_owner("trainerback")
    set_limits(ws, trainer=1)

    def add(n):
        return client.post(f"{API}/trainers", headers=headers, json={
            "name": f"Coach {n}", "email": f"coach{n}.{uid()}@example.com", "phone": f"+9198765{n:05d}", "specialization": "Strength"})

    first = add(41001)
    assert first.status_code == 201, first.text
    tid = first.json()["id"]
    assert client.patch(f"{API}/trainers/{tid}", headers=headers, json={"status": "INACTIVE"}).status_code == 200
    assert add(41002).status_code == 201
    r = client.patch(f"{API}/trainers/{tid}", headers=headers, json={"status": "ACTIVE"})
    assert r.status_code == 409, r.text
    assert r.json()["detail"]["resource"] == "trainers"


def test_a_trainers_clients_wait_while_the_trainer_is_off():
    from app.models.trainer import TrainerClient, TrainerClientStatus

    headers, ws = register_owner("trainerpause")
    trainer = client.post(f"{API}/trainers", headers=headers, json={
        "name": "Coach Pause", "email": f"pause.{uid()}@example.com", "phone": "+919876541010", "specialization": "Strength"}).json()["id"]
    links = []
    for n in range(2):
        made = add_member(headers, 60 + n)
        assert made.status_code == 201, made.text
        r = client.post(f"{API}/trainer-client/assign", headers=headers, json={"trainer_id": trainer, "client_id": made.json()["id"]})
        assert r.status_code == 200, r.text
        links.append(r.json()["id"])
    # One client was paused by hand, before the trainer was switched off.
    assert client.patch(f"{API}/trainer-client/{links[1]}", headers=headers, json={"status": "INACTIVE"}).status_code == 200

    def states() -> list:
        with TestingSessionLocal() as db:
            return [db.get(TrainerClient, i).status for i in links]

    for status in ("INACTIVE", "SUSPENDED"):
        r = client.patch(f"{API}/trainers/{trainer}", headers=headers, json={"status": status})
        assert r.status_code == 200, r.text
        assert r.json()["status"] == status
        assert states() == [TrainerClientStatus.INACTIVE, TrainerClientStatus.INACTIVE]
        assert client.patch(f"{API}/trainers/{trainer}", headers=headers, json={"status": "ACTIVE"}).status_code == 200
        assert states() == [TrainerClientStatus.ACTIVE, TrainerClientStatus.INACTIVE]


def test_switching_a_trainer_back_on_in_the_team_list_respects_trainer_limit():
    headers, ws = register_owner("teamtrainer")
    set_limits(ws, trainer=1, staff=1)
    first = _join(headers, "trainer")
    assert client.put(f"{API}/team/{first}", headers=headers, json={"is_active": False}).status_code == 200
    _join(headers, "trainer")
    r = client.put(f"{API}/team/{first}", headers=headers, json={"is_active": True})
    assert r.status_code == 409, r.text
    assert r.json()["detail"]["resource"] == "trainers"
    set_limits(ws, trainer=2)
    assert client.put(f"{API}/team/{first}", headers=headers, json={"is_active": True}).status_code == 200
    assert usage(headers)["trainers"]["current"] == 2


def test_reopening_a_branch_respects_branch_limit():
    headers, ws = register_owner("branchreopen")
    set_limits(ws, branch=2)
    assert client.post(f"{API}/branches", headers=headers, json={"name": f"Main Branch {uid()}"}).status_code == 201
    branch = client.post(f"{API}/branches", headers=headers, json={"name": f"Second Branch {uid()}"})
    assert branch.status_code == 201, branch.text
    url = f"{API}/branches/{branch.json()['id']}"
    assert client.post(f"{url}/deactivate", headers=headers).status_code == 200
    set_limits(ws, branch=1)  # a smaller plan
    r = client.post(f"{url}/activate", headers=headers)
    assert r.status_code == 409, r.text
    assert r.json()["detail"]["resource"] == "branches"
    set_limits(ws, branch=2)
    assert client.post(f"{url}/activate", headers=headers).status_code == 200
    # Opening one that is already open changes nothing, so it is never refused.
    set_limits(ws, branch=1)
    assert client.post(f"{url}/activate", headers=headers).status_code == 200


def test_bringing_back_a_lapsed_member_respects_member_limit():
    headers, ws = register_owner("lapsed")
    set_limits(ws, member=1)
    member_id = add_member(headers, 1).json()["id"]
    plan = client.post(f"{API}/memberships/plans", headers=headers, json={"name": "Monthly", "price": 1000, "duration_months": 1})
    assert plan.status_code == 201, plan.text
    plan_id = plan.json()["id"]
    with TestingSessionLocal() as db:
        db.get(Member, member_id).status = MemberStatus.EXPIRED
        db.commit()
    assert add_member(headers, 2).status_code == 201  # takes the free place

    def periods() -> int:
        with TestingSessionLocal() as db:
            return db.query(Membership).filter_by(member_id=member_id).count()

    before = periods()
    renew = client.post(f"{API}/members/{member_id}/renew", headers=headers, json={"plan_id": plan_id})
    assign = client.post(f"{API}/memberships/", headers=headers, json={
        "member_id": member_id, "plan_id": plan_id, "start_date": date.today().isoformat()})
    for r in (renew, assign):
        assert r.status_code == 409, r.text
        assert r.json()["detail"]["error_code"] == "PLAN_LIMIT_REACHED"
    assert periods() == before  # refused before anything was written

    set_limits(ws, member=2)
    assert client.post(f"{API}/members/{member_id}/renew", headers=headers, json={"plan_id": plan_id}).status_code == 200
    # Someone already counted can always renew, even in a gym that is over its limit.
    set_limits(ws, member=1)
    assert client.post(f"{API}/members/{member_id}/renew", headers=headers, json={"plan_id": plan_id}).status_code == 200
