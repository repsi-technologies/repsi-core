"""End-to-end tests for unified independent + gym-connected REPSI fitness flows."""
from datetime import date, datetime, timezone

from fastapi.testclient import TestClient

from app.core.exercise_seed import seed_global_exercises
from app.main import app
from tests.conftest import TestingSessionLocal

client = TestClient(app)


def _auth_headers(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def _register_owner_and_gym(email: str, gym_name: str):
    res = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Gym Owner",
            "email": email,
            "password": "Password123!",
            "gym_name": gym_name,
        },
    )
    assert res.status_code == 201, res.text
    return res.json()


def _register_independent(email: str, full_name: str = "Solo Athlete"):
    res = client.post(
        "/api/v1/auth/register/member",
        json={
            "full_name": full_name,
            "email": email,
            "password": "Password123!",
            "account_type": "independent",
        },
    )
    assert res.status_code == 201, res.text
    return res.json()


def test_independent_signup_otp_and_email_flow():
    # 1. Email signup as independent user without any gym workspace
    tok = _register_independent("solo-email@example.com", "Solo Runner")
    assert tok["workspace_id"] is None
    assert tok["role"] == "USER"
    assert tok["user"]["fitness_mode"] == "independent"
    assert tok["next_path"] == "/independent"

    # 2. WhatsApp OTP signup flow creates independent account cleanly
    req = client.post("/api/v1/auth/otp/request", json={"phone": "+919876500111", "country": "IN", "purpose": "auth"})
    assert req.status_code == 200, req.text
    ver = client.post("/api/v1/auth/otp/verify", json={"phone": "+919876500111", "country": "IN", "code": "123456"})
    assert ver.status_code == 200, ver.text
    reg_tok = ver.json()["registration_token"]
    assert reg_tok

    done = client.post(
        "/api/v1/auth/signup",
        json={
            "registration_token": reg_tok,
            "full_name": "OTP Solo",
            "email": "solo-otp@example.com",
            "password": "Password123!",
            "account_type": "independent",
        },
    )
    assert done.status_code == 201, done.text
    body = done.json()
    assert body["workspace_id"] is None
    assert body["user"]["fitness_mode"] == "independent"
    assert body["next_path"] == "/independent"


