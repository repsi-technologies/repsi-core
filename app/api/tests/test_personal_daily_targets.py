"""Quick add calories, protein-first ideas and training-day calorie targets (personal mode)."""
from datetime import date, timedelta

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)
V1 = "/api/v1/personal"


def _independent(email: str) -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register/member",
        json={"full_name": "Runner", "email": email, "password": "Password123!", "account_type": "independent"},
    )
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def _profile(h, **extra):
    body = {"age": 21, "gender": "male", "weight_kg": 70, "height_cm": 175, "goal": "fat_loss",
            "activity_level": "moderately_active", "daily_calorie_goal": 2200, **extra}
    res = client.put(f"{V1}/profile", json=body, headers=h)
    assert res.status_code == 200, res.text
    return res.json()


def _run(h, day: date, kcal: float | None = 400, kind="running", minutes=40):
    body = {"activity_type": kind, "title": "Session", "performed_on": day.isoformat(),
            "started_at": f"{day.isoformat()}T06:00:00Z", "duration_seconds": minutes * 60}
    if kcal is not None:
        body["calories_kcal"] = kcal
    res = client.post(f"{V1}/activities", json=body, headers=h)
    assert res.status_code == 201, res.text


def _day(h, **params):
    res = client.get(f"{V1}/nutrition/day", params=params, headers=h)
    assert res.status_code == 200, res.text
    return res.json()


def test_quick_add_counts_but_is_not_offered_again():
    h = _independent("quick-add@example.com")
    _profile(h)
    res = client.post(f"{V1}/nutrition/food-logs", headers=h, json={
        "food_name": "Quick add", "unit": "quick add", "quantity": 1, "calories": 450, "protein_g": 20, "meal_slot": "lunch",
    })
    assert res.status_code == 201, res.text
    client.post(f"{V1}/nutrition/food-logs", headers=h, json={"food_name": "Idli", "calories": 60, "meal_slot": "lunch"})
    day = _day(h)
    assert day["calories_consumed"] == 510
    assert day["macros"]["protein_g"] == 20
    recent = client.get(f"{V1}/nutrition/recent-foods", headers=h).json()
    assert [r["food_name"] for r in recent] == ["Idli"]


def test_training_day_target_is_off_by_default():
    h = _independent("target-off@example.com")
    assert client.get(f"{V1}/profile", headers=h).json()["training_day_targets"] is False
    _profile(h)
    today = date.today()
    for back in range(0, 28, 3):
        _run(h, today - timedelta(days=back), 600)
    day = _day(h)
    assert day["calorie_goal"] == day["base_calorie_goal"] == 2200
    assert day["training_adjustment"] == 0


def test_training_day_target_moves_food_to_hard_days():
    h = _independent("target-on@example.com")
    assert _profile(h, training_day_targets=True)["training_day_targets"] is True
    today = date.today()
    # 600 kcal every second day before today: the plain goal already holds about 300 a day.
    for back in range(1, 29, 2):
        _run(h, today - timedelta(days=back), 600)
    rest = _day(h)
    assert rest["day_type"] == "rest" and rest["training_adjustment"] == -250  # never cut by more than 250
    assert rest["calorie_goal"] == 1950
    _run(h, today, 700)
    hard = _day(h)
    assert hard["day_type"] == "training" and 350 <= hard["training_adjustment"] <= 450
    assert hard["calorie_goal"] == 2200 + hard["training_adjustment"]
    assert hard["calories_remaining"] == hard["calorie_goal"]
    # Another setting saved on its own keeps the switch on.
    client.put(f"{V1}/profile", json={"daily_step_goal": 9000}, headers=h)
    assert client.get(f"{V1}/profile", headers=h).json()["training_day_targets"] is True


def test_training_day_target_needs_history_and_respects_the_floor():
    h = _independent("target-floor@example.com")
    _profile(h, training_day_targets=True, daily_calorie_goal=1550)
    today = date.today()
    _run(h, today, 800)
    assert _day(h)["training_adjustment"] == 0  # one session says nothing about the usual week
    h2 = _independent("target-floor2@example.com")
    _profile(h2, training_day_targets=True, daily_calorie_goal=1550)
    for back in range(1, 29, 2):
        _run(h2, today - timedelta(days=back), 600)
    assert _day(h2)["calorie_goal"] == 1500


def test_sessions_without_calories_are_estimated():
    h = _independent("target-met@example.com")
    _profile(h, training_day_targets=True)
    today = date.today()
    for back in range(1, 29, 3):
        _run(h, today - timedelta(days=back), None, "strength", 60)
    _run(h, today, None, "strength", 60)
    assert _day(h)["day_type"] == "training"


def test_protein_ideas_prefer_what_the_user_eats():
    h = _independent("protein-ideas@example.com")
    _profile(h)
    day = _day(h)
    assert day["macros"]["protein_target_g"] == 126
    assert len(day["protein_ideas"]) >= 2  # sensible defaults before there is any history
    client.post(f"{V1}/nutrition/food-logs", headers=h, json={
        "food_name": "Soya chunks curry", "unit": "bowl", "calories": 200, "protein_g": 26, "carbs_g": 12, "fat_g": 5, "meal_slot": "lunch"})
    client.post(f"{V1}/nutrition/food-logs", headers=h, json={
        "food_name": "White rice", "unit": "bowl", "calories": 260, "protein_g": 5, "meal_slot": "lunch"})
    day = _day(h)
    first = day["protein_ideas"][0]
    assert first["name"] == "Soya chunks curry" and first["protein_g"] == 26 and first["amount"] == "1 bowl"
    assert all("rice" not in i["name"].lower() for i in day["protein_ideas"])
    client.post(f"{V1}/nutrition/food-logs", headers=h, json={"food_name": "Shake", "calories": 500, "protein_g": 110, "meal_slot": "snacks"})
    assert _day(h)["protein_ideas"] == []  # target reached


def test_protein_ideas_never_show_someone_elses_food():
    a, b = _independent("ideas-a@example.com"), _independent("ideas-b@example.com")
    _profile(a), _profile(b)
    client.post(f"{V1}/nutrition/food-logs", headers=a, json={
        "food_name": "Secret stew", "unit": "bowl", "calories": 200, "protein_g": 30, "meal_slot": "lunch"})
    assert all(i["name"] != "Secret stew" for i in _day(b)["protein_ideas"])


def test_previous_exercise_skips_sets_that_were_never_done():
    h = _independent("prev-sets@example.com")
    today = date.today()

    def workout(day, sets):
        res = client.post(f"{V1}/activities", headers=h, json={
            "activity_type": "strength", "title": "Push", "performed_on": day.isoformat(),
            "started_at": f"{day.isoformat()}T10:00:00Z", "duration_seconds": 3000, "sets": sets})
        assert res.status_code == 201, res.text

    done = {"exercise_name": "Bench Press", "reps": 8, "weight_kg": 60, "completed": True}
    workout(today - timedelta(days=3), [done, {**done, "set_number": 2, "reps": 6, "weight_kg": 65}])
    workout(today - timedelta(days=1), [{**done, "weight_kg": 200, "completed": False}])
    prev = client.get(f"{V1}/activities/previous-exercise/bench press", headers=h).json()
    assert prev["found"] is True and prev["best_weight_kg"] == 65
    assert [(s["weight_kg"], s["reps"]) for s in prev["sets"]] == [(60, 8), (65, 6)]
