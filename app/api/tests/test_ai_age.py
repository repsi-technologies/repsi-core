"""AI is for people aged 18 and over: nothing reaches an AI service until Repsi knows the person is an adult."""
import base64
from datetime import date, timedelta

import httpx
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, inspect, text

from app.core.security import create_access_token
from app.main import app
from app.models.ai import AiUsageLog
from app.models.member import Member
from app.models.personal import PersonalFitnessProfile
from app.models.user import User
from app.services import ai_age
from tests.conftest import TestingSessionLocal
from tests.test_ai import COACH_REPLY, _solo, gemini, gym, roomy  # noqa: F401  (fixtures)

client = TestClient(app)
API = "/api/v1/ai"
QUESTION = {"mode": "general", "question": "How do I stop my lower back rounding in a deadlift?"}


def _months_ago(months: int) -> dict:
    """The birth month that is `months` before this one, as the app sends it."""
    today = date.today()
    n = today.year * 12 + (today.month - 1) - months
    return {"year": n // 12, "month": n % 12 + 1}


ADULT, MINOR = _months_ago(30 * 12), _months_ago(15 * 12)


def _ask(headers):
    r = client.post(f"{API}/coach/ask", headers=headers, json=QUESTION)
    assert r.status_code == 200, r.text
    return r.json()


def _user_id(headers) -> str:
    return client.get("/api/v1/auth/me", headers=headers).json()["id"]


def test_nothing_is_sent_until_the_birth_month_is_known(gemini, roomy):  # noqa: F811
    fake = gemini(reply=COACH_REPLY)
    me = _solo("age-unknown")
    assert client.get(f"{API}/status", headers=me).json()["age_status"] == "unknown"
    res = _ask(me)
    assert fake.calls == []
    assert res["source"] == "fallback" and res["answer"] and "birth month" in res["notice"]
    # The skipped call costs the person nothing.
    status = client.get(f"{API}/status", headers=me).json()
    assert status["person_used"] == 0 and all(c["used"] == 0 for c in status["credits"])


def test_an_adult_answers_once_and_ai_works(gemini, roomy):  # noqa: F811
    fake = gemini(reply=COACH_REPLY)
    me = _solo("age-adult")
    r = client.put(f"{API}/age", headers=me, json=ADULT)
    assert r.status_code == 200 and r.json() == {"age_status": "adult"}
    assert _ask(me)["source"] == "ai"
    assert len(fake.calls) == 1


def test_under_18_gets_the_built_in_answer_and_cannot_change_the_birth_month(gemini, roomy):  # noqa: F811
    fake = gemini(reply=COACH_REPLY)
    me = _solo("age-minor")
    assert client.put(f"{API}/age", headers=me, json=MINOR).json() == {"age_status": "minor"}
    assert client.put(f"{API}/age", headers=me, json=ADULT).json() == {"age_status": "minor"}
    res = _ask(me)
    assert fake.calls == [] and res["source"] == "fallback" and "18" in res["notice"]


def test_birthday_month_counts_as_under_18_until_it_is_over(gemini):  # noqa: F811
    for months, expected in ((18 * 12, "minor"), (18 * 12 + 1, "adult")):
        me = _solo(f"age-edge-{months}")
        assert client.put(f"{API}/age", headers=me, json=_months_ago(months)).json() == {"age_status": expected}


@pytest.mark.parametrize("bad", [{"year": 1899, "month": 1}, {"year": 2000, "month": 13}, {"year": 2000}, _months_ago(-1)])
def test_impossible_birth_months_are_refused_and_not_kept(bad):
    me = _solo("age-bad")
    assert client.put(f"{API}/age", headers=me, json=bad).status_code == 422
    assert client.get(f"{API}/status", headers=me).json()["age_status"] == "unknown"


def test_a_cached_ai_answer_is_not_shown_to_someone_under_18(gym, gemini, roomy):  # noqa: F811
    fake = gemini(reply={"answer": "Open Payments to record it.", "paths": ["/payments"]})

    def ask(who):
        r = client.post(f"{API}/assistant", headers=gym[who], json={"question": "renew or payment first? my number is +91 98765 43210"})
        return r.json()["source"]

    client.put(f"{API}/age", headers=gym["owner"], json=ADULT)
    client.put(f"{API}/age", headers=gym["staff"], json=MINOR)
    assert ask("owner") in ("ai", "cached") and ask("owner") == "cached"  # the owner and staff share this cached answer
    assert ask("staff") == "fallback"
    assert len(fake.calls) <= 1


def test_the_gyms_date_of_birth_is_used(gym, gemini, roomy):  # noqa: F811
    def set_dob(value):
        with TestingSessionLocal() as db:
            db.get(Member, gym["mia_id"]).date_of_birth = value
            db.commit()

    today = date.today()
    fake = gemini(reply=COACH_REPLY)
    set_dob(today - timedelta(days=30 * 365))
    assert client.get(f"{API}/status", headers=gym["member"]).json()["age_status"] == "adult"
    # A record that says under 18 wins over the person's own answer.
    client.put(f"{API}/age", headers=gym["member"], json=ADULT)
    set_dob(today - timedelta(days=16 * 365))
    assert client.get(f"{API}/status", headers=gym["member"]).json()["age_status"] == "minor"
    _ask(gym["member"])
    assert fake.calls == []


def test_a_profile_age_under_18_blocks_ai_but_an_adult_one_still_asks():
    me = _solo("age-profile")
    uid = _user_id(me)
    for age, expected in ((16, "minor"), (30, "unknown")):
        with TestingSessionLocal() as db:
            row = db.query(PersonalFitnessProfile).filter_by(user_id=uid).first()
            if row is None:
                row = PersonalFitnessProfile(user_id=uid)
                db.add(row)
            row.age = age
            db.commit()
        assert client.get(f"{API}/status", headers=me).json()["age_status"] == expected


def test_photos_are_not_sent_for_someone_under_18(gym, gemini, roomy):  # noqa: F811
    fake = gemini(reply={"items": [{"name": "Idli", "grams": 100, "confidence": "high"}]})
    client.put(f"{API}/age", headers=gym["member"], json=MINOR)
    png = b"\x89PNG\r\n\x1a\n" + b"0" * 300
    r = client.post(f"{API}/food-photo", headers=gym["member"], json={"image_base64": base64.b64encode(png).decode(), "mime_type": "image/png"})
    assert r.status_code == 200 and r.json()["items"] == [] and "Search for the dish" in r.json()["notice"]
    r = client.post("/api/v1/payments/submissions/scan", headers=gym["member"], files={"receipt_file": ("p.png", png, "image/png")})
    assert r.status_code == 200 and r.json()["read"] is False and "Type the UTR" in r.json()["notice"]
    assert fake.calls == []


def test_own_ai_key_needs_an_adult_too(monkeypatch):
    calls = []
    monkeypatch.setattr(httpx, "post", lambda *a, **k: calls.append(a))
    body = {"provider": "gemini", "model": "gemini-2.5-flash", "api_key": "AIzaSy-test-secret-9876"}
    unknown, minor, adult = _solo("key-unknown"), _solo("key-minor"), _solo("key-adult")
    client.put(f"{API}/age", headers=minor, json=MINOR)
    client.put(f"{API}/age", headers=adult, json=ADULT)
    for me in (unknown, minor):
        assert client.put(f"{API}/connection", headers=me, json=body).status_code == 403
    assert client.put(f"{API}/connection", headers=adult, json=body).status_code == 200
    # A key saved earlier stops being used, and stays removable, if the person turns out to be under 18.
    with TestingSessionLocal() as db:
        db.add(PersonalFitnessProfile(user_id=_user_id(adult), age=15))
        db.commit()
    assert _ask(adult)["source"] == "fallback"
    assert client.post(f"{API}/connection/test", headers=adult).status_code == 403
    assert client.delete(f"{API}/connection", headers=adult).status_code == 200
    assert calls == []


def test_age_needs_sign_in_and_only_changes_your_own():
    assert client.put(f"{API}/age", json=ADULT).status_code == 401
    a, b = _solo("age-a"), _solo("age-b")
    client.put(f"{API}/age", headers=a, json={**ADULT, "user_id": _user_id(b)})
    assert client.get(f"{API}/status", headers=b).json()["age_status"] == "unknown"


def test_deleting_the_account_erases_the_birth_month():
    me = _solo("age-delete")
    uid = _user_id(me)
    client.put(f"{API}/age", headers=me, json=ADULT)
    r = client.request("DELETE", "/api/v1/auth/me", headers=me, json={"password": "Password123!", "confirm": "DELETE"})
    assert r.status_code == 200, r.text
    with TestingSessionLocal() as db:
        assert db.get(User, uid).birth_month is None


def test_support_can_clear_a_wrong_answer(monkeypatch):
    from scripts import clear_birth_month

    me = _solo("age-clear")
    email = client.get("/api/v1/auth/me", headers=me).json()["email"]
    client.put(f"{API}/age", headers=me, json=MINOR)
    monkeypatch.setattr(clear_birth_month, "SessionLocal", TestingSessionLocal)
    assert clear_birth_month.main(["clear_birth_month", email]) == 0
    assert client.get(f"{API}/status", headers=me).json()["age_status"] == "unknown"
    assert clear_birth_month.main(["clear_birth_month", "nobody@example.com"]) == 1


def test_an_unknown_caller_is_never_treated_as_an_adult():
    with TestingSessionLocal() as db:
        assert ai_age.age_status(db, None) == "unknown"
        assert ai_age.age_status(db, "no-such-user") == "unknown"


def test_existing_databases_get_the_column():
    from app.core.migrations import add_birth_month_column

    engine = create_engine("sqlite://")
    with engine.begin() as conn:
        conn.execute(text("CREATE TABLE users (id VARCHAR(64) PRIMARY KEY)"))
        for _ in range(2):  # safe to run again
            add_birth_month_column(conn, inspect(conn))
        assert "birth_month" in {c["name"] for c in inspect(conn).get_columns("users")}


def test_skipped_calls_are_logged_without_personal_data(gemini, roomy):  # noqa: F811
    gemini(reply=COACH_REPLY)
    me = _solo("age-log")
    _ask(me)
    with TestingSessionLocal() as db:
        row = db.query(AiUsageLog).filter_by(user_id=_user_id(me)).one()
        assert row.status == "age_unknown" and row.error is None and row.model is None


def test_owner_insights_need_an_adult_owner(gym, gemini, roomy):  # noqa: F811
    fake = gemini(reply={"summary": "Collections are steady this month.", "highlights": [], "actions": []})
    assert client.get(f"{API}/insights", headers=gym["owner"]).json()["source"] == "fallback"
    client.put(f"{API}/age", headers=gym["owner"], json=ADULT)
    assert client.get(f"{API}/insights", headers=gym["owner"]).json()["source"] == "ai"
    assert len(fake.calls) == 1


def test_platform_admins_can_answer_without_a_gym():
    with TestingSessionLocal() as db:
        admin = User(email="age-admin@example.com", full_name="Admin", hashed_password="x", is_superadmin=True, is_active=True)
        db.add(admin)
        db.commit()
        h = {"Authorization": f"Bearer {create_access_token(admin.id, None, 'SUPER_ADMIN')}"}
    assert client.put(f"{API}/age", headers=h, json=ADULT).json() == {"age_status": "adult"}