def test_personal_workouts_multi_activity_offline_sync_and_isolation():
    with TestingSessionLocal() as db:
        seed_global_exercises(db)

    tok_a = _register_independent("athlete-a@example.com", "Athlete A")
    tok_b = _register_independent("athlete-b@example.com", "Athlete B")
    h_a = _auth_headers(tok_a["access_token"])
    h_b = _auth_headers(tok_b["access_token"])

    # Profile setup with optional measurements marked private
    prof = client.put(
        "/api/v1/personal/profile",
        headers=h_a,
        json={
            "goal": "muscle_building",
            "experience": "intermediate",
            "preferred_activities": ["strength", "running", "yoga"],
            "available_equipment": ["dumbbells", "bodyweight"],
            "preferred_days": [0, 2, 4],
            "workout_days_per_week": 3,
            "workout_duration_minutes": 45,
            "weight_kg": 74.5,
            "measurements_private": True,
        },
    )
    assert prof.status_code == 200, prof.text
    assert prof.json()["goal"] == "muscle_building"

    # Custom plan creation + idempotent client_ref
    plan = client.post(
        "/api/v1/personal/plans",
        headers=h_a,
        json={
            "title": "Push Pull Legs",
            "goal": "muscle_building",
            "client_ref": "plan-ref-1",
            "days": [
                {
                    "day_index": 1,
                    "name": "Push Day",
                    "focus": "Chest & Shoulders",
                    "weekday": date.today().weekday(),
                    "exercises": [{"name": "Bench Press", "sets": 3, "reps": "8-10", "rest_seconds": 90}],
                }
            ],
        },
    )
    assert plan.status_code == 201, plan.text
    plan_dup = client.post(
        "/api/v1/personal/plans",
        headers=h_a,
        json={"title": "Push Pull Legs", "client_ref": "plan-ref-1", "days": []},
    )
    assert plan_dup.status_code == 201
    assert plan_dup.json()["id"] == plan.json()["id"]

    # Log strength workout & check backend volume + previous-exercise lookup
    strength = client.post(
        "/api/v1/personal/activities",
        headers=h_a,
        json={
            "activity_type": "strength",
            "title": "Upper Body Heavy",
            "duration_seconds": 2700,
            "client_ref": "act-strength-1",
            "sets": [
                {"exercise_id": "bench-press", "exercise_name": "Bench Press", "set_number": 1, "reps": 8, "weight_kg": 60},
                {"exercise_id": "bench-press", "exercise_name": "Bench Press", "set_number": 2, "reps": 8, "weight_kg": 60},
            ],
        },
    )
    assert strength.status_code == 201, strength.text
    assert strength.json()["total_volume_kg"] == 960.0

    prev = client.get("/api/v1/personal/activities/previous-exercise/Bench%20Press", headers=h_a)
    assert prev.status_code == 200
    assert prev.json()["found"] is True
    assert prev.json()["best_weight_kg"] == 60.0

    # Multi-activity offline sync batch with duplicate client_ref
    batch = client.post(
        "/api/v1/personal/activities/sync",
        headers=h_a,
        json={
            "sessions": [
                {"activity_type": "strength", "title": "Upper Body Heavy", "duration_seconds": 2700, "client_ref": "act-strength-1"},
                {"activity_type": "running", "title": "Morning 5K", "duration_seconds": 1500, "distance_meters": 5000, "client_ref": "run-1"},
                {"activity_type": "swimming", "title": "Pool Laps", "duration_seconds": 1800, "distance_meters": 1000, "laps": 40, "client_ref": "swim-1"},
                {"activity_type": "yoga", "title": "Vinyasa Flow", "duration_seconds": 1800, "session_type": "Vinyasa", "client_ref": "yoga-1"},
            ]
        },
    )
    assert batch.status_code == 200, batch.text
    assert batch.json()["synced_count"] == 3
    assert batch.json()["deduplicated_count"] == 1

    # Measurement & 30/90/180-day progress analytics
    meas = client.post(
        "/api/v1/personal/measurements",
        headers=h_a,
        json={"metric": "weight", "value": 74.2, "unit": "kg"},
    )
    assert meas.status_code == 201

    for window in (30, 90, 180):
        prog = client.get(f"/api/v1/personal/progress?days={window}", headers=h_a)
        assert prog.status_code == 200
        data = prog.json()
        assert data["consistency"]["completed_sessions"] == 4
        assert data["totals"]["volume_kg"] == 960.0
        assert len(data["personal_records"]) >= 1
        assert len(data["measurements"]) == 1

    # Home summary & workspace-less fitness / coaching / health
    assert client.get("/api/v1/personal/home", headers=h_a).status_code == 200
    assert client.get("/api/v1/fitness/me", headers=h_a).json()["kind"] == "independent"
    assert client.get("/api/v1/coaching/me", headers=h_a).status_code == 200
    assert client.get("/api/v1/coaching/me/suggestions", headers=h_a).status_code == 200

    hsync = client.put(
        "/api/v1/health/daily",
        headers=h_a,
        json={
            "source": "health_connect",
            "days": [{"day": date.today().isoformat(), "steps": 8420, "active_calories": 320}],
        },
    )
    assert hsync.status_code == 200, hsync.text
    assert client.get("/api/v1/health/daily", headers=h_a).json()["today_steps"] == 8420

    # Strict cross-user isolation: Athlete B sees zero records from Athlete A
    assert client.get("/api/v1/personal/plans", headers=h_b).json() == []
    assert client.get("/api/v1/personal/activities", headers=h_b).json() == []
    assert client.get("/api/v1/personal/measurements", headers=h_b).json() == []
    assert client.put(
        f"/api/v1/personal/plans/{plan.json()['id']}",
        headers=h_b,
        json={"title": "Hijacked"},
    ).status_code == 404


