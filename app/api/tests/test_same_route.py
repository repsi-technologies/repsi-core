"""Compare a GPS run with earlier runs on the same route."""
import math
from datetime import datetime, timedelta

from fastapi.testclient import TestClient

from app.core import polyline
from app.main import app

client = TestClient(app)
V1 = "/api/v1/personal"
START = datetime(2026, 11, 2, 1, 0, 0)


def _independent(email: str) -> dict[str, str]:
    res = client.post("/api/v1/auth/register/member", json={
        "full_name": "Route Runner", "email": email, "password": "Password123!", "account_type": "independent"})
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def _loop(metres=5000, wobble=0.0, lat=11.0, lng=77.0, reverse=False):
    r = metres / (2 * math.pi)
    pts = []
    for i in range(201):
        a = 2 * math.pi * i / 200
        rr = r + wobble * math.sin(i)
        pts.append((lat + rr * math.sin(a) / 111_320, lng + rr * (1 - math.cos(a)) / (111_320 * math.cos(math.radians(lat)))))
    return pts[::-1] if reverse else pts


def _run(h, day, seconds, pts, kind="running", metres=5000):
    started = START + timedelta(days=day)
    n = len(pts)
    res = client.post(f"{V1}/activities", headers=h, json={
        "activity_type": kind, "title": f"Day {day}", "started_at": started.isoformat() + "Z",
        "duration_seconds": seconds, "moving_seconds": seconds, "distance_meters": metres,
        "avg_pace_sec_per_km": round(seconds / (metres / 1000)), "source": "gps",
        "splits": [{"index": i + 1, "distance_m": 1000, "seconds": seconds / 5} for i in range(5)],
        "stream": {"polyline": polyline.encode(pts), "times": [round(seconds * i / (n - 1)) for i in range(n)]}})
    assert res.status_code == 201, res.text
    return res.json()["id"]


def _same(h, activity_id):
    return client.get(f"{V1}/activities/{activity_id}/same-route", headers=h)


def test_finds_last_and_best_on_the_same_loop_only():
    h = _independent("same-route@example.com")
    best = _run(h, 0, 1500, _loop(wobble=8))
    _run(h, 1, 1400, _loop(lat=11.2))  # elsewhere
    _run(h, 2, 1300, _loop(metres=8000), metres=8000)  # longer
    _run(h, 3, 900, _loop(), kind="cycling")  # another sport
    last = _run(h, 7, 1600, _loop(wobble=12))
    today = _run(h, 14, 1550, _loop(wobble=5))
    _run(h, 20, 1000, _loop())  # later runs are not "last time"
    body = _same(h, today).json()
    assert body["count"] == 2
    assert body["previous"]["id"] == last and body["previous"]["moving_seconds"] == 1600
    assert body["best"]["id"] == best and body["best"]["avg_pace_sec_per_km"] == 300
    assert len(body["previous"]["splits"]) == 5


def test_opposite_direction_is_not_the_same_route():
    h = _independent("same-route-rev@example.com")
    square = [(11.0, 77.0), (11.01, 77.0), (11.01, 77.02), (11.0, 77.02), (11.0, 77.0)]
    _run(h, 0, 1500, square)
    again = _run(h, 1, 1500, square[::-1])
    assert _same(h, again).json() == {"count": 0, "previous": None, "best": None}


def test_no_route_gives_an_empty_answer_and_other_people_get_404():
    a, b = _independent("same-route-a@example.com"), _independent("same-route-b@example.com")
    first = _run(a, 0, 1500, _loop())
    assert _same(a, first).json()["count"] == 0
    assert _same(b, first).status_code == 404
    _run(b, 0, 1500, _loop())
    second = _run(a, 5, 1500, _loop())
    assert _same(a, second).json()["count"] == 1  # never counts someone else's run
    manual = client.post(f"{V1}/activities", headers=a, json={"activity_type": "running", "title": "Typed", "duration_seconds": 1500, "distance_meters": 5000}).json()["id"]
    assert _same(a, manual).json()["count"] == 0
