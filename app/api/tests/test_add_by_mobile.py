"""Owners add members and trainers with a name and mobile number; the person then signs in with that number."""
from datetime import timedelta

from app.models.member import Member, Membership, MembershipPlan, MemberStatus
from app.models.user import User, WorkspaceMember
from app.services.membership_lifecycle import workspace_today
from tests.conftest import TestingSessionLocal
from tests.test_identity_onboarding import API, auth, client, legacy_phone_signup, uid, unique_phone


def _gym() -> dict:
    r = client.post(f"{API}/auth/register", json={
        "full_name": "Gym Owner", "email": f"own_{uid()}@example.com", "password": "Str0ngPass!",
        "gym_name": f"Gym {uid()}", "gym_phone": f"+91{unique_phone()[-10:]}", "gym_city": "Chennai"})
    assert r.status_code == 201, r.text
    return {"h": auth(r.json()["access_token"]), "ws": r.json()["workspace_id"]}


def _otp_sign_in(phone: str) -> dict:
    assert client.post(f"{API}/auth/otp/request", json={"phone": phone, "country": "IN"}).status_code == 200
    r = client.post(f"{API}/auth/otp/verify", json={"phone": phone, "country": "IN", "code": "123456"})
    assert r.status_code == 200, r.text
    return r.json()


def test_member_added_by_name_and_mobile_can_sign_in():
    gym, phone = _gym(), unique_phone()
    added = client.post(f"{API}/members", headers=gym["h"],
                        json={"first_name": "Meena", "last_name": "Ravi", "phone": phone})
    assert added.status_code == 201, added.text
    db = TestingSessionLocal()
    # The typed number is not a sign-in identifier until its owner proves it.
    assert db.query(User).filter(User.phone.like(f"%{phone[-8:]}%")).count() == 0

    session = _otp_sign_in(phone)
    assert session["status"] != "registration_required"
    me = client.get(f"{API}/auth/me", headers=auth(session["token"]["access_token"])).json()
    assert me["full_name"] == "Meena Ravi"
    assert me["email"] == ""  # the internal placeholder address is never shown
    assert me["phone_verified"] is True
    mine = client.get(f"{API}/members/me", headers=auth(session["token"]["access_token"]))
    assert mine.status_code == 200 and mine.json()["id"] == added.json()["id"]
    db.close()


def test_trainer_added_by_name_and_mobile_can_sign_in():
    gym, phone = _gym(), unique_phone()
    body = {"name": "Vikram Rathore", "phone": phone}
    added = client.post(f"{API}/trainers", headers=gym["h"], json=body)
    assert added.status_code == 201, added.text
    assert client.post(f"{API}/trainers", headers=gym["h"], json=body).status_code == 400

    session = _otp_sign_in(phone)
    db = TestingSessionLocal()
    user = db.query(User).filter(User.phone_verified.is_(True), User.phone.like(f"%{phone[-8:]}%")).one()
    role = db.query(WorkspaceMember).filter_by(user_id=user.id, workspace_id=gym["ws"]).one().role
    assert str(getattr(role, "value", role)) == "TRAINER"
    # No shared default password exists any more.
    for pw in ("TrainerPass123!", "CrmPassword123!"):
        assert client.post(f"{API}/auth/login", json={"email": user.email, "password": pw}).status_code in (400, 401)
    assert session["token"]["access_token"]
    db.close()


def test_number_nobody_added_still_goes_to_sign_up():
    assert _otp_sign_in(unique_phone())["status"] == "registration_required"


def test_same_member_number_with_and_without_country_code_is_a_duplicate():
    gym, phone = _gym(), unique_phone()
    bare = phone[-10:]
    assert client.post(f"{API}/members", headers=gym["h"], json={"first_name": "A", "phone": f"+91{bare}"}).status_code == 201
    r = client.post(f"{API}/members", headers=gym["h"], json={"first_name": "B", "phone": bare})
    assert r.status_code == 400 and "phone number" in r.json()["detail"]


def test_converting_a_lead_never_touches_an_existing_login():
    gym = _gym()
    person = legacy_phone_signup()
    lead = client.post(f"{API}/crm/leads", headers=gym["h"], json={
        "first_name": "Asha", "last_name": "Rao", "phone": person["phone"], "email": person["email"]})
    assert lead.status_code in (200, 201), lead.text
    r = client.post(f"{API}/crm/leads/{lead.json()['id']}/convert", headers=gym["h"], json={"password": "Hijacked123!"})
    assert r.status_code == 200, r.text
    login = lambda pw: client.post(f"{API}/auth/login", json={"email": person["email"], "password": pw}).status_code
    assert login("Hijacked123!") != 200
    assert login(person["password"]) == 200


def test_renewal_list_has_one_row_per_member_from_the_latest_membership():
    gym = _gym()
    ids = [client.post(f"{API}/members", headers=gym["h"], json={"first_name": n, "phone": unique_phone()}).json()["id"]
           for n in ("Renewed", "Due", "Longgone", "Left")]
    db = TestingSessionLocal()
    today = workspace_today(db, gym["ws"])
    plan = MembershipPlan(workspace_id=gym["ws"], name=f"M{uid()}", price=1000, duration_months=1)
    db.add(plan)
    db.flush()

    def add(member_id, ends_in):
        end = today + timedelta(days=ends_in)
        db.add(Membership(workspace_id=gym["ws"], member_id=member_id, plan_id=plan.id, start_date=end - timedelta(days=30),
                          end_date=end, status=MemberStatus.ACTIVE if ends_in >= 0 else MemberStatus.EXPIRED, price_paid=1000))
    for member_id, ends in ((ids[0], (-40, 60)), (ids[1], (-60, -30, 2)), (ids[2], (-400,)), (ids[3], (1,))):
        for e in ends:
            add(member_id, e)
    db.get(Member, ids[3]).status = MemberStatus.INACTIVE
    db.commit()
    db.close()
    res = client.get(f"{API}/memberships/renewal-reminders?days=7", headers=gym["h"])
    assert res.status_code == 200, res.text
    rows = res.json()
    assert [(r["member_id"], r["days_remaining"]) for r in rows] == [(ids[1], 2)]


def test_mobile_sign_up_needs_only_a_name():
    token = _otp_sign_in(unique_phone())["registration_token"]
    owner = client.post(f"{API}/auth/signup", json={
        "registration_token": token, "full_name": "Kavya S", "account_type": "gym_owner"})
    assert owner.status_code == 422  # owners give an email for receipts
    r = client.post(f"{API}/auth/signup", json={
        "registration_token": token, "full_name": "Kavya S", "account_type": "independent"})
    assert r.status_code == 201, r.text
    assert r.json()["user"]["email"] == "" and r.json()["user"]["phone_verified"] is True
    # Without a proven number, email and password are still required.
    assert client.post(f"{API}/auth/signup", json={"full_name": "No Proof"}).status_code == 422


def test_phone_only_account_takes_its_email_from_google(monkeypatch):
    from app.services import auth as auth_service

    token = _otp_sign_in(unique_phone())["registration_token"]
    session = client.post(f"{API}/auth/signup", json={"registration_token": token, "full_name": "Kavya S"}).json()
    db, email = TestingSessionLocal(), f"kavya_{uid()}@gmail.com"
    user = db.query(User).filter(User.id == session["user"]["id"]).one()
    monkeypatch.setattr(auth_service, "verify_google_access_token", lambda _t: auth_service.GoogleProfile(
        subject=uid(), email=email, email_verified=True, name="Kavya S"))
    auth_service.AuthService(db).link_google(user, "token")
    assert (user.email, user.email_verified) == (email, True)
    db.close()