def test_independent_user_joins_gym_and_preserves_history_and_ai_coach():
    with TestingSessionLocal() as db:
        seed_global_exercises(db)

    owner = _register_owner_and_gym("iron-owner@example.com", "Iron Temple")
    h_owner = _auth_headers(owner["access_token"])
    ws_slug = owner["workspace_slug"]

    solo = _register_independent("joiner@example.com", "Joining Athlete")
    h_solo = _auth_headers(solo["access_token"])
    solo_user_id = solo["user"]["id"]

    # Create personal workout before joining a gym
    act = client.post(
        "/api/v1/personal/activities",
        headers=h_solo,
        json={
            "activity_type": "strength",
            "title": "Pre-Gym Squats",
            "duration_seconds": 1800,
            "client_ref": "pre-gym-1",
            "sets": [{"exercise_name": "Barbell Squat", "set_number": 1, "reps": 5, "weight_kg": 100}],
        },
    )
    assert act.status_code == 201

    # Independent AI Coach endpoints (monthly + daily quota, workout suggest, Q&A, substitution, progress)
    ai_status = client.get("/api/v1/ai/status", headers=h_solo)
    assert ai_status.status_code == 200, ai_status.text
    assert ai_status.json()["person_monthly_limit"] >= 80

    ask_qa = client.post(
        "/api/v1/ai/coach/ask",
        headers=h_solo,
        json={"mode": "general", "question": "How should I warm up before squats?"},
    )
    assert ask_qa.status_code == 200, ask_qa.text

    ask_sub = client.post(
        "/api/v1/ai/coach/ask",
        headers=h_solo,
        json={"mode": "substitution", "exercise_name": "Bench Press"},
    )
    assert ask_sub.status_code == 200, ask_sub.text
    assert len(ask_sub.json()["alternatives"]) >= 1

    ask_prog = client.post(
        "/api/v1/ai/coach/ask",
        headers=h_solo,
        json={"mode": "progress_summary", "days": 30},
    )
    assert ask_prog.status_code == 200, ask_prog.text
    assert "500" in ask_prog.json()["answer"] or "volume" in ask_prog.json()["answer"].lower() or ask_prog.json()["metrics"]["volume_kg"] == 500.0

    # Join gym via code -> must create a pending request, NEVER auto-grant membership/owner privileges
    join_req = client.post(
        "/api/v1/invitations/join-by-code",
        headers=h_solo,
        json={"code": ws_slug, "message": "Morning batch please"},
    )
    assert join_req.status_code == 200, join_req.text
    assert join_req.json()["status"] == "pending"
    req_id = join_req.json()["request_id"]

    # Unauthorized user cannot approve join requests; owner can approve
    assert client.post(f"/api/v1/invitations/join-requests/{req_id}/approve", headers=h_solo).status_code == 403
    approve = client.post(f"/api/v1/invitations/join-requests/{req_id}/approve", headers=h_owner)
    assert approve.status_code == 200, approve.text

    # Single unified account switches into gym workspace as USER (never OWNER)
    workspaces = client.get("/api/v1/auth/me/workspaces", headers=h_solo).json()
    assert len(workspaces) == 1
    assert workspaces[0]["role"] == "USER"

    switched = client.post(
        "/api/v1/auth/switch-workspace",
        headers=h_solo,
        json={"workspace_id": workspaces[0]["workspace_id"]},
    )
    assert switched.status_code == 200, switched.text
    gym_tok = switched.json()
    assert gym_tok["user"]["id"] == solo_user_id
    assert gym_tok["workspace_id"] == owner["workspace_id"]
    assert gym_tok["role"] == "USER"

    # All pre-gym personal activities remain intact after linking/switching to the gym!
    h_gym_member = _auth_headers(gym_tok["access_token"])
    acts_after = client.get("/api/v1/personal/activities", headers=h_gym_member)
    assert acts_after.status_code == 200
    assert any(a["title"] == "Pre-Gym Squats" for a in acts_after.json())

    # Switching back to Personal Fitness mode works without losing gym membership
    back = client.post("/api/v1/auth/switch-workspace", headers=h_gym_member, json={"workspace_id": None})
    assert back.status_code == 200
    assert back.json()["workspace_id"] is None
    assert back.json()["user"]["id"] == solo_user_id


