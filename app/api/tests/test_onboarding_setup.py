"""
Gym onboarding extras: contact verification flags, chosen features, trainer headcount,
membership plans and payment details collected before launch.
"""
import io

from tests.test_identity_onboarding import API, HOURS, auth, business_payload, client, phone_signup, unique_phone

PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64


def _start_gym() -> tuple[dict, str]:
    account = phone_signup()
    r = client.put(
        f"{API}/onboarding/business",
        json=business_payload(phone=unique_phone()),
        headers=auth(account["access_token"]),
    )
    assert r.status_code == 200, r.text
    return account, r.json()["session"]["access_token"]


def test_state_reports_verified_contacts():
    account, token = _start_gym()
    user = client.get(f"{API}/onboarding/state", headers=auth(token)).json()["user"]
    assert user["phone_verified"] is True
    assert user["email_verified"] is True


def test_setup_choices_saved_and_shown_in_profile():
    _, token = _start_gym()
    r = client.put(
        f"{API}/onboarding/setup",
        json={"managed_features": ["members", "payments", "whatsapp", "payments"], "trainers_needed": 3},
        headers=auth(token),
    )
    assert r.status_code == 200, r.text
    profile = r.json()["profile"]
    assert profile["managed_features"] == ["members", "payments", "whatsapp"]
    assert profile["trainers_needed"] == 3

    r = client.put(f"{API}/onboarding/setup", json={"managed_features": [], "trainers_needed": 0}, headers=auth(token))
    assert r.status_code == 200
    assert r.json()["profile"]["trainers_needed"] == 0


def test_setup_rejects_unknown_feature_and_negative_trainers():
    _, token = _start_gym()
    r = client.put(f"{API}/onboarding/setup", json={"managed_features": ["teleport"], "trainers_needed": 1}, headers=auth(token))
    assert r.status_code == 422
    r = client.put(f"{API}/onboarding/setup", json={"managed_features": [], "trainers_needed": -1}, headers=auth(token))
    assert r.status_code == 422


def test_setup_requires_a_gym_being_set_up():
    account = phone_signup()
    r = client.put(
        f"{API}/onboarding/setup",
        json={"managed_features": ["members"], "trainers_needed": 0},
        headers=auth(account["access_token"]),
    )
    assert r.status_code == 409


def test_plans_and_payment_details_during_onboarding_then_launch():
    _, token = _start_gym()
    for name, months, price in (("Monthly", 1, 1000), ("Quarterly", 3, 2700), ("Yearly", 12, 9000)):
        r = client.post(
            f"{API}/memberships/plans",
            json={"name": name, "duration_months": months, "price": price},
            headers=auth(token),
        )
        assert r.status_code == 201, r.text
    plans = client.get(f"{API}/memberships/plans", headers=auth(token)).json()
    assert {p["name"] for p in plans} >= {"Monthly", "Quarterly", "Yearly"}

    r = client.put(
        f"{API}/payments/settings",
        json={
            "upi_enabled": True, "upi_id": "irontemple@okaxis", "upi_name": "Iron Temple",
            "phone_enabled": True, "phone_number": "9845012345",
            "bank_enabled": True, "bank_account_name": "Iron Temple", "bank_name": "SBI",
            "bank_account_number": "123456789012", "bank_ifsc": "SBIN0001234",
        },
        headers=auth(token),
    )
    assert r.status_code == 200, r.text
    r = client.post(
        f"{API}/payments/settings/qr-code",
        files={"file": ("qr.png", io.BytesIO(PNG), "image/png")},
        headers=auth(token),
    )
    assert r.status_code in (200, 201), r.text

    client.put(
        f"{API}/onboarding/preferences",
        json={"timezone": "Asia/Kolkata", "currency": "INR", "locale": "en-IN", "opening_hours": HOURS},
        headers=auth(token),
    )
    assert client.post(f"{API}/onboarding/advance", json={"step": "branches"}, headers=auth(token)).status_code == 200
    assert client.post(f"{API}/onboarding/advance", json={"step": "team"}, headers=auth(token)).status_code == 200
    r = client.post(f"{API}/onboarding/complete", json={}, headers=auth(token))
    assert r.status_code == 200, r.text
    after = r.json()["session"]["access_token"]

    settings = client.get(f"{API}/payments/settings", headers=auth(after)).json()
    assert settings["upi_id"] == "irontemple@okaxis"
    assert settings["bank_ifsc"] == "SBIN0001234"

    r = client.put(
        f"{API}/organization/setup",
        json={"managed_features": ["members", "shop"], "trainers_needed": 2},
        headers=auth(after),
    )
    assert r.status_code == 200, r.text
    assert r.json()["managed_features"] == ["members", "shop"]
