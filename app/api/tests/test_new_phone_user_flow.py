"""A brand-new phone user (no account type) chooses personal mode, onboards and opens Nutrition."""
from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app, raise_server_exceptions=True)


def test_new_phone_user_onboarding_then_nutrition():
    phone = "9629100001"
    r = client.post("/api/v1/auth/otp/request", json={"phone": phone, "country": "IN", "purpose": "auth"})
    assert r.status_code == 200, r.text
    r = client.post("/api/v1/auth/otp/verify", json={"phone": phone, "country": "IN", "code": "123456"})
    assert r.status_code == 200, r.text
    reg = r.json()["registration_token"]
    r = client.post("/api/v1/auth/signup", json={
        "registration_token": reg, "full_name": "Akila Test", "email": "akila.repro@example.com",
        "password": "Password123!",
    })
    assert r.status_code in (200, 201), r.text
    token = r.json()["access_token"]
    h = {"Authorization": f"Bearer {token}"}
    r = client.post("/api/v1/auth/switch-workspace", json={"workspace_id": None}, headers=h)
    assert r.status_code == 200, r.text
    h = {"Authorization": f"Bearer {r.json()['access_token']}"}
    r = client.put("/api/v1/personal/profile", headers=h, json={
        "display_name": "Akila", "gender": "female", "activity_level": "moderately_active",
        "goal": "general_fitness", "experience": "beginner", "preferred_activities": ["strength"],
        "available_equipment": ["bodyweight"], "preferred_days": [], "workout_days_per_week": 3,
        "workout_duration_minutes": 45, "daily_step_goal": 10000, "daily_water_goal_ml": 2500,
        "onboarding_completed": True, "measurements_private": True,
    })
    assert r.status_code == 200, r.text
    for path in ["/api/v1/personal/nutrition/day", "/api/v1/personal/nutrition/trends?days=14",
                 "/api/v1/personal/meals", "/api/v1/personal/home"]:
        r = client.get(path, headers=h)
        assert r.status_code == 200, f"{path}: {r.status_code} {r.text}"