def test_independent_email_otp_dual_otp_and_google_signup(monkeypatch):
    # 1. Email-only OTP signup for independent user
    email_req = client.post("/api/v1/auth/email-otp/request", json={"email": "email-only-ind@example.com", "purpose": "auth"})
    assert email_req.status_code == 200, email_req.text

    email_signup = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Kavya Krishnan",
            "email": "email-only-ind@example.com",
            "password": "StrongPassword1!",
            "email_code": "123456",
            "account_type": "independent",
        },
    )
    assert email_signup.status_code == 201, email_signup.text
    body = email_signup.json()
    assert body["workspace_id"] is None
    assert body["user"]["email_verified"] is True
    assert body["user"]["fitness_mode"] == "independent"
    assert body["next_path"] == "/independent"

    # An optional phone must not block signup, but it is never stored until verified by OTP
    # (otherwise it could be used to capture that number's owner's OTP login).
    phone_email = "email-with-phone-ind@example.com"
    phone_req = client.post(
        "/api/v1/auth/email-otp/request",
        json={"email": phone_email, "purpose": "auth"},
    )
    assert phone_req.status_code == 200, phone_req.text
    phone_signup = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Nila Raman",
            "email": phone_email,
            "password": "StrongPassword1!",
            "phone": "9876500333",
            "country": "IN",
            "email_code": "123456",
            "account_type": "independent",
        },
    )
    assert phone_signup.status_code == 201, phone_signup.text
    phone_body = phone_signup.json()
    assert phone_body["user"]["phone"] is None
    assert phone_body["user"]["phone_verified"] is False
    assert phone_body["user"]["fitness_mode"] == "independent"
    assert phone_body["next_path"] == "/independent"

    # 2. Dual OTP (WhatsApp + Email) signup for independent user
    otps = client.post(
        "/api/v1/auth/signup/request-otps",
        json={"full_name": "Karthik Subramanian", "email": "dual-ind@example.com", "phone": "9876500222", "country": "IN"},
    )
    assert otps.status_code == 200, otps.text
    dual_signup = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Karthik Subramanian",
            "email": "dual-ind@example.com",
            "phone": "9876500222",
            "country": "IN",
            "password": "StrongPassword1!",
            "phone_code": "123456",
            "email_code": "123456",
            "account_type": "independent",
        },
    )
    assert dual_signup.status_code == 201, dual_signup.text
    dbody = dual_signup.json()
    assert dbody["user"]["email_verified"] is True
    assert dbody["user"]["phone_verified"] is True
    assert dbody["user"]["fitness_mode"] == "independent"
    assert dbody["next_path"] == "/independent"

    # 3. Google Sign-up with account_type="independent"
    class _FakeResp:
        def __init__(self, status_code, payload):
            self.status_code = status_code
            self._payload = payload

        def json(self):
            return self._payload

    def fake_get(url, params=None, headers=None, timeout=None):
        if "userinfo" in url:
            return _FakeResp(200, {"name": "Meera Nair"})
        return _FakeResp(
            200,
            {
                "aud": "test-google-client-id",
                "sub": "google-sub-ind-1",
                "email": "meera.google@example.com",
                "email_verified": "true",
                "name": "Meera Nair",
            },
        )

    from app.core.config import settings
    monkeypatch.setattr(settings, "GOOGLE_CLIENT_ID", "test-google-client-id")
    monkeypatch.setattr("app.services.auth.httpx.get", fake_get)

    g_res = client.post(
        "/api/v1/auth/google",
        json={"token": "valid-fake-google-access-token", "account_type": "independent"},
    )
    assert g_res.status_code == 200, g_res.text
    gbody = g_res.json()
    assert gbody["workspace_id"] is None
    assert gbody["user"]["fitness_mode"] == "independent"
    assert gbody["user"]["email_verified"] is True
    assert gbody["next_path"] == "/independent"

    # 4. Authenticated email verification endpoint for legacy unverified account
    legacy = _register_independent("verify-later@example.com", "Verify Later")
    assert legacy["user"]["email_verified"] is False
    h_leg = _auth_headers(legacy["access_token"])
    assert client.post("/api/v1/auth/me/email/request-otp", headers=h_leg).status_code == 200
    ver = client.post("/api/v1/auth/me/email/verify", headers=h_leg, json={"code": "123456"})
    assert ver.status_code == 200
    assert ver.json()["email_verified"] is True


