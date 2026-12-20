"""Pick-your-own plans: the Basic plan plus extras, priced and enforced on the server."""
import json
from datetime import datetime, timedelta, timezone
from pathlib import Path

import httpx
import pytest

from app.core import saas_catalog as cat
from app.core.config import settings
from app.models.saas import SaasAudit, SaasOrder, SaasPlan
from app.services import payment_providers, saas_billing, saas_payments
from app.services.payment_providers import CashfreeProvider
from app.services.saas_billing import as_utc, entitlements_for, lifecycle_tick, sync_catalog
from tests.conftest import TestingSessionLocal
from tests.factories import auth  # noqa: F401  (same import path as the other billing tests)
from tests.test_saas_payments import SECRET, FakeCashfree, _gym, _set, _sub, client

UTC = timezone.utc
API = "/api/v1/saas-billing"


@pytest.fixture
def cf(monkeypatch):
    """Like test_saas_payments.cf, but with the catalogue exactly as it ships."""
    fake = FakeCashfree()
    payment_providers.set_provider_for_tests(CashfreeProvider(
        "test-app-id", SECRET, "TEST", settings.CASHFREE_API_VERSION,
        client=httpx.Client(transport=httpx.MockTransport(fake))))
    monkeypatch.setattr(settings, "SAAS_BILLING_ENABLED", True)
    monkeypatch.setattr(saas_payments, "alert", lambda s, b: None)
    with TestingSessionLocal() as db:
        sync_catalog(db)
    yield fake
    payment_providers.set_provider_for_tests(None)


_n = iter(range(10_000))


def _buy(gym, addons, cycle="monthly", plan="flex", key=None, role="OWNER"):
    return client.post(f"{API}/orders", headers=gym.headers[role], json={
        "plan_code": plan, "billing_cycle": cycle, "addons": addons, "idempotency_key": key or f"flex-test-{next(_n)}"})


def _quote(gym, addons, cycle="monthly", plan="flex"):
    return client.post(f"{API}/quote", headers=gym.headers["OWNER"],
                       json={"plan_code": plan, "billing_cycle": cycle, "addons": addons})


def _paid(cf, gym, addons, **kw):
    res = _buy(gym, addons, **kw)
    assert res.status_code == 201, res.text
    ref = res.json()["order_ref"]
    cf.pay(ref)
    done = client.get(f"{API}/orders/{ref}", headers=gym.headers["OWNER"]).json()
    assert done["status"] == "paid"
    return done


def _schedule(gym, addons, cycle="monthly", plan="flex"):
    return client.post(f"{API}/subscription/downgrade", headers=gym.headers["OWNER"],
                       json={"plan_code": plan, "billing_cycle": cycle, "addons": addons})


def _ents(gym):
    with TestingSessionLocal() as db:
        return entitlements_for(db, _sub(db, gym))


# --- catalogue -----------------------------------------------------------------------------------

def test_only_the_basic_plan_is_sold(cf):
    assert [p["code"] for p in client.get(f"{API}/plans").json()] == ["flex"]
    body = client.get(f"{API}/catalog").json()
    assert body["base"]["name"] == "Basic" and body["base"]["prices"]["monthly"] == 29900
    assert {a["code"]: a["prices"]["monthly"] for a in body["addons"]}["crm"] == 19900


@pytest.mark.parametrize("cycle,basic,crm", [("monthly", 29900, 19900), ("quarterly", 80700, 53700),
                                             ("half_yearly", 134400, 89400), ("annual", 232800, 154800)])
def test_longer_billing_keeps_the_published_discounts(cycle, basic, crm):
    assert cat.cycle_amount(29900, cycle) == basic
    assert cat.cycle_amount(19900, cycle) == crm


def test_every_addon_feature_is_a_known_feature():
    for code, addon in cat.ADDONS.items():
        assert addon.get("features") or addon.get("limits"), code
        assert set(addon.get("features", ())) <= set(cat.FEATURE_PLANS), code
        assert set(addon.get("limits", {})) <= set(cat.LIMITS["flex"]), code
        # Nobody pays for something Basic already includes.
        assert not any("flex" in cat.FEATURE_PLANS[f] for f in addon.get("features", ())), code


