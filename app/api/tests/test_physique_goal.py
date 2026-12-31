"""The personal six-pack goal: verdicts, weekly plan, private photos."""
import io
from datetime import date, timedelta

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.models.personal import PersonalPhysiqueGoal, PersonalProgressPhoto
from app.services.physique import judge, suggest_week, week_warnings
from tests.conftest import TestingSessionLocal

client = TestClient(app)
V1 = "/api/v1/personal"
PNG = b"\x89PNG\r\n\x1a\n" + b"0" * 64
TODAY = date.today()


@pytest.fixture(autouse=True)
def files(tmp_path, monkeypatch):
    from app.core import storage
    monkeypatch.setattr(storage, "_storage", storage.LocalStorage(str(tmp_path)))
    return tmp_path


def _user(email, **profile):
    res = client.post("/api/v1/auth/register/member", json={
        "full_name": "Six Pack", "email": email, "password": "Password123!", "account_type": "independent"})
    assert res.status_code == 201, res.text
    h = {"Authorization": f"Bearer {res.json()['access_token']}"}
    if profile:
        body = {"age": 21, "gender": "male", "weight_kg": 72, "height_cm": 175, "daily_calorie_goal": 2200, **profile}
        assert client.put(f"{V1}/profile", headers=h, json=body).status_code == 200
    return h


def _start(h, **over):
    body = {"target_date": (TODAY + timedelta(days=365)).isoformat(), "runs_per_week": 4, "lifts_per_week": 4, **over}
    return client.put(f"{V1}/physique", headers=h, json=body)


def _weigh(h, days_ago, kg, metric="weight"):
    res = client.post(f"{V1}/measurements", headers=h, json={
        "measured_on": (TODAY - timedelta(days=days_ago)).isoformat(), "metric": metric, "value": kg, "unit": "cm" if metric == "waist" else "kg"})
    assert res.status_code == 201, res.text


def _judge(weekly_kg, **over):
    start = 75.0
    args = {"weights": [(TODAY - timedelta(days=d), start + weekly_kg * (28 - d) / 7) for d in (28, 21, 14, 7, 0)],
            "waists": [], "today": TODAY, "calorie_goal": 2200, "gender": "male", "bmi": 23.0, "target_weight": None,
            "days_logged": 7, "changed_on": None, **over}
    return judge(**args)


@pytest.mark.parametrize("weekly,status,kcal", [
    (-1.2, "too_fast", 2350), (-0.4, "on_track", None), (-0.1, "slow", None), (0.0, "stalled", 2050), (0.4, "gaining", 2050)])
def test_verdict_follows_the_trend(weekly, status, kcal):
    v = _judge(weekly)
    assert (v["status"], v["suggested_calories"]) == (status, kcal)


def test_verdict_guards():
    assert _judge(0, waists=[(TODAY - timedelta(days=28), 86), (TODAY, 84.5)])["status"] == "on_track"
    assert _judge(0, calorie_goal=1600)["suggested_calories"] is None  # never under 1500
    assert _judge(0, days_logged=2)["suggested_calories"] is None  # the log, not the plan, may be the problem
    assert _judge(0, changed_on=TODAY - timedelta(days=5))["suggested_calories"] is None
    light = _judge(-0.4, bmi=18.0)
    assert light["status"] == "too_light" and light["suggested_calories"] == 2350
    assert _judge(-0.4, target_weight=74.0)["status"] == "reached"
    two = [(TODAY - timedelta(days=3), 75.0), (TODAY, 74.0)]
    assert _judge(0, weights=two)["status"] == "not_enough"


@pytest.mark.parametrize("runs", range(8))
@pytest.mark.parametrize("lifts", range(7))
def test_every_suggested_week_adds_up(runs, lifts):
    week = suggest_week(runs, lifts)
    assert [d["weekday"] for d in week] == list(range(1, 8))
    assert sum(1 for d in week if d["run"]) == runs and sum(1 for d in week if d["lift"]) == lifts
    if runs <= 5 and lifts <= 5:
        assert not [w for w in week_warnings(week) if w.startswith("Leg work")]


