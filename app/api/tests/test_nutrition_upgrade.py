"""Nutrition upgrade (2026-12): dish pictures, single pieces, recipes and day plans, BMI, walks."""
from datetime import date

from fastapi.testclient import TestClient

from app.core.food_seed import CURATED_FOODS
from app.core.food_visuals import food_emoji
from app.main import app
from app.services.personal import compute_bmi

client = TestClient(app)

TINY_JPEG = "data:image/jpeg;base64," + "A" * 64


def _independent(email: str) -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register/member",
        json={"full_name": "Nutri User", "email": email, "password": "Password123!", "account_type": "independent"},
    )
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def test_emoji_matches_whole_words_and_falls_back_to_category():
    assert food_emoji("Masala Dosa") == "🥞"
    assert food_emoji("Idli (Steamed)") == "🍚"
    assert food_emoji("Steamed White Rice") == "🍚"  # "tea" must not match "steamed"
    assert food_emoji("Whey Protein Isolate") == "🥛"  # "roti" must not match "protein"
    assert food_emoji("Kambu Koozh (Pearl Millet Porridge)") == "🥣"  # not 🍐 for "pearl"
    assert food_emoji("Gulab Jamun (1 piece)") == "🍬"
    assert food_emoji("Coconut Chutney") == "🥣"
    assert food_emoji("Something New", "fruit") == "🍎"
    assert food_emoji("Something New") == "🍽️"


def test_catalog_slugs_unique_and_single_pieces_searchable():
    slugs = [f["slug"] for f in CURATED_FOODS]
    assert len(slugs) == len(set(slugs))
    h = _independent("single-pieces@example.com")
    found = client.get("/api/v1/personal/foods", params={"search": "idiyappam"}, headers=h).json()
    names = [f["name"] for f in found]
    assert "Idiyappam (1 piece)" in names
    one = next(f for f in found if f["name"] == "Idiyappam (1 piece)")
    assert one["unit_type"] == "piece" and one["emoji"] == "🍚" and one["image_data"] is None
    jamun = client.get("/api/v1/personal/foods", params={"search": "gulab jamun"}, headers=h).json()
    assert any(f["name"] == "Gulab Jamun (1 piece)" for f in jamun)


def test_protein_sort_lists_protein_dense_foods_first():
    h = _independent("protein-sort@example.com")
    rows = client.get("/api/v1/personal/foods", params={"sort": "protein", "limit": 10}, headers=h).json()
    assert len(rows) == 10
    density = [r["protein_g"] / r["calories"] for r in rows]
    assert density == sorted(density, reverse=True)
    assert density[0] > 0.15  # egg white / chicken breast territory, not biryani


def test_custom_food_photo_is_validated_and_owned():
    h = _independent("food-photo@example.com")
    other = _independent("food-photo-other@example.com")
    bad = client.post("/api/v1/personal/foods", headers=h, json={"name": "Mom's Kozhukattai", "calories": 90, "image_data": "javascript:alert(1)"})
    assert bad.status_code == 422
    huge = client.post("/api/v1/personal/foods", headers=h, json={"name": "Big", "calories": 90, "image_data": TINY_JPEG + "A" * 400_000})
    assert huge.status_code == 422
    ok = client.post("/api/v1/personal/foods", headers=h, json={"name": "Mom's Kozhukattai", "calories": 90, "image_data": TINY_JPEG})
    assert ok.status_code == 201, ok.text
    assert ok.json()["image_data"] == TINY_JPEG
    mine = client.get("/api/v1/personal/foods", params={"custom_only": True}, headers=h).json()
    assert [f["name"] for f in mine] == ["Mom's Kozhukattai"]
    assert client.get("/api/v1/personal/foods", params={"custom_only": True}, headers=other).json() == []


