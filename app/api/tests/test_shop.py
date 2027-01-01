"""Sponsored partner shop: only super admins manage offers; users see active ones; clicks are anonymous."""
import uuid

from fastapi.testclient import TestClient

from app.core.security import create_access_token, get_password_hash
from app.main import app
from app.models.shop import SponsoredOfferClick
from app.models.user import User
from tests.conftest import TestingSessionLocal

client = TestClient(app)
API = "/api/v1"


def _superadmin() -> dict:
    with TestingSessionLocal() as db:
        u = User(email=f"shop.admin.{uuid.uuid4().hex[:6]}@example.com", full_name="Admin",
                 hashed_password=get_password_hash("x"), is_superadmin=True, is_active=True)
        db.add(u)
        db.commit()
        return {"Authorization": f"Bearer {create_access_token(u.id, None, 'SUPER_ADMIN')}"}


def _solo() -> dict:
    res = client.post(f"{API}/auth/register/member", json={
        "full_name": "Shopper", "email": f"shopper.{uuid.uuid4().hex[:6]}@example.com",
        "password": "Password123!", "account_type": "independent",
    })
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


OFFER = {
    "partner_name": "WheyCo",
    "title": "Whey Isolate 1kg",
    "category": "supplements",
    "destination_url": "https://partner.example.com/whey?ref=repsi",
    "price_label": "From ₹1,999",
    "coupon_code": "REPSI10",
}


def test_shop_admin_only_https_and_anonymous_clicks():
    admin, solo = _superadmin(), _solo()

    assert client.post(f"{API}/shop/admin/offers", headers=solo, json=OFFER).status_code == 403
    assert client.post(f"{API}/shop/admin/offers", headers=admin,
                       json={**OFFER, "destination_url": "javascript:alert(1)"}).status_code == 422
    assert client.post(f"{API}/shop/admin/offers", headers=admin,
                       json={**OFFER, "destination_url": "http://insecure.example.com"}).status_code == 422

    created = client.post(f"{API}/shop/admin/offers", headers=admin, json=OFFER)
    assert created.status_code == 201, created.text
    oid = created.json()["id"]
    assert "Sponsored" in created.json()["disclosure"]

    offers = client.get(f"{API}/shop/offers", headers=solo).json()
    assert any(o["id"] == oid for o in offers)
    assert client.get(f"{API}/shop/offers").status_code == 401

    click = client.post(f"{API}/shop/offers/{oid}/click", headers=solo, json={"platform": "android"})
    assert click.status_code == 200
    assert click.json()["destination_url"].startswith("https://")
    with TestingSessionLocal() as db:
        row = db.query(SponsoredOfferClick).filter(SponsoredOfferClick.offer_id == oid).one()
        assert not hasattr(row, "user_id")

    stats = client.get(f"{API}/shop/admin/offers", headers=admin).json()
    assert next(o for o in stats if o["id"] == oid)["clicks"] == 1

    assert client.delete(f"{API}/shop/admin/offers/{oid}", headers=admin).status_code == 200
    assert all(o["id"] != oid for o in client.get(f"{API}/shop/offers", headers=solo).json())
    assert client.post(f"{API}/shop/offers/{oid}/click", headers=solo).status_code == 404


def test_shop_merchants_search_featured_and_click_stats():
    admin, solo = _superadmin(), _solo()
    amazon = client.post(f"{API}/shop/admin/offers", headers=admin, json={
        **OFFER, "title": "Fitness watch X", "merchant": "amazon", "category": "smartwatches", "is_featured": True,
        "price_label": "From ₹2,999"}).json()
    client.post(f"{API}/shop/admin/offers", headers=admin, json={**OFFER, "title": "Gold whey", "merchant": "nutrabay",
                                                                   "category": "protein"})
    found = client.get(f"{API}/shop/offers", headers=solo, params={"search": "watch"}).json()
    assert [o["id"] for o in found] == [amazon["id"]]
    assert found[0]["merchant_disclosure"] and found[0]["price_updated_at"]
    assert all(o["merchant"] == "nutrabay" for o in client.get(f"{API}/shop/offers", headers=solo,
                                                               params={"merchant": "nutrabay"}).json())
    assert client.get(f"{API}/shop/offers", headers=solo).json()[0]["is_featured"] is True
    client.post(f"{API}/shop/offers/{amazon['id']}/click", headers=solo, json={"platform": "web", "source": "shop_home"})
    stats = client.get(f"{API}/shop/admin/stats", headers=admin).json()
    assert stats["by_merchant"].get("amazon", 0) >= 1 and stats["top_products"]
    assert client.get(f"{API}/shop/admin/stats", headers=solo).status_code == 403


def test_recommended_matches_goal_and_reports_conversions():
    admin, solo = _superadmin(), _solo()
    tag = uuid.uuid4().hex[:6]
    match = client.post(f"{API}/shop/admin/offers", headers=admin, json={
        **OFFER, "title": f"Creatine {tag}", "category": "creatine", "goal_tags": "muscle_gain",
        "rating": 4.5, "rating_count": 1200, "conversions": 3, "commission_total": 450})
    assert match.status_code == 201, match.text
    assert match.json()["rating"] == 4.5 and match.json()["conversions"] == 3

    rec = client.get(f"{API}/shop/recommended", headers=solo)
    assert rec.status_code == 200, rec.text
    body = rec.json()
    assert body["goal"] and isinstance(body["items"], list)
    assert client.get(f"{API}/shop/recommended").status_code == 401

    stats = client.get(f"{API}/shop/admin/stats", headers=admin).json()
    assert stats["conversions"] >= 3 and stats["commission_total"] >= 450


def test_many_products_at_once_and_only_filters_with_products():
    admin, solo = _superadmin(), _solo()
    tag = uuid.uuid4().hex[:8]
    cat = f"cat_{tag}"
    assert client.post(f"{API}/superadmin/commerce/shop/categories", headers=admin, json={"name": cat}).status_code == 201
    items = [{**OFFER, "title": f"Whey {tag} {n}", "category": cat, "merchant": "nutrabay",
              "destination_url": f"https://partner.example.com/{tag}/{n}"} for n in range(45)]

    assert cat not in client.get(f"{API}/shop/filters", headers=solo).json()["categories"]
    assert client.post(f"{API}/shop/admin/offers/bulk", headers=solo, json={"items": items}).status_code == 403
    bad = [items[0], {**items[1], "destination_url": "http://insecure.example.com"}]
    assert client.post(f"{API}/shop/admin/offers/bulk", headers=admin, json={"items": bad}).status_code == 422
    assert client.post(f"{API}/shop/admin/offers/bulk", headers=admin,
                       json={"items": [{**items[0], "category": "nope_nope"}]}).status_code == 422

    # The same link twice in one list, or sent again later, is one product.
    res = client.post(f"{API}/shop/admin/offers/bulk", headers=admin, json={"items": items + items[:1]})
    assert res.status_code == 201, res.text
    assert res.json() == {"added": 45, "already_there": 1, "approval_status": "approved"}
    again = client.post(f"{API}/shop/admin/offers/bulk", headers=admin, json={"items": items})
    assert again.json()["added"] == 0

    filters = client.get(f"{API}/shop/filters", headers=solo).json()
    assert filters["categories"][cat] == 45 and filters["merchants"]["nutrabay"] >= 45
    pages = [client.get(f"{API}/shop/offers", headers=solo, params={"category": cat, "page": p, "page_size": 40}).json() for p in (1, 2)]
    assert [len(p) for p in pages] == [40, 5]
    assert len({o["id"] for p in pages for o in p}) == 45