def test_website_price_list_matches_the_server():
    path = Path(__file__).resolve().parents[2] / "web" / "lib" / "flex-catalog.json"
    assert json.loads(path.read_text(encoding="utf-8")) == json.loads(json.dumps(cat.flex_catalog())), \
        "Run: python -m scripts.export_flex_catalog"


# --- buying --------------------------------------------------------------------------------------

def test_order_total_is_basic_plus_chosen_extras(cf):
    gym = _gym()
    res = _buy(gym, {"members_50": 2, "crm": 1, "diet": 1})
    assert res.status_code == 201, res.text
    body = res.json()
    assert body["amount_minor"] == 29900 + 2 * 9900 + 19900 + 14900 == 84500
    assert cf.orders[body["order_ref"]]["order_amount"] == 845.0  # what Cashfree is asked to collect
    assert [(i["code"], i["qty"], i["amount_minor"]) for i in body["line_items"]] == [
        ("flex", 1, 29900), ("crm", 1, 19900), ("diet", 1, 14900), ("members_50", 2, 19800)]


def test_paying_turns_on_only_the_chosen_extras(cf):
    gym = _gym()
    done = _paid(cf, gym, {"crm": 1, "members_50": 2})
    assert done["subscription"]["addons"] == {"crm": 1, "members_50": 2}
    ents = _ents(gym)
    assert ents["features"]["sales_crm"] and not ents["features"]["diet_plans"] and not ents["features"]["gym_website"]
    assert ents["limits"]["members"] == 150 and ents["limits"]["trainers"] == 3


def test_amount_in_the_request_is_ignored(cf):
    gym = _gym()
    res = client.post(f"{API}/orders", headers=gym.headers["OWNER"], json={
        "plan_code": "flex", "billing_cycle": "monthly", "addons": {"crm": 1}, "amount_minor": 100,
        "line_items": [], "idempotency_key": "tamper-amount-1"})
    assert res.json()["amount_minor"] == 49800


@pytest.mark.parametrize("addons,code", [
    ({"free_everything": 1}, "UNKNOWN_ADDON"), ({"crm": 2}, "BAD_ADDON_QUANTITY"),
    ({"crm": -1}, "BAD_ADDON_QUANTITY"), ({"members_50": 16}, "BAD_ADDON_QUANTITY")])
def test_bad_choices_are_refused(cf, addons, code):
    res = _buy(_gym(), addons)
    assert res.status_code == 400 and res.json()["detail"]["error_code"] == code
    assert not cf.orders


def test_unlimited_members_replaces_packs(cf):
    gym = _gym()
    res = _buy(gym, {"members_50": 3, "members_unlimited": 1}).json()
    assert res["addons"] == {"members_unlimited": 1} and res["amount_minor"] == 29900 + 149900
    cf.pay(res["order_ref"])
    client.get(f"{API}/orders/{res['order_ref']}", headers=gym.headers["OWNER"])
    assert _ents(gym)["limits"]["members"] == -1


def test_same_key_with_different_extras_conflicts(cf):
    gym = _gym()
    first = _buy(gym, {"crm": 1}, key="same-key-12345").json()
    assert _buy(gym, {"crm": 1}, key="same-key-12345").json()["order_ref"] == first["order_ref"]
    assert _buy(gym, {"diet": 1}, key="same-key-12345").status_code == 409


def test_staff_cannot_buy_extras(cf):
    assert _buy(_gym(), {"crm": 1}, role="TRAINER").status_code == 403


def test_choice_must_cover_current_usage(cf, monkeypatch):
    gym = _gym()
    monkeypatch.setattr("app.services.billing.BillingService.get_workspace_usage",
                        staticmethod(lambda db, ws: {"members": {"current": 120}}))
    assert _quote(gym, {}).json()["over_limits"] == ["members"]
    assert _buy(gym, {}).json()["detail"]["error_code"] == "USAGE_EXCEEDS_PLAN"
    assert _quote(gym, {"members_50": 2}).json()["over_limits"] == []
    assert _buy(gym, {"members_50": 2}).status_code == 201


# --- changing extras mid-period ------------------------------------------------------------------

def _half_used(gym):
    """Put the subscription exactly half way through a 30-day month."""
    now = datetime.now(UTC)
    _set(gym, paid_until=now + timedelta(days=15))


