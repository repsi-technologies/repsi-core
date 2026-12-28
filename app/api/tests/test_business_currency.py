"""Each business charges, writes and stores phone numbers the way its own country does, and the owner's home screen."""
from datetime import datetime, timedelta, timezone

import pytest
from fastapi.testclient import TestClient

from app.core.currency import currency_for_country
from app.main import app
from app.models.attendance import Attendance
from app.models.member import Membership, MemberStatus
from app.models.user import Workspace
from tests.conftest import TestingSessionLocal
from tests.factories import make_gym
from tests.test_solo_trainers import _account

client = TestClient(app)
API = "/api/v1"


def _studio_in(country: str, currency: str):
    gym = make_gym("Abroad Studio")
    with TestingSessionLocal() as db:
        db.query(Workspace).filter(Workspace.id == gym.id).update({"country_code": country, "currency": currency})
        db.commit()
    return gym


@pytest.mark.parametrize("country,currency", [("IN", "INR"), ("US", "USD"), ("GB", "GBP"), ("DE", "EUR"), ("AE", "AED"),
                                              ("BR", "USD"), (None, "INR")])
def test_a_new_business_starts_with_its_countrys_currency(country, currency):
    assert currency_for_country(country) == currency


def test_the_session_carries_the_currency_of_the_business():
    gym = _studio_in("GB", "GBP")
    for role in ("OWNER", "TRAINER", "USER"):
        assert client.get(f"{API}/auth/me", headers=gym.headers[role]).json()["currency"] == "GBP"
    alone = _account("independent")
    assert client.get(f"{API}/auth/me", headers=alone["headers"]).json()["currency"] is None


def test_a_trainer_abroad_gets_their_own_currency():
    a = _account("trainer")
    r = client.post(f"{API}/onboarding/coaching", headers=a["headers"],
                    json={"phone": "+442079460018", "phone_country": "GB", "specialization": "Strength"})
    assert r.status_code == 200, r.text
    with TestingSessionLocal() as db:
        assert db.get(Workspace, r.json()["workspace_id"]).currency == "GBP"


def test_upi_amount_is_only_filled_in_for_rupees():
    gym = _studio_in("GB", "GBP")
    client.put(f"{API}/payments/settings", headers=gym.headers["OWNER"], json={"upi_enabled": True, "upi_id": "gym@okaxis"})
    info = client.get(f"{API}/payments/instructions", headers=gym.headers["USER"]).json()
    assert info["amount_due"] == 1500.0
    assert "am=" not in (info["upi"] or {}).get("payment_uri", "")


def test_a_number_without_a_dial_code_belongs_to_the_country_of_the_business():
    gym = _studio_in("GB", "GBP")
    def add(name, phone):
        return client.post(f"{API}/members", headers=gym.headers["OWNER"],
                           json={"first_name": name, "last_name": "North", "phone": phone})

    first = add("Ola", "020 7946 0018")
    assert first.status_code in (200, 201), first.text
    assert add("Someone", "+44 20 7946 0018").status_code in (400, 409)  # the same person, written in full


def test_home_shows_todays_hours_and_plans_ending_this_week():
    gym, other = make_gym("Hours Studio"), make_gym("Other Studio")
    midnight = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0, tzinfo=None)
    today = midnight.date()
    with TestingSessionLocal() as db:
        for at in (midnight, midnight + timedelta(minutes=5), midnight - timedelta(minutes=5)):  # the last was yesterday
            db.add(Attendance(workspace_id=gym.id, member_id=gym.member_id, check_in_time=at, check_out_time=at))
        db.add(Attendance(workspace_id=other.id, member_id=other.member_id, check_in_time=midnight, check_out_time=midnight))
        db.query(Membership).filter(Membership.workspace_id.in_([gym.id, other.id])).update({"end_date": today + timedelta(days=3)})
        db.commit()
    m = client.get(f"{API}/dashboard/metrics", headers=gym.headers["OWNER"]).json()
    assert m["checkins_by_hour"] == [{"label": "0", "value": 2}]
    assert [p["member_id"] for p in m["plans_ending"]] == [gym.member_id]

    # Renewed already: nothing to remind them of.
    with TestingSessionLocal() as db:
        old = db.query(Membership).filter_by(workspace_id=gym.id, member_id=gym.member_id).first()
        db.add(Membership(workspace_id=gym.id, member_id=gym.member_id, plan_id=old.plan_id, status=MemberStatus.ACTIVE, price_paid=1500,
                          start_date=today + timedelta(days=4), end_date=today + timedelta(days=34)))
        db.commit()
    assert client.get(f"{API}/dashboard/metrics", headers=gym.headers["OWNER"]).json()["plans_ending"] == []
