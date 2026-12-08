"""Owner-defined member sections: create, use on members, filter, archive, tenant isolation."""
from fastapi.testclient import TestClient

from app.main import app
from tests.factories import make_gym

client = TestClient(app)
API = "/api/v1"


def test_builtins_listed_and_owner_creates_sections():
    gym = make_gym("Sections Gym")
    owner = gym.headers["OWNER"]
    keys = [s["key"] for s in client.get(f"{API}/member-sections", headers=owner).json()]
    assert keys[:4] == ["general", "hosteller", "day_scholar", "staff"]

    r = client.post(f"{API}/member-sections", headers=owner, json={"label": "Day scholar 18-21"})
    assert r.status_code == 201, r.text
    assert r.json()["key"] == "day_scholar_18_21"
    assert client.post(f"{API}/member-sections", headers=owner, json={"label": "day scholar 18-21"}).status_code == 409
    free = client.post(f"{API}/member-sections", headers=owner, json={"label": "Sports quota", "fee_exempt": True}).json()

    # Staff can see, not create.
    assert client.get(f"{API}/member-sections", headers=gym.headers["STAFF"]).status_code == 200
    assert client.post(f"{API}/member-sections", headers=gym.headers["STAFF"], json={"label": "Nope"}).status_code == 403
    # Built-ins are fixed.
    assert client.put(f"{API}/member-sections/hosteller", headers=owner, json={"label": "X"}).status_code == 422

    # Members can be put in a custom section; a no-fee section defaults to fee-exempt.
    m = client.post(f"{API}/members", headers=owner, json={
        "first_name": "Arun", "phone": "+919811111101", "member_category": "day_scholar_18_21"})
    assert m.status_code == 201, m.text
    assert m.json()["member_category"] == "day_scholar_18_21" and m.json()["fee_exempt"] is False
    q = client.post(f"{API}/members", headers=owner, json={
        "first_name": "Bala", "phone": "+919811111102", "member_category": free["key"]})
    assert q.json()["fee_exempt"] is True

    listed = client.get(f"{API}/members?category=day_scholar_18_21", headers=owner).json()
    names = [x["first_name"] for x in listed.get("items", listed if isinstance(listed, list) else [])]
    assert names == ["Arun"]

    # Unknown section is refused.
    bad = client.put(f"{API}/members/{m.json()['id']}", headers=owner, json={"member_category": "martians"})
    assert bad.status_code == 422

    # Archived sections disappear from the list and can't be assigned; existing members keep the key.
    assert client.put(f"{API}/member-sections/day_scholar_18_21", headers=owner, json={"is_active": False}).status_code == 200
    keys = [s["key"] for s in client.get(f"{API}/member-sections", headers=owner).json()]
    assert "day_scholar_18_21" not in keys
    again = client.post(f"{API}/members", headers=owner, json={
        "first_name": "Chitra", "phone": "+919811111103", "member_category": "day_scholar_18_21"})
    assert again.status_code == 422


def test_sections_are_per_gym():
    a, b = make_gym("Gym A"), make_gym("Gym B")
    client.post(f"{API}/member-sections", headers=a.headers["OWNER"], json={"label": "Morning batch"})
    keys = [s["key"] for s in client.get(f"{API}/member-sections", headers=b.headers["OWNER"]).json()]
    assert "morning_batch" not in keys
    r = client.post(f"{API}/members", headers=b.headers["OWNER"], json={
        "first_name": "Dev", "phone": "+919811111104", "member_category": "morning_batch"})
    assert r.status_code == 422