def test_recipe_logs_one_serving_and_day_plan_logs_each_slot():
    h = _independent("plans@example.com")
    other = _independent("plans-other@example.com")
    today = date.today().isoformat()

    recipe = client.post("/api/v1/personal/meals", headers=h, json={
        "name": "Chicken Curry (family pot)",
        "kind": "recipe",
        "servings": 4,
        "meal_slot": "dinner",
        "notes": "Brown onions, add chicken, simmer 25 min.",
        "image_data": TINY_JPEG,
        "items": [
            {"food_name": "Chicken breast", "quantity": 8, "calories": 165, "protein_g": 31, "carbs_g": 0, "fat_g": 3.6},
            {"food_name": "Cooking oil", "quantity": 2, "calories": 120, "protein_g": 0, "carbs_g": 0, "fat_g": 14},
        ],
    })
    assert recipe.status_code == 201, recipe.text
    r = recipe.json()
    assert r["kind"] == "recipe" and r["servings"] == 4
    assert r["total_calories"] == 1560
    assert r["per_serving"]["calories"] == 390 and r["per_serving"]["protein_g"] == 62
    assert r["emoji"] == "🍗" and r["image_data"] == TINY_JPEG

    # Someone else can't log my recipe.
    assert client.post(f"/api/v1/personal/meals/{r['id']}/log", headers=other, json={}).status_code == 404

    logged = client.post(f"/api/v1/personal/meals/{r['id']}/log", headers=h, json={"logged_on": today, "servings": 1.5, "client_ref": "recipe-1"})
    assert logged.status_code == 201, logged.text
    [entry] = logged.json()
    assert entry["meal_slot"] == "dinner" and entry["calories"] == 585 and entry["unit"] == "serving"
    # Same client_ref: no duplicate.
    again = client.post(f"/api/v1/personal/meals/{r['id']}/log", headers=h, json={"logged_on": today, "servings": 1.5, "client_ref": "recipe-1"})
    assert again.json()[0]["id"] == entry["id"]

    plan = client.post("/api/v1/personal/meals", headers=h, json={
        "name": "Cutting day",
        "kind": "day_plan",
        "items": [
            {"food_name": "Idli (Steamed)", "quantity": 3, "calories": 78, "protein_g": 2.2, "carbs_g": 16, "fat_g": 0.4, "meal_slot": "breakfast"},
            {"food_name": "Grilled Chicken Breast", "quantity": 1.5, "calories": 165, "protein_g": 31, "carbs_g": 0, "fat_g": 3.6, "meal_slot": "lunch"},
            {"food_name": "Almonds (Raw)", "quantity": 1, "calories": 70, "protein_g": 2.5, "carbs_g": 2.6, "fat_g": 6, "meal_slot": "snacks"},
        ],
    })
    assert plan.status_code == 201, plan.text
    p = plan.json()
    assert p["kind"] == "day_plan" and p["servings"] == 1
    logs = client.post(f"/api/v1/personal/meals/{p['id']}/log", headers=h, json={"logged_on": today}).json()
    assert [(e["meal_slot"], e["calories"]) for e in logs] == [("breakfast", 234), ("lunch", 247.5), ("snacks", 70)]

    day = client.get("/api/v1/personal/nutrition/day", params={"on": today}, headers=h).json()
    assert day["calories_consumed"] == round(585 + 234 + 247.5 + 70)
    assert {e["emoji"] for e in day["entries"]} >= {"🍚", "🍗"}


def test_bmi_and_day_activity():
    assert compute_bmi(None, 170) is None
    b = compute_bmi(70, 175)
    assert b["bmi"] == 22.9 and b["category"] == "normal"
    assert b["healthy_weight_min_kg"] == 56.7 and b["healthy_weight_max_kg"] == 76.3
    assert compute_bmi(50, 175)["category"] == "underweight"
    assert compute_bmi(85, 175)["category"] == "overweight"
    assert compute_bmi(100, 175)["category"] == "obese"

    h = _independent("bmi-walk@example.com")
    calc = client.post("/api/v1/personal/nutrition/calculate-targets", headers=h, json={
        "age": 30, "gender": "female", "weight_kg": 60, "height_cm": 160, "save_to_profile": True,
    })
    assert calc.status_code == 200, calc.text
    assert calc.json()["bmi"]["bmi"] == 23.4

    today = date.today().isoformat()
    walk = client.post("/api/v1/personal/activities", headers=h, json={
        "activity_type": "walking", "title": "Evening walk", "performed_on": today,
        "duration_seconds": 1800, "distance_meters": 2500, "calories_kcal": 140,
    })
    assert walk.status_code in (200, 201), walk.text
    day = client.get("/api/v1/personal/nutrition/day", params={"on": today}, headers=h).json()
    assert day["activity"]["walks_logged"] == 1
    assert day["activity"]["walk_km"] == 2.5
    assert day["activity"]["calories_burned"] == 140
    assert day["net_calories"] == day["calories_consumed"] - 140
    assert day["bmi"]["bmi"] == 23.4


def test_photo_scan_matches_ai_dish_names_to_catalog(monkeypatch):
    """The AI's dish names ("2 Idlis", "Ghee Roast Dosa (crispy)") land on the right catalog dishes."""
    from app.services import ai_core

    def fake_run(db, ctx, feature, *, validate, **kw):
        raw = {"items": [
            {"name": "Idli (2 pieces)", "grams": 120, "confidence": "high"},
            {"name": "Sambar", "grams": 150, "confidence": "high"},
            {"name": "Crispy Ghee Roast Dosa", "grams": 110, "confidence": "medium"},
            {"name": "Coconut Chutney", "grams": 40, "confidence": "high"},
            {"name": "Mystery Paste", "grams": 30, "confidence": "low"},
        ]}
        return ai_core.AiResult(data=validate(raw), source="ai")

    monkeypatch.setattr(ai_core, "run", fake_run)
    h = _independent("photo-scan@example.com")
    res = client.post("/api/v1/ai/food-photo", headers=h, json={"image_base64": "/9j/" + "A" * 200, "mime_type": "image/jpeg"})
    assert res.status_code == 200, res.text
    items = res.json()["items"]
    names = [(it["food"] or {}).get("name") for it in items]
    assert names[0].startswith("Idli")
    assert names[1] == "Sambar (Toor Dal & Veg)"  # the dish, not "Sambar Vada"
    assert names[2] == "Ghee Roast Dosa"
    assert names[3] == "Coconut Chutney"
    assert names[4] is None  # unknown dish: no made-up match
    idli = items[0]
    assert idli["food"]["emoji"] == "🍚"
    assert idli["calories"] == round(idli["food"]["calories"] * 120 / idli["food"]["serving_grams"])
