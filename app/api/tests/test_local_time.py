"""Days, months and hours follow the gym's clock (or the phone's, in personal mode), not the server's UTC clock."""
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

from fastapi.testclient import TestClient

from app.core.security import create_access_token
from app.main import app
from app.models.attendance import Attendance
from app.models.finance import Payment, PaymentMethod, PaymentStatus
from app.models.user import Workspace
from app.services.membership_lifecycle import workspace_now
from tests.conftest import TestingSessionLocal
from tests.factories import make_gym

client = TestClient(app)
API = "/api/v1"
IST = ZoneInfo("Asia/Kolkata")


def _gym_in_india():
    gym = make_gym("Clock Gym")
    db = TestingSessionLocal()
    db.query(Workspace).filter(Workspace.id == gym.id).update({"timezone": "Asia/Kolkata"})
    db.commit()
    db.close()
    return gym


def _visit(gym, local: datetime):
    db = TestingSessionLocal()
    db.add(Attendance(workspace_id=gym.id, member_id=gym.member_id,
                      check_in_time=local.astimezone(timezone.utc), check_out_time=local.astimezone(timezone.utc)))
    db.commit()
    db.close()


def _metrics(gym):
    r = client.get(f"{API}/dashboard/metrics", headers=gym.headers["OWNER"])
    assert r.status_code == 200, r.text
    return r.json()


def test_peak_hour_and_days_use_the_gyms_clock():
    gym = _gym_in_india()
    today = datetime.now(IST).date()
    # 07:40 in India is 02:10 UTC; 04:30 in India is 23:00 UTC the day before.
    for d in (1, 2, 3):
        _visit(gym, datetime(*(today - timedelta(days=d)).timetuple()[:3], 7, 40, tzinfo=IST))
    _visit(gym, datetime(*(today - timedelta(days=2)).timetuple()[:3], 4, 30, tzinfo=IST))
    m = _metrics(gym)
    assert m["attendance_peak_hour"] == "7:00 AM – 8:00 AM"
    assert [p["value"] for p in m["attendance_chart"]][-4:] == [1, 2, 1, 0]
    assert m["attendance_chart"][-1]["label"] == today.strftime("%a")


def test_todays_check_ins_start_at_the_gyms_midnight():
    gym = _gym_in_india()
    midnight = datetime.now(IST).replace(hour=0, minute=0, second=0, microsecond=0)
    _visit(gym, midnight)
    _visit(gym, midnight - timedelta(minutes=1))
    assert _metrics(gym)["today_attendance"] == 1


def test_revenue_months_start_at_the_gyms_midnight():
    gym = _gym_in_india()
    first = datetime.now(IST).replace(day=1, hour=0, minute=0, second=0, microsecond=0)
    db = TestingSessionLocal()
    for amount, when in ((500, first), (300, first - timedelta(minutes=1))):
        db.add(Payment(workspace_id=gym.id, member_id=gym.member_id, amount=amount, method=PaymentMethod.CASH,
                       status=PaymentStatus.SUCCESS, paid_at=when.astimezone(timezone.utc).replace(tzinfo=None)))
    db.commit()
    db.close()
    m = _metrics(gym)
    assert m["monthly_revenue"] == 500
    assert [p["value"] for p in m["revenue_chart"]][-2:] == [300, 500]


def test_workspace_now_falls_back_when_the_time_zone_is_unknown():
    gym = _gym_in_india()
    db = TestingSessionLocal()
    db.query(Workspace).filter(Workspace.id == gym.id).update({"timezone": "Not/AZone"})
    db.commit()
    assert workspace_now(db, gym.id).utcoffset() == timedelta(0)
    db.close()


def test_personal_day_follows_the_phone():
    gym = make_gym()
    base = {"Authorization": f"Bearer {create_access_token(gym.user_ids['USER'], personal_mode=True)}"}
    utc = datetime.now(timezone.utc)
    for offset in (840, -720, 330):  # Kiribati, far west, India
        r = client.post(f"{API}/personal/nutrition/water", json={"amount_ml": 250},
                        headers={**base, "X-UTC-Offset": str(offset)})
        assert r.status_code in (200, 201), r.text
        expected = (utc + timedelta(minutes=offset)).date()
        assert expected.isoformat() in r.text, (offset, r.text[:300])


def test_a_bad_offset_is_ignored():
    gym = make_gym()
    for bad in ("abc", "99999", ""):
        r = client.get(f"{API}/dashboard/metrics", headers={**gym.headers["OWNER"], "X-UTC-Offset": bad})
        assert r.status_code == 200


def test_recent_foods_are_distinct_newest_first_and_private():
    me, other = make_gym(), make_gym()
    log = lambda who, name, kcal, ref: client.post(f"{API}/personal/nutrition/food-logs", headers=who.headers["USER"], json={
        "meal_slot": "breakfast", "food_name": name, "quantity": 2, "unit": "serving", "calories": kcal,
        "protein_g": 4, "carbs_g": 20, "fat_g": 2, "client_ref": ref})
    for i, (name, kcal) in enumerate([("Idli", 120), ("Dosa", 168), ("idli", 130)]):
        assert log(me, name, kcal, f"r-{me.id[:6]}-{i}").status_code == 201
    assert log(other, "Biryani", 500, f"r-{other.id[:6]}").status_code == 201
    r = client.get(f"{API}/personal/nutrition/recent-foods", headers=me.headers["USER"])
    assert r.status_code == 200, r.text
    assert [(f["food_name"], f["calories"]) for f in r.json()] == [("idli", 130), ("Dosa", 168)]
