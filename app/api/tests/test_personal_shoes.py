"""Shoes and the distance run in each."""
from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)
V1 = "/api/v1/personal"


def _user(email: str) -> dict[str, str]:
    res = client.post("/api/v1/auth/register/member", json={
        "full_name": "Shoe Runner", "email": email, "password": "Password123!", "account_type": "independent"})
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def _shoe(h, name="Daily trainers", **extra):
    res = client.post(f"{V1}/shoes", headers=h, json={"name": name, **extra})
    assert res.status_code == 201, res.text
    return res.json()


def _run(h, metres, shoe_id=None, ref=None):
    res = client.post(f"{V1}/activities", headers=h, json={
        "activity_type": "running", "title": "Run", "duration_seconds": 1500, "distance_meters": metres,
        "shoe_id": shoe_id, "client_ref": ref, "metadata": {"goal_m": 5000, "run_type": "easy"}})
    assert res.status_code == 201, res.text
    return res.json()


def test_each_pair_keeps_its_own_distance():
    h = _user("shoes@example.com")
    a, b = _shoe(h, start_km=120), _shoe(h, "Race day")
    first = _run(h, 5000, a["id"], "r1")
    assert first["shoe_id"] == a["id"] and first["metadata"]["run_type"] == "easy"
    _run(h, 5000, a["id"], "r1")  # the same upload again counts once
    _run(h, 2500, a["id"])
    _run(h, 9000)
    shoes = {s["id"]: s for s in client.get(f"{V1}/shoes", headers=h).json()}
    assert (shoes[a["id"]]["total_km"], shoes[a["id"]]["runs"]) == (127.5, 2)
    assert (shoes[b["id"]]["total_km"], shoes[b["id"]]["runs"]) == (0, 0)


def test_changing_and_removing_the_shoe_on_a_saved_run():
    h = _user("shoes-change@example.com")
    a, b = _shoe(h), _shoe(h, "Trail")
    run = _run(h, 5000, a["id"])
    url = f"{V1}/activities/{run['id']}"
    assert client.patch(url, headers=h, json={"shoe_id": b["id"]}).json()["shoe_id"] == b["id"]
    assert client.patch(url, headers=h, json={"title": "Morning"}).json()["shoe_id"] == b["id"]
    assert client.patch(url, headers=h, json={"shoe_id": ""}).json()["shoe_id"] is None


def test_someone_elses_shoe_is_dropped_and_never_shown():
    mine, other = _user("shoes-me@example.com"), _user("shoes-other@example.com")
    theirs = _shoe(other)
    assert _run(mine, 5000, theirs["id"])["shoe_id"] is None
    assert _run(mine, 5000, "missing")["shoe_id"] is None
    assert client.get(f"{V1}/shoes", headers=mine).json() == []
    assert client.patch(f"{V1}/shoes/{theirs['id']}", headers=mine, json={"name": "x"}).status_code == 404
    assert client.get(f"{V1}/shoes", headers=other).json()[0]["runs"] == 0


def test_retry_makes_one_pair_and_retiring_keeps_it():
    h = _user("shoes-retry@example.com")
    a = _shoe(h, client_ref="s1")
    assert _shoe(h, client_ref="s1")["id"] == a["id"]
    done = client.patch(f"{V1}/shoes/{a['id']}", headers=h, json={"is_archived": True}).json()
    assert done["is_archived"] is True
    assert len(client.get(f"{V1}/shoes", headers=h).json()) == 1
    assert client.post(f"{V1}/shoes", headers=h, json={"name": "  "}).status_code == 422
