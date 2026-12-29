"""GPS activity tracking: stream upload, server-derived map line, records validation, privacy."""
import uuid
from datetime import date, datetime, timedelta, timezone

import pytest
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


# ── Phase 3: history, stats, records ──────────────────────────────────────


def _gps(headers, *, meters=5004, speed=3.0, started="2026-11-02T00:30:00Z", efforts=None, kind="running", **extra):
    pts, times = _straight_run(meters, speed)
    body = _payload(pts, times, started_at=started, activity_type=kind, best_efforts=efforts or {}, **extra)
    res = client.post("/api/v1/personal/activities", json=body, headers=headers)
    assert res.status_code == 201, res.text
    return res.json()


def test_records_improve_over_time_and_follow_deletes():
    headers = _user()
    first = _gps(headers, started="2026-10-01T00:30:00Z", efforts={"1k": 330, "5k": 1700})
    second = _gps(headers, started="2026-10-08T00:30:00Z", efforts={"1k": 300, "5k": 1750})
    # Manual (no stream) and indoor entries never set records, whatever they claim.
    client.post("/api/v1/personal/activities", json={
        "activity_type": "running", "title": "Typed", "duration_seconds": 600, "distance_meters": 42195,
        "best_efforts": {"1k": 100},
    }, headers=headers)

    rec = client.get("/api/v1/personal/records", headers=headers).json()["sports"]["running"]
    by_key = {r["key"]: r for r in rec}
    assert by_key["1k"]["value"] == 300 and by_key["1k"]["activity_id"] == second["id"]
    assert [h["value"] for h in by_key["1k"]["history"]] == [330, 300]
    assert by_key["5k"]["value"] == 1700 and by_key["5k"]["activity_id"] == first["id"]
    assert by_key["longest"]["value"] < 6000  # the typed 42 km doesn't count

    mine = client.get(f"/api/v1/personal/activities/{second['id']}/records", headers=headers).json()["records"]
    assert {(r["key"], r["is_current"]) for r in mine} >= {("1k", True)}

    # Deleting the record holder hands the record back to the previous best.
    client.delete(f"/api/v1/personal/activities/{second['id']}", headers=headers)
    rec = client.get("/api/v1/personal/records", headers=headers).json()["sports"]["running"]
    assert {r["key"]: r["value"] for r in rec}["1k"] == 330


def test_records_are_private_to_the_owner():
    owner, other = _user(), _user()
    act = _gps(owner, efforts={"1k": 300})
    assert client.get(f"/api/v1/personal/activities/{act['id']}/records", headers=other).status_code == 404
    assert client.get("/api/v1/personal/records", headers=other).json() == {"sports": {}}


def test_history_pages_without_gaps_or_repeats():
    headers = _user()
    ids = [
        _gps(headers, meters=600, started=f"2026-11-{d:02d}T01:00:00Z")["id"]
        for d in range(1, 8)
    ]
    seen, before = [], None
    while True:
        params = {"limit": 3, **({"before": before} if before else {})}
        page = client.get("/api/v1/personal/activities/history", params=params, headers=headers).json()
        seen += [i["id"] for i in page["items"]]
        before = page["next_before"]
        if not before:
            break
    assert seen == list(reversed(ids))
    ride = client.get("/api/v1/personal/activities/history", params={"sport": "cycling"}, headers=headers).json()
    assert ride["items"] == []


