"""Regression tests for independent-mode edge cases found in review."""
from fastapi.testclient import TestClient

from app.main import app
from tests.conftest import TestingSessionLocal

client = TestClient(app)


def _h(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _independent(email: str):
    res = client.post(
        "/api/v1/auth/register/member",
        json={"full_name": "Solo", "email": email, "password": "Password123!", "account_type": "independent"},
    )
    assert res.status_code == 201, res.text
    return res.json()


def _owner(email: str, gym: str):
    res = client.post(
        "/api/v1/auth/register",
        json={"full_name": "Owner", "email": email, "password": "Password123!", "gym_name": gym},
    )
    assert res.status_code == 201, res.text
    return res.json()


def _joined_solo(solo_email: str, owner_email: str, gym: str):
    owner = _owner(owner_email, gym)
    solo = _independent(solo_email)
    j = client.post(
        "/api/v1/invitations/join-by-code",
        headers=_h(solo["access_token"]),
        json={"code": owner["workspace_slug"]},
    )
    assert j.status_code == 200, j.text
    a = client.post(
        f"/api/v1/invitations/join-requests/{j.json()['request_id']}/approve",
        headers=_h(owner["access_token"]),
    )
    assert a.status_code == 200, a.text
    back = client.post(
        "/api/v1/auth/switch-workspace", headers=_h(solo["access_token"]), json={"workspace_id": None}
    )
    assert back.status_code == 200, back.text
    return back.json()


def test_session_refresh_and_me_keep_personal_mode_for_gym_member():
    personal = _joined_solo("reg-solo1@example.com", "reg-owner1@example.com", "Reg Gym One")
    assert personal["workspace_id"] is None
    h = _h(personal["access_token"])

    me = client.get("/api/v1/auth/me", headers=h)
    assert me.status_code == 200
    assert me.json()["workspace_id"] is None, "/auth/me leaked the gym workspace into personal mode"

    refreshed = client.get("/api/v1/auth/session", headers=h)
    assert refreshed.status_code == 200
    assert refreshed.json()["workspace_id"] is None, "/auth/session dropped personal mode"
    assert refreshed.json()["next_path"] == "/independent"


def test_unverified_signup_phone_does_not_capture_other_users_otp_login():
    # Attacker signs up by email only and types the victim's number (never verified).
    client.post("/api/v1/auth/email-otp/request", json={"email": "squat@example.com", "purpose": "auth"})
    res = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Squatter",
            "email": "squat@example.com",
            "password": "StrongPassword1!",
            "phone": "9876500444",
            "country": "IN",
            "email_code": "123456",
            "account_type": "independent",
        },
    )
    assert res.status_code == 201, res.text

    # The real owner of the number proves possession by OTP and must NOT land in that account.
    client.post("/api/v1/auth/otp/request", json={"phone": "+919876500444", "country": "IN", "purpose": "auth"})
    ver = client.post("/api/v1/auth/otp/verify", json={"phone": "+919876500444", "country": "IN", "code": "123456"})
    assert ver.status_code == 200, ver.text
    assert ver.json()["status"] == "registration_required"


def test_delete_account_erases_personal_fitness_data():
    from app.models.ai import AiAnswerReport
    from app.models.personal import (
        PersonalActivitySession,
        PersonalFitnessProfile,
        PersonalFoodLog,
        PersonalMeasurement,
        PersonalShoe,
        PersonalWaterLog,
    )

    tok = _independent("reg-del@example.com")
    h = _h(tok["access_token"])
    uid = tok["user"]["id"]
    assert client.put("/api/v1/personal/profile", headers=h, json={"weight_kg": 70, "age": 30}).status_code == 200
    assert client.post(
        "/api/v1/personal/measurements", headers=h, json={"metric": "weight", "value": 70, "unit": "kg"}
    ).status_code == 201
    assert client.post(
        "/api/v1/personal/activities",
        headers=h,
        json={"activity_type": "running", "title": "Run", "duration_seconds": 600, "client_ref": "d1"},
    ).status_code == 201
    assert client.post(
        "/api/v1/personal/nutrition/food-logs",
        headers=h,
        json={"meal_slot": "breakfast", "food_name": "Idli", "quantity": 1, "unit": "piece", "calories": 40},
    ).status_code == 201
    assert client.post("/api/v1/personal/nutrition/water", headers=h, json={"amount_ml": 250}).status_code == 201
    assert client.post("/api/v1/personal/shoes", headers=h, json={"name": "Trainers"}).status_code == 201
    assert client.post(
        "/api/v1/ai/answer-reports", headers=h, json={"feature": "coach", "reason": "wrong", "answer": "Run 40 km today."}
    ).status_code == 201

    res = client.request("DELETE", "/api/v1/auth/me", headers=h, json={"password": "Password123!", "confirm": "DELETE"})
    assert res.status_code == 200, res.text

    with TestingSessionLocal() as db:
        for model in (
            PersonalFitnessProfile,
            PersonalMeasurement,
            PersonalActivitySession,
            PersonalFoodLog,
            PersonalWaterLog,
            PersonalShoe,
            AiAnswerReport,
        ):
            assert db.query(model).filter(model.user_id == uid).count() == 0, model.__tablename__


def test_saving_one_profile_setting_keeps_the_others():
    """The step-goal and reminder screens send only part of the profile; the rest must survive."""
    solo = _independent("reg-partial@example.com")
    h = _h(solo["access_token"])
    full = {
        "goal": "muscle_gain",
        "experience": "intermediate",
        "activity_level": "very_active",
        "weight_kg": 72.5,
        "height_cm": 178,
        "daily_water_goal_ml": 3200,
        "daily_step_goal": 8000,
        "measurements_private": False,
    }
    assert client.put("/api/v1/personal/profile", headers=h, json=full).status_code == 200

    res = client.put("/api/v1/personal/profile", headers=h, json={"daily_step_goal": 12000})
    assert res.status_code == 200, res.text
    profile = res.json()
    assert profile["daily_step_goal"] == 12000
    for key in ("goal", "experience", "activity_level", "weight_kg", "height_cm", "daily_water_goal_ml", "measurements_private"):
        assert profile[key] == full[key], f"{key} was reset by a partial save"

    cleared = client.put("/api/v1/personal/profile", headers=h, json={"weight_kg": None}).json()
    assert cleared["weight_kg"] is None, "sending null explicitly should still clear a value"
    assert cleared["height_cm"] == 178


def test_goal_prompt_is_remembered_on_the_account():
    """Skipping the goal setup sticks across devices: the flag lives on the user, not the phone."""
    solo = _independent("goal-prompt@example.com")
    h = _h(solo["access_token"])
    assert client.get("/api/v1/auth/me", headers=h).json()["goal_prompted"] is False
    first = client.post("/api/v1/auth/me/goal-prompted", headers=h)
    assert first.status_code == 200 and first.json() == {"goal_prompted": True}
    # Idempotent, and a fresh sign-in (another device) sees it.
    assert client.post("/api/v1/auth/me/goal-prompted", headers=h).status_code == 200
    login = client.post("/api/v1/auth/login", json={"email": "goal-prompt@example.com", "password": "Password123!"})
    assert login.status_code == 200, login.text
    assert login.json()["user"]["goal_prompted"] is True