def test_goal_flow_and_week():
    h = _user("sixpack@example.com", goal="general_fitness")
    assert client.get(f"{V1}/physique", headers=h).json()["goal"] is None
    for d, kg in ((27, 75), (20, 74.6), (12, 74.2), (5, 73.9), (0, 73.6)):
        _weigh(h, d, kg)
    body = _start(h)
    assert body.status_code == 200, body.text
    o = body.json()
    assert o["verdict"]["status"] == "on_track" and o["goal"]["start_weight_kg"] == 73.6
    assert o["goal"]["weeks_left"] == 53 and len(o["week_plan"]) == 7 and o["week_warnings"] == []
    assert client.get(f"{V1}/profile", headers=h).json()["goal"] == "fat_loss"
    client.post(f"{V1}/activities", headers=h, json={"activity_type": "running", "title": "Run", "duration_seconds": 1800, "distance_meters": 5000})
    o = client.get(f"{V1}/physique", headers=h).json()
    assert o["week"]["runs"] == 1 and o["today"]["run_done"] is True and o["today"]["lift_done"] is False

    week = [{"weekday": n, "run": "intervals" if n == 2 else None, "lift": "legs" if n == 1 else None, "core": False} for n in range(1, 8)]
    o = client.put(f"{V1}/physique/week", headers=h, json={"days": week}).json()
    assert o["week_warnings"] == ["Leg work on Monday can leave you heavy for Tuesday's intervals."]
    assert client.put(f"{V1}/physique/week", headers=h, json={"days": week[:6] + [week[0]]}).status_code == 422

    assert client.delete(f"{V1}/physique", headers=h).status_code == 200
    assert client.get(f"{V1}/physique", headers=h).json()["goal"] is None
    assert _start(h).status_code == 200
    with TestingSessionLocal() as db:
        assert db.query(PersonalPhysiqueGoal).filter(PersonalPhysiqueGoal.ended_at.isnot(None)).count() >= 1


def test_apply_uses_the_servers_number_once():
    h = _user("sixpack-apply@example.com", goal="fat_loss")
    for d in (27, 20, 12, 5, 0):
        _weigh(h, d, 74)
    for d in range(1, 8):
        client.post(f"{V1}/nutrition/food-logs", headers=h, json={
            "logged_on": (TODAY - timedelta(days=d)).isoformat(), "meal_slot": "lunch", "food_name": "Rice", "quantity": 1, "unit": "plate", "calories": 2100, "protein_g": 130})
    assert _start(h).json()["verdict"]["suggested_calories"] == 2050
    o = client.post(f"{V1}/physique/apply-calories", headers=h).json()
    assert o["calorie_goal"] == 2050 and o["verdict"]["suggested_calories"] is None
    assert client.post(f"{V1}/physique/apply-calories", headers=h).status_code == 409


def test_age_and_target_limits():
    no_age = _user("sixpack-noage@example.com")
    assert _start(no_age).status_code == 409
    minor = _user("sixpack-minor@example.com", age=16)
    assert client.get(f"{V1}/physique", headers=minor).json()["eligibility"] == "under_18"
    assert _start(minor).status_code == 403
    assert client.post(f"{V1}/physique/photos", headers=minor, files={"file": ("a.png", io.BytesIO(PNG), "image/png")}).status_code == 403
    adult = _user("sixpack-adult@example.com", age=21)
    assert _start(adult, target_weight_kg=50).status_code == 422
    assert _start(adult, target_date=TODAY.isoformat()).status_code == 422
    assert client.get(f"{V1}/physique").status_code in (401, 403)


def test_photos_are_private_and_really_deleted(files):
    a, b = _user("photo-a@example.com", age=21), _user("photo-b@example.com", age=30)

    def add(h, data=PNG, **form):
        return client.post(f"{V1}/physique/photos", headers=h, files={"file": ("me.png", io.BytesIO(data), "image/png")}, data=form)

    def stored():
        return [p for p in files.rglob("*") if p.is_file()]

    assert add(a, b"MZ not a photo").status_code == 415
    assert add(a, taken_on=(TODAY + timedelta(days=1)).isoformat()).status_code == 422
    first = add(a).json()["id"]
    second = add(a, taken_on=(TODAY - timedelta(days=30)).isoformat()).json()["id"]
    assert len(stored()) == 2
    res = client.get(f"{V1}/physique/photos/{first}/file", headers=a)
    assert res.content == PNG and res.headers["cache-control"] == "private, no-store"
    assert client.get(f"{V1}/physique/photos/{first}/file", headers=b).status_code == 404
    assert client.delete(f"{V1}/physique/photos/{first}", headers=b).status_code == 404
    assert client.delete(f"{V1}/physique/photos/{first}", headers=a).status_code == 200
    assert len(stored()) == 1
    _start(a)
    assert [p["id"] for p in client.get(f"{V1}/physique", headers=a).json()["photos"]] == [second]

    res = client.request("DELETE", "/api/v1/auth/me", headers=a, json={"password": "Password123!", "confirm": "DELETE"})
    assert res.status_code == 200, res.text
    assert stored() == []
    with TestingSessionLocal() as db:
        assert db.query(PersonalProgressPhoto).filter(PersonalProgressPhoto.id == second).count() == 0


def test_account_stays_if_photos_cannot_be_erased(monkeypatch):
    h = _user("photo-stuck@example.com", age=21)
    assert client.post(f"{V1}/physique/photos", headers=h, files={"file": ("me.png", io.BytesIO(PNG), "image/png")}).status_code == 201
    from app.core import storage

    def boom(self, key):
        raise OSError("disk")

    monkeypatch.setattr(storage.LocalStorage, "delete", boom)
    res = client.request("DELETE", "/api/v1/auth/me", headers=h, json={"password": "Password123!", "confirm": "DELETE"})
    assert res.status_code == 503
    assert client.get(f"{V1}/profile", headers=h).status_code == 200
