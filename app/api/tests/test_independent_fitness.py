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