def test_adding_an_extra_charges_only_the_rest_of_the_period(cf):
    gym = _gym()
    _paid(cf, gym, {"diet": 1})
    _half_used(gym)
    with TestingSessionLocal() as db:
        until = as_utc(_sub(db, gym).paid_until)
    q = _quote(gym, {"diet": 1, "crm": 1}).json()
    assert q["action"] == "pay" and q["kind"] == "upgrade"
    assert 9000 <= q["amount_minor"] <= 11000  # about half of 199
    assert q["recurring_minor"] == 29900 + 14900 + 19900
    done = _paid(cf, gym, {"diet": 1, "crm": 1})
    assert done["amount_minor"] == q["amount_minor"]
    with TestingSessionLocal() as db:
        sub = _sub(db, gym)
        assert sub.addons == {"crm": 1, "diet": 1} and as_utc(sub.paid_until) == until


def test_removing_an_extra_waits_for_the_renewal(cf):
    gym = _gym()
    _paid(cf, gym, {"diet": 1, "crm": 1})
    q = _quote(gym, {"crm": 1}).json()
    assert q["action"] == "schedule" and q["amount_minor"] == 0 and q["recurring_minor"] == 49800
    assert _buy(gym, {"crm": 1}).json()["detail"]["error_code"] == "DOWNGRADE_REQUIRES_SCHEDULE"
    view = _schedule(gym, {"crm": 1})
    assert view.status_code == 200 and view.json()["pending_addons"] == {"crm": 1}
    assert _ents(gym)["features"]["diet_plans"]  # still paid for
    with TestingSessionLocal() as db:
        lifecycle_tick(db, as_utc(_sub(db, gym).paid_until) + timedelta(minutes=1))
        sub = _sub(db, gym)
        assert sub.status == "grace" and sub.addons == {"crm": 1} and sub.pending_addons is None
        assert db.query(SaasAudit).filter_by(entity_id=sub.id, action="downgrade_applied").one().meta["from_addons"] == {"crm": 1, "diet": 1}
    assert not _ents(gym)["features"]["diet_plans"]
    assert _quote(gym, {"crm": 1}).json()["amount_minor"] == 49800


def test_scheduled_removal_can_be_undone(cf):
    gym = _gym()
    _paid(cf, gym, {"diet": 1})
    _schedule(gym, {})
    view = client.delete(f"{API}/subscription/downgrade", headers=gym.headers["OWNER"]).json()
    assert view["pending_addons"] is None and view["addons"] == {"diet": 1}


def test_swap_charges_the_new_extra_and_drops_the_old_one_later(cf):
    gym = _gym()
    _paid(cf, gym, {"diet": 1})
    done = _paid(cf, gym, {"crm": 1})
    assert done["kind"] == "upgrade"
    sub = done["subscription"]
    assert sub["addons"] == {"crm": 1, "diet": 1} and sub["pending_addons"] == {"crm": 1}


def test_two_open_checkouts_never_drop_a_paid_extra(cf):
    gym = _gym()
    _paid(cf, gym, {})
    a, b = _buy(gym, {"crm": 1}).json(), _buy(gym, {"diet": 1}).json()
    for ref in (a["order_ref"], b["order_ref"]):
        cf.pay(ref)
        client.get(f"{API}/orders/{ref}", headers=gym.headers["OWNER"])
    with TestingSessionLocal() as db:
        assert _sub(db, gym).addons == {"crm": 1, "diet": 1}


def test_renewing_early_extends_the_same_extras(cf):
    gym = _gym()
    _paid(cf, gym, {"crm": 1})
    done = _paid(cf, gym, {"crm": 1})
    assert done["kind"] == "renewal" and done["amount_minor"] == 49800
    with TestingSessionLocal() as db:
        assert (as_utc(_sub(db, gym).paid_until) - datetime.now(UTC)).days >= 57


def test_founder_price_covers_basic_and_extras_are_added(cf):
    gym = _gym()
    _paid(cf, gym, {})
    _set(gym, price_override_minor=9900, price_override_currency="INR")
    done = _paid(cf, gym, {"crm": 1})
    assert done["kind"] == "upgrade"
    with TestingSessionLocal() as db:
        assert _sub(db, gym).price_override_minor == 9900  # adding an extra keeps the locked price
    assert _quote(gym, {"crm": 1}).json()["amount_minor"] == 9900 + 19900


# --- old packages --------------------------------------------------------------------------------

