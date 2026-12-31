"""Watch workouts and history from other apps: nothing counted twice."""
from datetime import date, datetime, timedelta

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)
V1 = "/api/v1/personal"


def _independent(email: str) -> dict[str, str]:
    res = client.post("/api/v1/auth/register/member", json={
        "full_name": "Importer", "email": email, "password": "Password123!", "account_type": "independent"})
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def _session(start: datetime, minutes=30, kind="running", source="health", ref=None, **over):
    return {"activity_type": kind, "title": "Session", "started_at": start.isoformat() + "Z", "duration_seconds": minutes * 60,
            "distance_meters": 5000, "source": source, "client_ref": ref, **over}


def _sync(h, *sessions):
    res = client.post(f"{V1}/activities/sync", headers=h, json={"sessions": list(sessions)})
    assert res.status_code == 200, res.text
    return res.json()["synced_count"], res.json()["deduplicated_count"]


def test_watch_workouts_do_not_repeat_what_is_here():
    h = _independent("watch@example.com")
    at = datetime.combine(date.today() - timedelta(days=2), datetime.min.time()) + timedelta(hours=6)
    assert client.post(f"{V1}/activities", headers=h, json=_session(at, source="gps", ref="gps-1")).status_code == 201
    watch = _session(at + timedelta(minutes=1), 29, ref="health-1")
    assert _sync(h, watch) == (0, 1)
    assert _sync(h, _session(at + timedelta(hours=3), ref="health-2")) == (1, 0)  # another run that day
    assert _sync(h, _session(at, kind="cycling", ref="health-3")) == (1, 0)  # another sport
    assert _sync(h, _session(at + timedelta(hours=3), ref="health-2")) == (0, 1)
    assert _sync(h, _session(at + timedelta(hours=3), source="import", ref="strava-9")) == (0, 1)
    assert len(client.get(f"{V1}/activities", headers=h).json()) == 3
    # Someone else's run at the same moment has nothing to do with it.
    other = _independent("watch-other@example.com")
    assert _sync(other, _session(at, ref="health-1")) == (1, 0)


def test_typed_in_sessions_are_never_merged():
    h = _independent("manual-twice@example.com")
    at = datetime.combine(date.today() - timedelta(days=1), datetime.min.time())
    assert _sync(h, _session(at, source="manual", ref="a"), _session(at, source="manual", ref="b")) == (2, 0)


def test_imported_runs_count_in_pace_but_set_no_records():
    h = _independent("import-stats@example.com")
    at = datetime.combine(date.today(), datetime.min.time()) - timedelta(days=1)
    _sync(h, _session(at, source="import", ref="strava-1", best_efforts={"5k": 900}))
    stats = client.get(f"{V1}/activity-stats?period=year&sport=running", headers=h).json()
    assert stats["buckets"][-1]["avg_pace_sec_per_km"] == 360 or stats["buckets"][-2]["avg_pace_sec_per_km"] == 360
    assert stats["longest"]["distance_m"] == 5000
    running = client.get(f"{V1}/records", headers=h).json()["sports"].get("running") or {}
    assert "900" not in str(running)


def test_food_history_import():
    h, other = _independent("mfp@example.com"), _independent("mfp-other@example.com")
    d1, d2 = (date.today() - timedelta(days=n) for n in (40, 3))
    client.post(f"{V1}/nutrition/food-logs", headers=h, json={"logged_on": d2.isoformat(), "meal_slot": "lunch", "food_name": "Dosa", "calories": 300})
    entries = [{"logged_on": d1.isoformat(), "meal_slot": "breakfast", "calories": 420, "protein_g": 22},
               {"logged_on": d1.isoformat(), "meal_slot": "dinner", "calories": 700},
               {"logged_on": d2.isoformat(), "meal_slot": "dinner", "calories": 650},
               {"logged_on": (date.today() + timedelta(days=3)).isoformat(), "meal_slot": "dinner", "calories": 650}]
    url = f"{V1}/nutrition/food-logs/import"
    assert client.post(url, headers=h, json={"entries": entries}).json() == {"added": 2, "skipped": 2}
    assert client.post(url, headers=h, json={"entries": entries}).json() == {"added": 0, "skipped": 4}
    day = client.get(f"{V1}/nutrition/day?on={d1.isoformat()}", headers=h).json()
    assert day["calories_consumed"] == 1120
    assert client.get(f"{V1}/nutrition/day?on={d1.isoformat()}", headers=other).json()["calories_consumed"] == 0
    assert all(f["food_name"] != "From MyFitnessPal" for f in client.get(f"{V1}/nutrition/recent-foods", headers=h).json())
    assert client.post(url, headers=h, json={"entries": []}).status_code == 422
    assert client.post(url, json={"entries": entries}).status_code in (401, 403)
