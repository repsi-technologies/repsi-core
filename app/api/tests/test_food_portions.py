"""Portions people recognise, dish photos with credit, and the amount used last time."""
import re
from datetime import date

import pytest
from fastapi.testclient import TestClient

from app.core.food_photos import food_photo
from app.core.food_portions import adds_cooking_fat, portions_for
from app.core.food_seed import CURATED_FOODS
from app.main import app

client = TestClient(app)
V1 = "/api/v1/personal"
FOODS = {f["slug"]: f for f in CURATED_FOODS}


def _named(start: str) -> dict:
    return next(f for f in CURATED_FOODS if f["name"].startswith(start))


def _independent(email: str) -> dict[str, str]:
    res = client.post("/api/v1/auth/register/member", json={
        "full_name": "Eater", "email": email, "password": "Password123!", "account_type": "independent"})
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


@pytest.mark.parametrize("food", CURATED_FOODS, ids=lambda f: f["slug"])
def test_every_food_has_sensible_portions(food):
    portions = portions_for(food)
    assert 3 <= len(portions) <= 4
    assert len({p["label"] for p in portions}) == len(portions)
    grams = [p["grams"] for p in portions]
    assert grams == sorted(grams) and grams[0] > 0
    for p in portions:
        assert p["servings"] == pytest.approx(p["grams"] / food["serving_grams"], rel=0.08)
        assert len(p["unit"]) <= 32
        # One sitting: nothing here should be a whole day's food.
        assert p["servings"] * food["calories"] < 2600


def test_labels_read_like_people_talk():
    def labels(start):
        return [p["label"] for p in portions_for(_named(start))]

    assert labels("Idli (Steamed)") == ["1 idli", "2 idlis", "3 idlis", "4 idlis"]
    assert labels("Masala Dosa") == ["Half dosa", "1 dosa", "2 dosas", "3 dosas"]
    assert labels("Sambar (Toor") == ["Small katori", "Medium katori", "Large katori"]
    assert labels("Grilled Chicken Breast") == ["Half a palm", "Palm size", "Whole hand"]
    assert labels("Chicken Biryani") == ["Half plate", "1 plate", "Big plate"]
    assert labels("Masala Chai")[0] == "Small cup"
    # A teaspoon of ghee and a tablespoon of oil describe the same spoons.
    assert portions_for(FOODS["ghee-1tsp"])[-1]["grams"] == 30
    assert portions_for(_named("Cooking Oil"))[-1]["grams"] == 28


def test_cooking_fat_is_only_asked_where_it_hides():
    assert adds_cooking_fat("Masala Dosa", "breakfast") and adds_cooking_fat("Chapati", "bread")
    for name, category in (("Apple", "fruit"), ("Boiled Egg", "protein"), ("Steamed White Rice", "rice"), ("Ghee", "fat")):
        assert not adds_cooking_fat(name, category)


def test_photos_are_free_to_use_and_credited():
    shown = 0
    for food in CURATED_FOODS:
        photo = food_photo(food["name"])
        if not photo:
            continue
        shown += 1
        assert re.match(r"https://(thumb|upload)\.wikimedia\.org/", photo["url"]) and photo["source"].startswith("https://commons.wikimedia.org/wiki/File:")
        assert re.search(r", (CC BY(-SA)? \d\.\d( \w\w)?|CC0|Public domain), Wikimedia Commons$", photo["credit"]), photo["credit"]
    assert shown > 0.6 * len(CURATED_FOODS)
    # The right dish, or none: near names must not borrow each other's picture.
    assert food_photo("Mutton Biryani (Dindigul / Ambur)") is None
    assert food_photo("Masala Dosa")["url"] != food_photo("Plain Dosa")["url"]
    assert food_photo("My own thing") is None and food_photo(None) is None


def test_search_remembers_the_last_amount_per_person():
    h, other = _independent("usual@example.com"), _independent("usual-other@example.com")

    def idli(headers):
        return next(f for f in client.get(f"{V1}/foods?search=idli", headers=headers).json() if f["name"] == "Idli (Steamed)")

    food = idli(h)
    assert food["usual"] is None and food["portions"][1]["label"] == "2 idlis"
    for count in (2, 3):
        res = client.post(f"{V1}/nutrition/food-logs", headers=h, json={
            "logged_on": date.today().isoformat(), "meal_slot": "breakfast", "food_item_id": food["id"], "food_name": food["name"],
            "quantity": count, "unit": "idlis", "calories": food["calories"] * count})
        assert res.status_code == 201, res.text
    assert idli(h)["usual"] == {"servings": 3.0, "quantity": 3.0, "unit": "idlis"}
    assert idli(other)["usual"] is None


def test_own_foods_keep_their_own_serving():
    h = _independent("own-serving@example.com")
    res = client.post(f"{V1}/foods", headers=h, json={
        "name": "Amma's idli", "serving_label": "1 plate", "calories": 200})
    assert res.status_code == 201, res.text
    body = res.json()
    assert body["portions"] == [] and body["image_url"] is None and body["cooking_fat"] is False