def test_weekly_stats_streak_and_longest():
    from app.services.activity_stats import ActivityStatsService
    from tests.conftest import TestingSessionLocal as S

    headers = _user()
    # Mon 2026-11-16 and Mon 2026-11-23 (two consecutive weeks), plus a ride.
    _gps(headers, meters=3000, started="2026-11-16T01:00:00Z")
    _gps(headers, meters=5004, started="2026-11-23T01:00:00Z")
    _gps(headers, meters=20000, speed=8, started="2026-11-24T01:00:00Z", kind="cycling")

    me = client.get("/api/v1/auth/me", headers=headers).json()
    user_id = me.get("id") or me.get("user", {}).get("id")
    with S() as db:
        stats = ActivityStatsService(db, user_id).stats(period="week", sport=None, today=date(2026, 11, 25))
        runs = ActivityStatsService(db, user_id).stats(period="week", sport="running", today=date(2026, 11, 25))
    assert len(stats["buckets"]) == 12
    assert stats["buckets"][-1]["count"] == 2  # run + ride this week
    assert stats["streak"] == {"current_weeks": 2, "best_weeks": 2}
    assert stats["longest"]["activity_type"] == "cycling"
    assert abs(runs["totals"]["distance_m"] - 8004) < 10
    assert runs["buckets"][-1]["avg_pace_sec_per_km"] == 333

    api = client.get("/api/v1/personal/activity-stats", params={"period": "month", "sport": "running"}, headers=headers)
    assert api.status_code == 200 and len(api.json()["buckets"]) == 12
    assert client.get("/api/v1/personal/activity-stats", params={"period": "day"}, headers=headers).status_code == 422


# ── Times: stored as UTC, always sent with their offset ───────────────────

def _instant(value: str) -> datetime:
    """What a phone reads: a time without an offset would be taken as the phone's own local time."""
    at = datetime.fromisoformat(value.replace("Z", "+00:00"))
    assert at.tzinfo is not None, f"{value} has no offset"
    return at


def test_activity_times_say_they_are_utc_everywhere():
    headers = {**_user(), "X-UTC-Offset": "330"}
    started = datetime.now(timezone.utc).replace(microsecond=0) - timedelta(minutes=5)
    pts, times = _straight_run(1200)
    sent = _payload(pts, times, activity_type="walking", started_at=started.isoformat().replace("+00:00", "Z"), best_efforts={"1k": 334})

    created = client.post("/api/v1/personal/activities", json=sent, headers=headers).json()
    again = client.post("/api/v1/personal/activities", json=sent, headers=headers).json()  # the same upload retried
    get = lambda path: client.get(f"/api/v1/personal/{path}", headers=headers).json()  # noqa: E731
    seen = [created, again, get(f"activities/{created['id']}"), get("activities")[0], get("activities/history")["items"][0],
            client.patch(f"/api/v1/personal/activities/{created['id']}", json={"title": "Evening walk"}, headers=headers).json()]
    for a in seen:
        assert _instant(a["started_at"]) == started
        assert _instant(a["completed_at"]) == started + timedelta(seconds=times[-1])
        assert abs(_instant(a["created_at"]) - datetime.now(timezone.utc)) < timedelta(minutes=2)
    records = get("records")["sports"]["walking"]
    assert records and all(_instant(r["achieved_at"]) == started for r in records)


def test_a_time_sent_with_another_offset_is_the_same_moment():
    pts, times = _straight_run(1200)
    a = client.post("/api/v1/personal/activities", json=_payload(pts, times, started_at="2026-12-29T16:33:00+05:30"), headers=_user()).json()
    assert _instant(a["started_at"]) == datetime(2026, 12, 29, 11, 3, tzinfo=timezone.utc)


@pytest.mark.parametrize("offset, day", [("330", "2026-12-29"), ("-300", "2026-12-28"), (None, "2026-12-28")])
def test_an_activity_belongs_to_the_day_on_the_persons_phone(offset, day):
    """4:30 AM on the 29th in India is still the 28th in UTC."""
    headers = {**_user(), **({"X-UTC-Offset": offset} if offset else {})}
    pts, times = _straight_run(1200)
    sent = _payload(pts, times, started_at="2026-12-28T23:00:00Z")
    a = client.post("/api/v1/personal/activities", json=sent, headers=headers).json()
    assert a["performed_on"] == day
    given = _payload(pts, times, started_at="2026-12-28T23:00:00Z", performed_on="2026-12-20")
    assert client.post("/api/v1/personal/activities", json=given, headers=headers).json()["performed_on"] == "2026-12-20"