def test_packages_are_not_sold_to_new_gyms(cf):
    gym = _gym()
    res = _buy(gym, {}, plan="growth")  # trials run on Growth: that is not the same as paying for it
    assert res.status_code == 409 and res.json()["detail"]["error_code"] == "PLAN_RETIRED"


def _on_growth(gym):
    with TestingSessionLocal() as db:
        growth = db.query(SaasPlan).filter_by(code="growth").one().id
    _set(gym, plan_id=growth, status="active", billing_cycle="monthly", paid_until=datetime.now(UTC) + timedelta(days=10))


def test_a_gym_on_a_package_keeps_renewing_it_at_the_same_price(cf):
    gym = _gym()
    _on_growth(gym)
    done = _paid(cf, gym, {}, plan="growth")
    assert done["kind"] == "renewal" and done["amount_minor"] == 99900
    assert _ents(gym)["features"]["sales_crm"] and _ents(gym)["features"]["gym_website"]
    assert _buy(gym, {}, plan="pro").json()["detail"]["error_code"] == "PLAN_RETIRED"


def test_a_gym_on_a_package_can_move_to_basic_at_renewal(cf):
    gym = _gym()
    _on_growth(gym)
    assert _quote(gym, {"crm": 1}).json()["action"] == "schedule"
    assert _schedule(gym, {"crm": 1}).status_code == 200
    with TestingSessionLocal() as db:
        lifecycle_tick(db, datetime.now(UTC) + timedelta(days=11))
        assert db.get(SaasPlan, _sub(db, gym).plan_id).code == "flex"
    assert _ents(gym)["features"]["sales_crm"] and not _ents(gym)["features"]["diet_plans"]


# --- enforcement ---------------------------------------------------------------------------------

LEAD = {"first_name": "Asha", "phone": "+919800000001"}


def test_crm_needs_its_extra_but_reading_always_works(cf):
    gym = _gym()
    _paid(cf, gym, {})
    h = gym.headers["OWNER"]
    res = client.post("/api/v1/crm/leads", json=LEAD, headers=h)
    assert res.status_code == 403 and res.json()["detail"]["message"] == "CRM and leads isn't part of your gym's current plan."
    assert client.get("/api/v1/crm/leads", headers=h).status_code == 200
    _paid(cf, gym, {"crm": 1})
    assert client.post("/api/v1/crm/leads", json=LEAD, headers=h).status_code == 201


def test_trial_includes_every_extra(cf):
    gym = _gym()
    assert client.post("/api/v1/crm/leads", json=LEAD, headers=gym.headers["OWNER"]).status_code == 201
    with TestingSessionLocal() as db:
        ents = entitlements_for(db, saas_billing.get_or_create_subscription(db, gym.id))
    assert all(ents["features"][f] for c, a in cat.ADDONS.items() if c not in ("branch", "website")
               for f in a.get("features", ()))
    assert ents["features"]["gym_website"]


def test_nothing_is_locked_while_online_billing_is_off():
    assert settings.SAAS_BILLING_ENABLED is False
    gym = _gym()
    assert client.post("/api/v1/crm/leads", json=LEAD, headers=gym.headers["OWNER"]).status_code == 201
    assert client.get(f"{API}/catalog").status_code == 404


def test_invoice_lists_what_was_bought(cf):
    gym = _gym()
    _paid(cf, gym, {"crm": 1})
    inv = client.get(f"{API}/invoices", headers=gym.headers["OWNER"]).json()[0]
    assert [i["name"] for i in inv["line_items"]] == ["Basic plan", "CRM and leads"]
    assert sum(i["amount_minor"] for i in inv["line_items"]) == inv["amount_minor"]
    pdf = client.get(f"{API}/invoices/{inv['id']}/pdf", headers=gym.headers["OWNER"])
    assert pdf.status_code == 200 and pdf.content.startswith(b"%PDF")


def test_orders_keep_the_price_paid(cf, monkeypatch):
    gym = _gym()
    done = _paid(cf, gym, {"crm": 1})
    monkeypatch.setitem(cat.ADDONS["crm"], "monthly", 99900)
    with TestingSessionLocal() as db:
        order = db.query(SaasOrder).filter_by(order_ref=done["order_ref"]).one()
        assert order.amount_minor == 49800 and order.line_items[1]["amount_minor"] == 19900
