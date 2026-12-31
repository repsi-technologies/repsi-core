"""Barcode lookup for packaged food (Open Food Facts), with the user's own label entries winning."""
import httpx
import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.services import barcode_food

client = TestClient(app)
V1 = "/api/v1/personal"
MAGGI = "8901058851298"


def _independent(email: str) -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register/member",
        json={"full_name": "Scanner", "email": email, "password": "Password123!", "account_type": "independent"},
    )
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


@pytest.fixture
def provider():
    """Stands in for Open Food Facts at the HTTP boundary."""
    state = {"calls": [], "reply": lambda code: httpx.Response(200, json={"status": 0})}

    def handler(request: httpx.Request) -> httpx.Response:
        state["calls"].append(request)
        return state["reply"](request.url.path.rsplit("/", 1)[-1])

    barcode_food.set_client_for_tests(httpx.Client(transport=httpx.MockTransport(handler)))
    yield state
    barcode_food.set_client_for_tests(None)


def _product(**over):
    body = {
        "product_name": "Masala Noodles", "brands": "Maggi, Nestle", "serving_size": "1 pack (70 g)", "serving_quantity": "70",
        "image_front_small_url": "https://images.openfoodfacts.org/images/products/890/front.200.jpg",
        "nutriments": {"energy-kcal_100g": 437, "proteins_100g": 8.2, "carbohydrates_100g": 44.5, "fat_100g": 15.7, "fiber_100g": 3.9},
    } | over
    return lambda code: httpx.Response(200, json={"status": 1, "product": body})


def test_lookup_gives_one_serving_and_is_remembered(provider):
    h = _independent("scan-ok@example.com")
    provider["reply"] = _product()
    res = client.get(f"{V1}/foods/barcode/{MAGGI}", headers=h)
    assert res.status_code == 200, res.text
    food = res.json()
    assert food["name"] == "Maggi Masala Noodles" and food["barcode"] == MAGGI
    assert food["serving_label"] == "1 pack (70 g)" and food["serving_grams"] == 70
    assert food["calories"] == 305.9 and food["protein_g"] == 5.7
    assert food["image_url"].startswith("https://images.openfoodfacts.org/")
    assert food["source"] == "Open Food Facts" and food["is_custom"] is False and food["id"] is None
    client.get(f"{V1}/foods/barcode/{MAGGI}", headers=_independent("scan-ok2@example.com"))
    assert len(provider["calls"]) == 1  # the second person's scan is answered from our copy
    assert "scan-ok" not in str(provider["calls"][0].headers)


def test_no_serving_size_falls_back_to_100_g_and_kilojoules(provider):
    h = _independent("scan-100@example.com")
    provider["reply"] = _product(serving_size=None, serving_quantity=None, nutriments={"energy_100g": 2092, "proteins_100g": 6})
    food = client.get(f"{V1}/foods/barcode/3017624010701", headers=h).json()
    assert food["serving_grams"] == 100 and food["serving_label"] == "100 g" and food["calories"] == 500


def test_unknown_product_is_404_and_not_asked_again_at_once(provider):
    h = _independent("scan-none@example.com")
    for _ in range(2):
        res = client.get(f"{V1}/foods/barcode/4006381333931", headers=h)
        assert res.status_code == 404 and "label" in res.json()["detail"]
    assert len(provider["calls"]) == 1


def test_product_without_calories_is_treated_as_unknown(provider):
    h = _independent("scan-nokcal@example.com")
    provider["reply"] = _product(nutriments={})
    assert client.get(f"{V1}/foods/barcode/5901234123457", headers=h).status_code == 404


def test_provider_down_is_503_and_not_remembered(provider):
    h = _independent("scan-down@example.com")
    provider["reply"] = lambda code: httpx.Response(500)
    assert client.get(f"{V1}/foods/barcode/9780201379624", headers=h).status_code == 503
    provider["reply"] = _product()
    assert client.get(f"{V1}/foods/barcode/9780201379624", headers=h).status_code == 200


@pytest.mark.parametrize("code", ["123", "89010588512992", "8901058851297", "abcdefghijklm"])
def test_bad_codes_are_refused_without_a_lookup(provider, code):
    h = _independent(f"scan-bad-{code}@example.com")
    assert client.get(f"{V1}/foods/barcode/{code}", headers=h).status_code == 422
    assert provider["calls"] == []


def test_foreign_image_hosts_are_dropped(provider):
    h = _independent("scan-img@example.com")
    provider["reply"] = _product(image_front_small_url="https://evil.example.com/x.jpg")
    assert client.get(f"{V1}/foods/barcode/8901262010016", headers=h).json()["image_url"] is None


def test_own_label_entry_wins_and_stays_private(provider):
    a, b = _independent("label-a@example.com"), _independent("label-b@example.com")
    body = {"name": "My peanut bar", "serving_label": "1 bar", "serving_grams": 40, "calories": 210, "protein_g": 9, "barcode": "96385074"}
    res = client.post(f"{V1}/foods", json=body, headers=a)
    assert res.status_code == 201 and res.json()["barcode"] == "96385074"
    mine = client.get(f"{V1}/foods/barcode/96385074", headers=a)
    assert mine.status_code == 200 and mine.json()["name"] == "My peanut bar" and mine.json()["is_custom"] is True
    assert provider["calls"] == []
    assert client.get(f"{V1}/foods/barcode/96385074", headers=b).status_code == 404
    assert client.post(f"{V1}/foods", json=body | {"barcode": "12"}, headers=a).status_code == 422


def test_lookup_needs_sign_in(provider):
    assert client.get(f"{V1}/foods/barcode/{MAGGI}").status_code == 401