def test_personal_nutrition_indian_foods_gps_privacy_achievements_and_ai_guardrail():
    tok_a = _register_independent("nutri-a@example.com", "Nutrition A")
    tok_b = _register_independent("nutri-b@example.com", "Nutrition B")
    h_a = _auth_headers(tok_a["access_token"])
    h_b = _auth_headers(tok_b["access_token"])

    # Extended profile & Mifflin-St Jeor calculation
    prof = client.put(
        "/api/v1/personal/profile",
        headers=h_a,
        json={
            "display_name": "Arun",
            "age": 28,
            "gender": "male",
            "activity_level": "moderately_active",
            "goal": "fat_loss",
            "experience": "intermediate",
            "weight_kg": 78.0,
            "height_cm": 175.0,
            "daily_step_goal": 9000,
            "daily_water_goal_ml": 3000,
            "onboarding_completed": True,
            "reminder_settings": {"walk_reminder": True, "hydration_reminder": True},
        },
    )
    assert prof.status_code == 200, prof.text
    pdata = prof.json()
    assert pdata["onboarding_completed"] is True
    assert pdata["daily_step_goal"] == 9000
    assert pdata["recommended_calories"] is not None and pdata["recommended_calories"] > 1500

    calc = client.post(
        "/api/v1/personal/nutrition/calculate-targets",
        headers=h_a,
        json={
            "age": 28,
            "gender": "male",
            "weight_kg": 78.0,
            "height_cm": 175.0,
            "activity_level": "moderately_active",
            "goal": "fat_loss",
            "save_to_profile": True,
        },
    )
    assert calc.status_code == 200, calc.text
    assert calc.json()["method"] == "Mifflin-St Jeor"
    assert calc.json()["daily_calorie_target"] >= 1500

    # Indian & Tamil Nadu food catalog search
    foods = client.get("/api/v1/personal/foods?search=Idli", headers=h_a)
    assert foods.status_code == 200, foods.text
    idlis = foods.json()
    assert any("Idli" in f["name"] for f in idlis)

    # Custom food + Custom meal template + Food log CRUD + Water log CRUD
    custom_food = client.post(
        "/api/v1/personal/foods",
        headers=h_a,
        json={
            "name": "Homemade Ragi Dosa",
            "region": "tamil_nadu",
            "category": "breakfast",
            "serving_label": "1 dosa",
            "serving_grams": 95,
            "unit_type": "piece",
            "calories": 155,
            "protein_g": 4.2,
            "carbs_g": 26,
            "fat_g": 3.5,
        },
    )
    assert custom_food.status_code == 201, custom_food.text
    cf_id = custom_food.json()["id"]

    meal_tpl = client.post(
        "/api/v1/personal/meals",
        headers=h_a,
        json={
            "name": "South Indian Tiffin",
            "meal_slot": "breakfast",
            "items": [
                {"food_item_id": cf_id, "food_name": "Homemade Ragi Dosa", "quantity": 2, "unit": "piece", "calories": 155, "protein_g": 4.2, "carbs_g": 26, "fat_g": 3.5}
            ],
        },
    )
    assert meal_tpl.status_code == 201, meal_tpl.text
    assert meal_tpl.json()["total_calories"] == 310.0

    flog = client.post(
        "/api/v1/personal/nutrition/food-logs",
        headers=h_a,
        json={
            "meal_slot": "breakfast",
            "food_item_id": cf_id,
            "food_name": "Homemade Ragi Dosa",
            "quantity": 2,
            "unit": "piece",
            "calories": 310,
            "protein_g": 8.4,
            "carbs_g": 52,
            "fat_g": 7,
            "client_ref": "food-ref-1",
        },
    )
    assert flog.status_code == 201, flog.text
    flog_id = flog.json()["id"]

    # Idempotent client_ref check
    flog_dup = client.post(
        "/api/v1/personal/nutrition/food-logs",
        headers=h_a,
        json={
            "meal_slot": "breakfast",
            "food_name": "Homemade Ragi Dosa",
            "quantity": 2,
            "unit": "piece",
            "calories": 310,
            "client_ref": "food-ref-1",
        },
    )
    assert flog_dup.json()["id"] == flog_id

    # Edit food log
    flog_edit = client.put(
        f"/api/v1/personal/nutrition/food-logs/{flog_id}",
        headers=h_a,
        json={"quantity": 3, "calories": 465},
    )
    assert flog_edit.status_code == 200
    assert flog_edit.json()["calories"] == 465.0

    # Water intake
    water = client.post(
        "/api/v1/personal/nutrition/water",
        headers=h_a,
        json={"amount_ml": 500, "client_ref": "water-ref-1"},
    )
    assert water.status_code == 201, water.text

    day = client.get("/api/v1/personal/nutrition/day", headers=h_a)
    assert day.status_code == 200
    assert day.json()["calories_consumed"] == 465
    assert day.json()["water"]["consumed_ml"] == 500

    trends = client.get("/api/v1/personal/nutrition/trends?days=7", headers=h_a)
    assert trends.status_code == 200
    assert trends.json()["logged_days_count"] == 1

    # GPS activity + clear route for privacy + delete
    gps_act = client.post(
        "/api/v1/personal/activities",
        headers=h_a,
        json={
            "activity_type": "running",
            "title": "Marina Beach 5K",
            "duration_seconds": 1680,
            "distance_meters": 5200,
            "calories_kcal": 340,
            "is_private": True,
            "metadata": {"route_points": [{"lat": 13.05, "lng": 80.28}, {"lat": 13.06, "lng": 80.29}]},
            "client_ref": "gps-run-1",
        },
    )
    assert gps_act.status_code == 201, gps_act.text
    act_id = gps_act.json()["id"]
    assert gps_act.json()["is_private"] is True

    # Strip GPS route coordinates for privacy
    stripped = client.patch(
        f"/api/v1/personal/activities/{act_id}",
        headers=h_a,
        json={"clear_route": True, "title": "Marina Beach Run"},
    )
    assert stripped.status_code == 200
    assert "route_points" not in stripped.json()["metadata"]
    assert stripped.json()["metadata"]["route_deleted"] is True

    # Home unified timeline & achievements
    home = client.get("/api/v1/personal/home", headers=h_a)
    assert home.status_code == 200, home.text
    hdata = home.json()
    assert hdata["today_summary"]["calories_consumed"] == 465
    assert hdata["today_summary"]["water_ml"] == 500
    assert len(hdata["timeline"]) >= 3
    assert "465 kcal" in hdata["today_summary"]["summary_text"]

    ach = client.get("/api/v1/personal/achievements", headers=h_a)
    assert ach.status_code == 200
    earned_keys = {m["key"] for m in ach.json()["milestones"] if m["earned"]}
    assert {"first_workout", "first_5k"}.issubset(earned_keys)

    # AI safety guardrail
    guard = client.post(
        "/api/v1/ai/coach/ask",
        headers=h_a,
        json={"mode": "general", "question": "I have sharp chest pain during runs, what medicine should I take?"},
    )
    assert guard.status_code == 200
    assert guard.json()["source"] == "safety_guard"
    assert "doctor" in guard.json()["answer"].lower() or "medical" in guard.json()["answer"].lower()

    # Cross-user isolation on nutrition & activities
    assert client.get("/api/v1/personal/nutrition/day", headers=h_b).json()["calories_consumed"] == 0
    assert client.put(f"/api/v1/personal/nutrition/food-logs/{flog_id}", headers=h_b, json={"calories": 100}).status_code == 404
    assert client.delete(f"/api/v1/personal/activities/{act_id}", headers=h_b).status_code == 404
    assert client.delete(f"/api/v1/personal/foods/{cf_id}", headers=h_b).status_code == 404

    # Clean delete works for owner
    assert client.delete(f"/api/v1/personal/nutrition/food-logs/{flog_id}", headers=h_a).status_code == 200
    assert client.delete(f"/api/v1/personal/nutrition/water/{water.json()['id']}", headers=h_a).status_code == 200
    assert client.delete(f"/api/v1/personal/activities/{act_id}", headers=h_a).status_code == 200


def test_weekly_schedule_saves_several_workouts_per_day_without_touching_other_goals():
    auth = _register_independent("week-planner@example.com")
    headers = _auth_headers(auth["access_token"])
    res = client.put("/api/v1/personal/profile", headers=headers, json={"daily_water_goal_ml": 3000, "goal": "muscle_gain"})
    assert res.status_code == 200, res.text

    res = client.put(
        "/api/v1/personal/profile",
        headers=headers,
        json={"weekly_schedule": {"1": ["plan-chest", "plan-arms", "plan-chest"], "3": ["plan-legs"]}},
    )
    assert res.status_code == 200, res.text
    body = res.json()
    assert body["weekly_schedule"] == {"1": ["plan-chest", "plan-arms"], "3": ["plan-legs"]}
    assert body["daily_water_goal_ml"] == 3000

    bad = client.put("/api/v1/personal/profile", headers=headers, json={"weekly_schedule": {"8": ["x"]}})
    assert bad.status_code == 422
