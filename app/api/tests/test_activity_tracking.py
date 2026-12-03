"""GPS activity tracking: stream upload, server-derived map line, records validation, privacy."""
import uuid

from fastapi.testclient import TestClient

from app.core import polyline
from app.main import app
from app.models.personal import PersonalActivityStream
from tests.conftest import TestingSessionLocal

client = TestClient(app)

M_PER_DEG_LAT = 111194.93


def _user() -> dict[str, str]:
    res = client.post(
        "/api/v1/auth/register/member",
        json={
            "full_name": "Track Runner",
            "email": f"runner-{uuid.uuid4().hex[:8]}@example.com",
            "password": "Password123!",
            "account_type": "independent",
        },
    )
    assert res.status_code == 201, res.text
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def _straight_run(meters: int = 5000, speed: float = 3.0):
    """One fix per second due north at `speed` m/s."""
    seconds = int(meters / speed)
    pts = [(12.97 + speed * s / M_PER_DEG_LAT, 77.59) for s in range(seconds + 1)]
    return pts, list(range(seconds + 1))


def _payload(points, times, **extra):
    body = {
        "activity_type": "running",
        "title": "Morning run",
        "started_at": "2026-12-03T00:30:00Z",
        "duration_seconds": times[-1],
        "moving_seconds": times[-1],
        "distance_meters": polyline.route_length_m(points),
        "visibility": "followers",
        "source": "gps",
        "client_ref": f"gps-{uuid.uuid4().hex}",
        "stream": {
            "polyline": polyline.encode(points),
            "times": times,
            "altitudes": [920.0] * len(points),
        },
    }
    body.update(extra)
    return body


def test_polyline_round_trip_and_trim():
    pts, _ = _straight_run(1000)
    decoded = polyline.decode(polyline.encode(pts))
    assert len(decoded) == len(pts)
    assert abs(polyline.route_length_m(decoded) - 1000) < 3
    trimmed = polyline.trim_ends(decoded, 200)
    assert 550 < polyline.route_length_m(trimmed) < 620
    assert polyline.trim_ends(decoded, 600) == []


def test_upload_gps_run_stores_stream_and_simplified_summary():
    headers = _user()
    pts, times = _straight_run(5004)  # 1668 s at 3 m/s → 5004 m, just over 5 km
    res = client.post(
        "/api/v1/personal/activities",
        json=_payload(pts, times, best_efforts={"1k": 333, "5k": 1666, "10k": 3000, "bogus": 1}),
        headers=headers,
    )
    assert res.status_code == 201, res.text
    out = res.json()
    assert out["visibility"] == "followers" and out["is_private"] is False
    assert out["has_stream"] is True
    assert out["source"] == "gps"
    # Straight line → simplified to its two ends by the server, whatever the client sent.
    assert len(polyline.decode(out["summary_polyline"])) == 2
    # Unknown keys and distances the run doesn't cover are dropped.
    assert out["best_efforts"] == {"1k": 333, "5k": 1666}
    assert "route_points" not in out["metadata"]

    stream = client.get(f"/api/v1/personal/activities/{out['id']}/stream", headers=headers)
    assert stream.status_code == 200
    body = stream.json()
    assert body["point_count"] == len(pts)
    assert body["times"][-1] == times[-1]

    # Retrying the same upload (offline queue) does not duplicate it.
    again = client.post("/api/v1/personal/activities", json={**_payload(pts, times), "client_ref": out["client_ref"]}, headers=headers)
    assert again.status_code == 201 and again.json()["id"] == out["id"]


def test_stream_is_owner_only():
    owner, other = _user(), _user()
    pts, times = _straight_run(500)
    act = client.post("/api/v1/personal/activities", json=_payload(pts, times, visibility="public"), headers=owner).json()
    assert client.get(f"/api/v1/personal/activities/{act['id']}/stream", headers=other).status_code == 404
    assert client.get(f"/api/v1/personal/activities/{act['id']}", headers=other).status_code == 404


def test_invalid_streams_are_rejected():
    headers = _user()
    pts, times = _straight_run(500)
    bad_cases = [
        {"stream": {"polyline": "@@@", "times": [0]}},  # garbage polyline
        {"stream": {"polyline": polyline.encode(pts), "times": times[:-1]}},  # length mismatch
        {"stream": {"polyline": polyline.encode(pts), "times": list(reversed(times))}},  # time goes back
        {"duration_seconds": 10},  # track longer than the activity
    ]
    for case in bad_cases:
        res = client.post("/api/v1/personal/activities", json=_payload(pts, times, **case), headers=headers)
        assert res.status_code == 422, (case, res.text)


def test_impossible_or_indoor_records_are_not_stored():
    headers = _user()
    pts, times = _straight_run(1200)
    fast = client.post("/api/v1/personal/activities", json=_payload(pts, times, best_efforts={"1k": 30}), headers=headers)
    assert fast.json()["best_efforts"] == {}  # 33 m/s on foot
    indoor = client.post(
        "/api/v1/personal/activities",
        json={**_payload(pts, times, best_efforts={"1k": 300}), "session_type": "Indoor"},
        headers=headers,
    )
    assert indoor.json()["best_efforts"] == {}


def test_visibility_update_and_clear_route_and_delete():
    headers = _user()
    pts, times = _straight_run(500)
    act = client.post("/api/v1/personal/activities", json=_payload(pts, times), headers=headers).json()
    aid = act["id"]

    upd = client.patch(f"/api/v1/personal/activities/{aid}", json={"visibility": "private", "hide_route_ends_m": 500}, headers=headers)
    assert upd.json()["visibility"] == "private" and upd.json()["is_private"] is True
    assert upd.json()["hide_route_ends_m"] == 500

    # Old clients that only know is_private still work.
    legacy = client.patch(f"/api/v1/personal/activities/{aid}", json={"is_private": False}, headers=headers)
    assert legacy.json()["visibility"] == "followers"

    cleared = client.patch(f"/api/v1/personal/activities/{aid}", json={"clear_route": True}, headers=headers)
    assert cleared.json()["has_stream"] is False and cleared.json()["summary_polyline"] is None
    assert client.get(f"/api/v1/personal/activities/{aid}/stream", headers=headers).status_code == 404

    act2 = client.post("/api/v1/personal/activities", json=_payload(pts, times), headers=headers).json()
    assert client.delete(f"/api/v1/personal/activities/{act2['id']}", headers=headers).status_code == 200
    with TestingSessionLocal() as db:
        assert db.query(PersonalActivityStream).filter_by(activity_id=act2["id"]).count() == 0


def test_legacy_clients_without_new_fields_still_work():
    headers = _user()
    res = client.post(
        "/api/v1/personal/activities",
        json={"activity_type": "running", "title": "Old app run", "duration_seconds": 600, "distance_meters": 2000, "is_private": True},
        headers=headers,
    )
    assert res.status_code == 201
    out = res.json()
    assert out["visibility"] == "private" and out["has_stream"] is False and out["splits"] == []
