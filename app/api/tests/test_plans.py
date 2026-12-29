"""Basic, Growth and Pro: priced, sold and enforced on the server. Also the retired pick-your-own plan, which
gyms already paying for it keep renewing."""
import json
from datetime import datetime, timedelta, timezone
from pathlib import Path

import httpx
import pytest

from app.core import saas_catalog as cat
from app.core.config import settings
from app.models.saas import SaasAudit, SaasOrder, SaasPlan
from app.models.user import UserRole, WorkspaceMember
from app.services import payment_providers, saas_billing, saas_payments
from app.services.payment_providers import CashfreeProvider
from app.services.saas_billing import as_utc, entitlements_for, lifecycle_tick, sync_catalog
from tests.conftest import TestingSessionLocal
from tests.factories import auth  # noqa: F401  (same import path as the other billing tests)
from tests.test_saas_payments import SECRET, FakeCashfree, _set, _sub, client
from tests.test_saas_payments import _gym as _full_gym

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


def _gym(phone="+919812345678"):
    """The factory gym with two staff sign-ins instead of three, so it fits Basic."""
    gym = _full_gym(phone)
    with TestingSessionLocal() as db:
        db.query(WorkspaceMember).filter_by(workspace_id=gym.id, role=UserRole.MANAGER).update({"is_active": False})
        db.commit()
    return gym


def _buy(gym, plan, branches=0, cycle="monthly", key=None, role="OWNER", addons=None, **extra):
    return client.post(f"{API}/orders", headers=gym.headers[role], json={
        "plan_code": plan, "billing_cycle": cycle, "addons": addons or ({"branch": branches} if branches else {}),
        "idempotency_key": key or f"plan-test-{next(_n)}", **extra})


def _quote(gym, plan, branches=0, cycle="monthly", addons=None):
    return client.post(f"{API}/quote", headers=gym.headers["OWNER"], json={
        "plan_code": plan, "billing_cycle": cycle, "addons": addons or ({"branch": branches} if branches else {})})


def _paid(cf, gym, plan, branches=0, **kw):
    res = _buy(gym, plan, branches, **kw)
    assert res.status_code == 201, res.text
    ref = res.json()["order_ref"]
    cf.pay(ref)
    done = client.get(f"{API}/orders/{ref}", headers=gym.headers["OWNER"]).json()
    assert done["status"] == "paid"
    return done


def _schedule(gym, plan, branches=0, cycle="monthly"):
    return client.post(f"{API}/subscription/downgrade", headers=gym.headers["OWNER"], json={
        "plan_code": plan, "billing_cycle": cycle, "addons": {"branch": branches} if branches else {}})


def _ents(gym):
    with TestingSessionLocal() as db:
        return entitlements_for(db, _sub(db, gym))


def _half_used(gym):
    """Put the subscription exactly half way through a 30-day month."""
    _set(gym, paid_until=datetime.now(UTC) + timedelta(days=15))


def _on(gym, code, addons=None, cycle="monthly", days=15):
    """A gym already paying for a plan, whether or not it is still sold."""
    with TestingSessionLocal() as db:
        plan_id = db.query(SaasPlan).filter_by(code=code).one().id
    _set(gym, plan_id=plan_id, status="active", billing_cycle=cycle, addons=addons,
         paid_until=datetime.now(UTC) + timedelta(days=days))


def _usage(monkeypatch, **used):
    monkeypatch.setattr("app.services.billing.BillingService.get_workspace_usage",
                        staticmethod(lambda db, ws, limits=None: {k: {"current": v} for k, v in used.items()}))


# --- catalogue -----------------------------------------------------------------------------------

def test_three_plans_are_sold(cf):
    assert [(p["code"], p["name"]) for p in client.get(f"{API}/plans").json()] == [
        ("basic_v2", "Basic"), ("growth_v2", "Growth"), ("pro_v2", "Pro")]
    assert client.get(f"{API}/catalog").json() == json.loads(json.dumps(cat.plan_catalog()))


@pytest.mark.parametrize("currency,expected", [
    ("INR", [(299, 2999), (499, 4999), (999, 9999)]), ("USD", [(19, 190), (39, 390), (79, 790)]),
    ("EUR", [(17, 170), (35, 350), (69, 690)]), ("GBP", [(15, 150), (29, 290), (59, 590)])])
def test_published_prices(currency, expected):
    prices = [p["prices"][currency] for p in cat.plan_catalog()["plans"]]
    assert [(p["monthly"] / 100, p["annual"] / 100) for p in prices] == expected


@pytest.mark.parametrize("plan,extra,monthly,annual", [
    ("growth_v2", 1, 34900, 349900), ("growth_v2", 4, 139600, 1399600), ("growth_v2", 9, 264100, 2649100),
    ("pro_v2", 2, 139800, 1399800), ("pro_v2", 5, 329500, 3299500)])
def test_branch_price_steps_down_after_the_fifth_branch(plan, extra, monthly, annual):
    assert cat.branch_total(plan, "INR", "monthly", extra) == monthly
    assert cat.branch_total(plan, "INR", "annual", extra) == annual


def test_every_plan_has_every_feature(cf):
    for plan in client.get(f"{API}/plans").json():
        off = {k for k, on in plan["features"].items() if not on}
        assert off == {"whatsapp_automation", "api_access"}, plan["code"]  # not promised on the price list


def test_website_price_list_matches_the_server():
    path = Path(__file__).resolve().parents[2] / "web" / "lib" / "plan-catalog.json"
    assert json.loads(path.read_text(encoding="utf-8")) == json.loads(json.dumps(cat.plan_catalog())), \
        "Run: python -m scripts.export_plan_catalog"


# --- buying --------------------------------------------------------------------------------------

def test_order_total_is_the_plan_plus_its_extra_branches(cf):
    gym = _gym()
    body = _buy(gym, "growth_v2", 6).json()
    assert body["amount_minor"] == 49900 + 4 * 34900 + 2 * 24900 == 239300
    assert cf.orders[body["order_ref"]]["order_amount"] == 2393.0  # what Cashfree is asked to collect
    assert [(i["code"], i["qty"], i["amount_minor"]) for i in body["line_items"]] == [
        ("growth_v2", 1, 49900), ("branch", 6, 189400)]


def test_sizes_are_per_branch(cf):
    gym = _gym()
    _paid(cf, gym, "growth_v2", 2, cycle="annual")
    assert _ents(gym)["limits"] == {"members": -1, "trainers": 30, "staff": 30, "branches": 3}
    other = _gym("+919812345679")
    _paid(cf, other, "pro_v2", 1)
    assert _ents(other)["limits"] == {"members": -1, "trainers": -1, "staff": -1, "branches": 2}


def test_amount_in_the_request_is_ignored(cf):
    res = _buy(_gym(), "basic_v2", amount_minor=100, line_items=[])
    assert res.json()["amount_minor"] == 29900 + 49900  # the plan and the one-time setup


@pytest.mark.parametrize("plan,addons,code", [
    ("growth_v2", {"free_everything": 1}, "UNKNOWN_ADDON"), ("growth_v2", {"members_50": 1}, "UNKNOWN_ADDON"),
    ("growth_v2", {"branch": -1}, "BAD_ADDON_QUANTITY"), ("growth_v2", {"branch": 200}, "BAD_ADDON_QUANTITY"),
    ("basic_v2", {"branch": 1}, "ONE_BRANCH_ONLY")])
def test_bad_choices_are_refused(cf, plan, addons, code):
    res = _buy(_gym(), plan, addons=addons)
    assert res.status_code == 400 and res.json()["detail"]["error_code"] == code
    assert not cf.orders


def test_other_currencies_are_shown_but_not_charged(cf):
    res = _buy(_gym(), "growth_v2", currency="USD")
    assert res.status_code == 400 and res.json()["detail"]["error_code"] == "PRICE_UNAVAILABLE"
    assert not cf.orders


def test_same_key_with_a_different_choice_conflicts(cf):
    gym = _gym()
    first = _buy(gym, "growth_v2", 1, key="same-key-12345").json()
    assert _buy(gym, "growth_v2", 1, key="same-key-12345").json()["order_ref"] == first["order_ref"]
    assert _buy(gym, "growth_v2", 2, key="same-key-12345").status_code == 409


def test_staff_cannot_buy(cf):
    assert _buy(_gym(), "basic_v2", role="TRAINER").status_code == 403


def test_plan_must_cover_current_usage(cf, monkeypatch):
    gym = _gym()
    _usage(monkeypatch, members=120)
    assert _quote(gym, "basic_v2").json()["over_limits"] == ["members"]
    assert _buy(gym, "basic_v2").json()["detail"]["error_code"] == "USAGE_EXCEEDS_PLAN"
    assert _quote(gym, "growth_v2").json()["over_limits"] == []
    assert _buy(gym, "growth_v2").status_code == 201


def test_growth_has_any_number_of_members_but_ten_trainers(cf, monkeypatch):
    gym = _gym()
    _usage(monkeypatch, members=25_000, trainers=10, staff=10)
    assert _quote(gym, "growth_v2").json()["over_limits"] == []
    _usage(monkeypatch, members=25_000, trainers=11, staff=10)
    assert _quote(gym, "growth_v2").json()["over_limits"] == ["trainers"]
    assert _quote(gym, "growth_v2", 1).json()["over_limits"] == []  # a second branch brings ten more
    assert _quote(gym, "pro_v2").json()["over_limits"] == []


# --- one-time setup on Basic ---------------------------------------------------------------------

SETUP = ("setup", 1, 49900)


def _lines(q):
    return [(i["code"], i["qty"], i["amount_minor"]) for i in q["line_items"]]


@pytest.mark.parametrize("cycle,price", [("monthly", 29900), ("annual", 299900)])
def test_the_first_basic_payment_includes_setup_once(cf, cycle, price):
    gym = _gym()
    q = _quote(gym, "basic_v2", cycle=cycle).json()
    assert _lines(q) == [("basic_v2", 1, price), SETUP]
    assert q["amount_minor"] == price + 49900 and q["recurring_minor"] == price
    done = _paid(cf, gym, "basic_v2", cycle=cycle)
    assert done["amount_minor"] == price + 49900 and not done["needs_review"]
    assert cf.orders[done["order_ref"]]["order_amount"] == (price + 49900) / 100  # what Cashfree collects
    inv = client.get(f"{API}/invoices", headers=gym.headers["OWNER"]).json()[0]
    assert [i["name"] for i in inv["line_items"]] == ["Basic plan", "One-time setup"]
    # Never again: not when renewing early, and not when coming back after the plan ran out.
    assert _lines(_quote(gym, "basic_v2", cycle=cycle).json()) == [("basic_v2", 1, price)]
    _set(gym, status="read_only", paid_until=datetime.now(UTC) - timedelta(days=30))
    back = _quote(gym, "basic_v2", cycle=cycle).json()
    assert back["kind"] == "new" and _lines(back) == [("basic_v2", 1, price)]


def test_an_unpaid_order_does_not_use_up_setup(cf):
    gym = _gym()
    assert _buy(gym, "basic_v2").status_code == 201  # opened, never paid
    assert SETUP in _lines(_quote(gym, "basic_v2").json())


def test_setup_paid_twice_from_two_open_checkouts_is_flagged(cf):
    gym = _gym()
    first, second = (_buy(gym, "basic_v2").json()["order_ref"] for _ in range(2))
    for ref in (first, second):
        cf.pay(ref)
        client.get(f"{API}/orders/{ref}", headers=gym.headers["OWNER"])
    with TestingSessionLocal() as db:
        flags = {o.order_ref: o.needs_review for o in db.query(SaasOrder).filter(SaasOrder.order_ref.in_([first, second]))}
        assert flags == {first: False, second: True}
        assert db.query(SaasAudit).filter_by(entity="order", action="setup_paid_twice").count() >= 1


@pytest.mark.parametrize("plan,price", [("growth_v2", 49900), ("pro_v2", 99900)])
def test_growth_and_pro_have_free_setup(cf, plan, price):
    gym = _gym()
    assert _lines(_quote(gym, plan).json()) == [(plan, 1, price)]
    _paid(cf, gym, plan)
    _set(gym, status="read_only", paid_until=datetime.now(UTC) - timedelta(days=1))
    assert SETUP not in _lines(_quote(gym, "basic_v2").json())  # already a customer


def test_a_gym_already_on_a_plan_pays_no_setup_for_basic(cf):
    gym = _gym()
    _on(gym, "flex", days=-20)
    _set(gym, status="read_only")
    assert SETUP not in _lines(_quote(gym, "basic_v2").json())


def test_moving_up_from_basic_is_not_charged_or_credited_for_setup(cf):
    gym = _gym()
    _paid(cf, gym, "basic_v2")
    _half_used(gym)
    assert 9600 <= _quote(gym, "growth_v2").json()["amount_minor"] <= 10800  # half of 499 - 299


# --- changing plan mid-period --------------------------------------------------------------------

def test_moving_up_charges_only_the_rest_of_the_period(cf):
    gym = _gym()
    _paid(cf, gym, "basic_v2")
    _half_used(gym)
    q = _quote(gym, "pro_v2").json()
    assert q["action"] == "pay" and q["kind"] == "upgrade" and q["recurring_minor"] == 99900
    assert 33500 <= q["amount_minor"] <= 37600  # half of 999 - 299
    with TestingSessionLocal() as db:
        until = as_utc(_sub(db, gym).paid_until)
    assert _paid(cf, gym, "pro_v2")["amount_minor"] == q["amount_minor"]
    with TestingSessionLocal() as db:
        assert as_utc(_sub(db, gym).paid_until) == until
    assert _ents(gym)["plan_code"] == "pro_v2"


def test_adding_a_branch_charges_only_the_rest_of_the_period(cf):
    gym = _gym()
    _paid(cf, gym, "growth_v2")
    _half_used(gym)
    q = _quote(gym, "growth_v2", 1).json()
    assert q["kind"] == "upgrade" and 16700 <= q["amount_minor"] <= 18800  # half of 349
    assert [(i["code"], i["qty"]) for i in q["line_items"]] == [("branch", 1)]
    _paid(cf, gym, "growth_v2", 1)
    assert _ents(gym)["limits"]["branches"] == 2


def test_moving_down_waits_for_the_renewal(cf):
    gym = _gym()
    _paid(cf, gym, "growth_v2", 2)
    q = _quote(gym, "basic_v2").json()
    assert q["action"] == "schedule" and q["amount_minor"] == 0 and q["recurring_minor"] == 29900
    assert _buy(gym, "basic_v2").json()["detail"]["error_code"] == "DOWNGRADE_REQUIRES_SCHEDULE"
    assert _schedule(gym, "basic_v2").json()["pending_plan_code"] == "basic_v2"
    assert _ents(gym)["limits"]["branches"] == 3  # still paid for
    with TestingSessionLocal() as db:
        lifecycle_tick(db, as_utc(_sub(db, gym).paid_until) + timedelta(minutes=1))
        assert db.query(SaasAudit).filter_by(entity_id=_sub(db, gym).id, action="downgrade_applied").count() == 1
    assert _ents(gym)["plan_code"] == "basic_v2" and _ents(gym)["limits"]["branches"] == 1


def test_dropping_a_branch_waits_and_can_be_undone(cf):
    gym = _gym()
    _paid(cf, gym, "growth_v2", 2)
    assert _schedule(gym, "growth_v2", 1).json()["pending_addons"] == {"branch": 1}
    view = client.delete(f"{API}/subscription/downgrade", headers=gym.headers["OWNER"]).json()
    assert view["pending_addons"] is None and view["addons"] == {"branch": 2}


def test_renewing_early_extends_the_same_plan(cf):
    gym = _gym()
    _paid(cf, gym, "growth_v2", 1)
    done = _paid(cf, gym, "growth_v2", 1)
    assert done["kind"] == "renewal" and done["amount_minor"] == 84800
    with TestingSessionLocal() as db:
        assert (as_utc(_sub(db, gym).paid_until) - datetime.now(UTC)).days >= 57


def test_founder_price_covers_the_plan_and_branches_are_added(cf):
    gym = _gym()
    _paid(cf, gym, "growth_v2")
    _set(gym, price_override_minor=9900, price_override_currency="INR")
    _paid(cf, gym, "growth_v2", 1)
    with TestingSessionLocal() as db:
        assert _sub(db, gym).price_override_minor == 9900  # adding a branch keeps the locked price
    assert _quote(gym, "growth_v2", 1).json()["amount_minor"] == 9900 + 34900


# --- retired plans -------------------------------------------------------------------------------

@pytest.mark.parametrize("plan", ["flex", "growth", "pro", "lite"])
def test_retired_plans_are_not_sold_to_new_gyms(cf, plan):
    res = _buy(_gym(), plan)
    assert res.status_code == 409 and res.json()["detail"]["error_code"] == "PLAN_RETIRED"


def test_a_gym_on_the_old_basic_plan_renews_it_without_paying_for_included_tools(cf):
    gym = _gym()
    _on(gym, "flex", {"crm": 1, "diet": 1, "members_50": 2})
    assert _ents(gym)["limits"]["members"] == 200 and _ents(gym)["features"]["gym_website"]
    q = _quote(gym, "flex", addons={"crm": 1, "diet": 1, "members_50": 2}).json()
    assert q["kind"] == "renewal" and q["amount_minor"] == 29900 + 2 * 9900
    done = _paid(cf, gym, "flex", addons={"members_50": 2})
    assert done["kind"] == "renewal" and not done["needs_review"]
    assert _ents(gym)["features"]["sales_crm"]


def test_a_gym_on_the_old_basic_plan_is_credited_when_it_moves(cf):
    gym = _gym()
    _on(gym, "flex", {"crm": 1})
    assert _quote(gym, "growth_v2").json()["amount_minor"] == 100  # 299 + 199 already paid; the least we can charge
    _set(gym, addons=None)
    assert 9600 <= _quote(gym, "growth_v2").json()["amount_minor"] <= 10800  # half of 499 - 299


def test_a_billing_length_that_is_no_longer_sold_moves_at_the_renewal(cf):
    gym = _gym()
    _on(gym, "flex", cycle="quarterly")
    assert _quote(gym, "growth_v2").json()["action"] == "schedule"
    assert _schedule(gym, "growth_v2").status_code == 200


def test_a_gym_on_a_package_keeps_renewing_it_at_the_same_price(cf):
    gym = _gym()
    _on(gym, "growth")
    done = _paid(cf, gym, "growth")
    assert done["kind"] == "renewal" and done["amount_minor"] == 99900


def test_a_gym_on_a_package_can_move_to_a_plan_at_renewal(cf):
    gym = _gym()
    _on(gym, "growth", days=10)
    assert _quote(gym, "growth_v2").json()["action"] == "schedule"
    assert _schedule(gym, "growth_v2").status_code == 200
    with TestingSessionLocal() as db:
        lifecycle_tick(db, datetime.now(UTC) + timedelta(days=11))
        assert db.get(SaasPlan, _sub(db, gym).plan_id).code == "growth_v2"


# --- enforcement ---------------------------------------------------------------------------------

LEAD = {"first_name": "Asha", "phone": "+919800000001"}


def test_leads_work_on_the_smallest_plan_and_on_the_trial(cf):
    gym = _gym()
    h = gym.headers["OWNER"]
    assert client.post("/api/v1/crm/leads", json=LEAD, headers=h).status_code == 201
    _paid(cf, gym, "basic_v2")
    assert client.post("/api/v1/crm/leads", json={**LEAD, "phone": "+919800000002"}, headers=h).status_code == 201


def test_trial_has_growth_sizes(cf):
    gym = _gym()
    with TestingSessionLocal() as db:
        ents = entitlements_for(db, saas_billing.get_or_create_subscription(db, gym.id))
    assert ents["plan_code"] == "growth_v2" and ents["limits"]["members"] == -1


def test_nothing_is_locked_while_online_billing_is_off():
    assert settings.SAAS_BILLING_ENABLED is False
    assert client.post("/api/v1/crm/leads", json=LEAD, headers=_gym().headers["OWNER"]).status_code == 201
    assert client.get(f"{API}/catalog").status_code == 404


def test_invoice_lists_what_was_bought(cf):
    gym = _gym()
    _paid(cf, gym, "growth_v2", 1)
    inv = client.get(f"{API}/invoices", headers=gym.headers["OWNER"]).json()[0]
    assert [i["name"] for i in inv["line_items"]] == ["Growth plan", "Extra branch"]
    assert sum(i["amount_minor"] for i in inv["line_items"]) == inv["amount_minor"]
    pdf = client.get(f"{API}/invoices/{inv['id']}/pdf", headers=gym.headers["OWNER"])
    assert pdf.status_code == 200 and pdf.content.startswith(b"%PDF")


def test_orders_keep_the_price_paid(cf, monkeypatch):
    gym = _gym()
    done = _paid(cf, gym, "growth_v2", 1)
    monkeypatch.setitem(cat.BRANCH_PRICES["growth_v2"], "INR", ((99900, 999900), (99900, 999900)))
    with TestingSessionLocal() as db:
        order = db.query(SaasOrder).filter_by(order_ref=done["order_ref"]).one()
        assert order.amount_minor == 84800 and order.line_items[1]["amount_minor"] == 34900


# --- super admin: change a business's plan ---------------------------------------------------------------

ADMIN = "/api/v1/superadmin/subscriptions/gyms"


_signed_in = {}


def _admin():
    from app.core.security import get_password_hash
    from app.models.user import User
    with TestingSessionLocal() as db:
        if db.query(User).filter_by(email="plan.admin@repsi.com").first() is None:
            db.add(User(email="plan.admin@repsi.com", hashed_password=get_password_hash("PlanAdmin#2026"), full_name="Admin",
                        is_superadmin=True, is_active=True, email_verified=True))
            db.commit()
            _signed_in.clear()
    if not _signed_in:  # once, because sign-ins are rate limited
        res = client.post("/api/v1/auth/login", json={"email": "plan.admin@repsi.com", "password": "PlanAdmin#2026"})
        _signed_in["Authorization"] = f"Bearer {res.json()['access_token']}"
    return dict(_signed_in)


def _change(gym, plan, headers=None, **body):
    return client.post(f"{ADMIN}/{gym.id}/change-plan", headers=headers or _admin(),
                       json={"plan_code": plan, "billing_cycle": "monthly", "reason": "Paid by bank transfer", **body})


def _row(gym, **params):
    rows = client.get(ADMIN, headers=_admin(), params=params).json()
    return next((r for r in rows if r["workspace_id"] == gym.id), None)


def _near(moment, expected):
    return abs(as_utc(moment) - expected) < timedelta(minutes=2)


@pytest.mark.parametrize("cycle,months", [("monthly", 1), ("annual", 12)])
def test_admin_puts_a_lapsed_business_on_a_plan(cf, cycle, months):
    gym = _gym()
    _set(gym, trial_ends_at=datetime.now(UTC) - timedelta(days=1))
    with TestingSessionLocal() as db:
        lifecycle_tick(db)
    assert _row(gym)["subscription"]["status"] == "expired"
    new_plan = {"name": "Monthly", "price": 500, "duration_days": 30}
    assert client.post("/api/v1/memberships/plans", headers=gym.headers["OWNER"], json=new_plan).status_code == 402

    res = _change(gym, "basic_v2", billing_cycle=cycle)
    assert res.status_code == 200, res.text
    assert client.post("/api/v1/memberships/plans", headers=gym.headers["OWNER"], json=new_plan).status_code in (200, 201)
    until = saas_billing.add_months(datetime.now(UTC), months)
    with TestingSessionLocal() as db:
        sub = _sub(db, gym)
        assert (sub.status, db.get(SaasPlan, sub.plan_id).code, sub.billing_cycle) == ("active", "basic_v2", cycle)
        assert _near(sub.paid_until, until) and sub.read_only_since is None
        assert entitlements_for(db, sub)["limits"]["members"] == 100
        log = db.query(SaasAudit).filter_by(entity_id=sub.id, action="plan_set_by_admin").one()
        assert log.reason == "Paid by bank transfer" and log.actor not in ("system", None)
        assert db.query(SaasOrder).filter_by(workspace_id=gym.id).count() == 0  # no invented payment
        # The nightly trial job reads the older record: it must not tell a paying owner their trial ended.
        from app.models.billing import GymSubscription
        from app.services.trial_lifecycle import TrialLifecycleService
        TrialLifecycleService.reconcile_all_trials(db)
        assert db.query(GymSubscription).filter_by(workspace_id=gym.id).one().status == "active"
    shown = _row(gym)
    assert (shown["subscription"]["plan_name"], shown["subscription"]["status"]) == ("Basic", "active")
    assert shown["usage"]["members"]["limit"] == 100
    history = client.get(f"{ADMIN}/{gym.id}", headers=_admin()).json()["history"]
    assert any(h["reason"] == "Paid by bank transfer" and "Basic" in h["new_value"] for h in history)


def test_admin_changing_the_plan_keeps_the_days_already_paid_for(cf):
    gym = _gym()
    until = datetime.now(UTC) + timedelta(days=200)
    _on(gym, "basic_v2", cycle="annual", days=200)
    _set(gym, price_override_minor=100, price_override_currency="INR")
    assert _change(gym, "growth_v2", billing_cycle="monthly").status_code == 200
    with TestingSessionLocal() as db:
        sub = _sub(db, gym)
        assert db.get(SaasPlan, sub.plan_id).code == "growth_v2"
        assert _near(sub.paid_until, until) and sub.billing_cycle == "annual" and sub.price_override_minor is None
    # Pressing the button twice adds nothing.
    again = _change(gym, "growth_v2")
    assert again.status_code == 409 and "already on Growth" in again.json()["detail"]
    with TestingSessionLocal() as db:
        assert _near(_sub(db, gym).paid_until, until)


def test_admin_adds_paid_time_after_the_current_end(cf):
    gym = _gym()
    _on(gym, "growth_v2", days=10)
    until = saas_billing.add_months(datetime.now(UTC) + timedelta(days=10), 12)
    assert _change(gym, "growth_v2", billing_cycle="annual", add_period=True).status_code == 200
    with TestingSessionLocal() as db:
        sub = _sub(db, gym)
        assert _near(sub.paid_until, until) and sub.billing_cycle == "annual"


def test_admin_change_replaces_a_scheduled_plan_and_keeps_extra_branches(cf):
    gym = _gym()
    _on(gym, "pro_v2", {"branch": 2})
    assert _schedule(gym, "growth_v2", 2).status_code == 200
    basic = _change(gym, "basic_v2")
    assert basic.status_code == 409 and "extra branches" in basic.json()["detail"]
    assert _change(gym, "growth_v2").status_code == 200
    with TestingSessionLocal() as db:
        sub = _sub(db, gym)
        assert sub.addons == {"branch": 2} and sub.pending_plan_id is None and sub.pending_addons is None


def test_admin_cannot_pick_a_plan_that_is_too_small_or_retired(cf, monkeypatch):
    gym = _gym()
    for code in ("growth", "enterprise", "nope"):
        assert _change(gym, code).status_code == 409
    _usage(monkeypatch, members=140, trainers=4)
    res = _change(gym, "basic_v2")
    assert res.status_code == 409 and "members" in res.json()["detail"] and "trainers" in res.json()["detail"]
    with TestingSessionLocal() as db:
        assert _sub(db, gym).status == "trialing"


def test_admin_change_plan_leaves_suspended_and_free_for_good_alone(cf):
    gym = _gym()
    _set(gym, status="suspended")
    assert _change(gym, "growth_v2").status_code == 409
    _set(gym, status="active", is_complimentary=True, paid_until=None)
    res = _change(gym, "growth_v2")
    assert res.status_code == 409 and "free" in res.json()["detail"].lower()


def test_only_a_super_admin_changes_a_plan_and_the_choice_is_checked(cf):
    gym = _gym()
    assert _change(gym, "pro_v2", headers=gym.headers["OWNER"]).status_code == 403
    assert _change(gym, "pro_v2", billing_cycle="weekly").status_code == 422
    assert _change(gym, "pro_v2", reason=" ").status_code == 422
    assert client.post(f"{ADMIN}/no-such-gym/change-plan", headers=_admin(),
                       json={"plan_code": "pro_v2", "reason": "Paid"}).status_code == 404


def test_admin_list_filters_by_the_real_plan(cf):
    gym = _gym()
    _on(gym, "pro_v2")
    assert _row(gym, plan_filter="pro_v2")["subscription"]["plan_code"] == "pro_v2"
    assert _row(gym, plan_filter="growth_v2") is None
    assert _row(gym, status_filter="active") and _row(gym, filter_type="expired") is None
    _on(gym, "enterprise")
    assert _row(gym, plan_filter="older")


def test_a_business_can_open_the_extra_branches_it_pays_for(cf):
    gym = _gym()
    add = lambda: client.post("/api/v1/branches", headers=gym.headers["OWNER"], json={"name": f"Branch {next(_n)}"})  # noqa: E731
    _on(gym, "growth_v2", {"branch": 2})
    have = len(client.get("/api/v1/branches", headers=gym.headers["OWNER"]).json())
    assert [add().status_code for _ in range(3 - have)] == [201] * (3 - have)
    full = add()
    assert full.status_code == 402 and "3 branches" in full.json()["detail"]


def test_the_owner_sees_the_real_plan_and_price_in_the_app(cf):
    gym = _gym()
    assert _change(gym, "pro_v2", billing_cycle="annual").status_code == 200
    seen = client.get("/api/v1/workspaces/billing", headers=gym.headers["OWNER"]).json()
    plan, usage = seen["plan"], seen["usage"]
    assert (plan["name"], plan["status"], plan["price_inr"], plan["interval"]) == ("Pro", "active", 9999, "year")
    assert plan["next_billing_date"] == saas_billing.add_months(datetime.now(UTC), 12).date().isoformat()
    assert usage["members"]["unlimited"] and usage["trainers"]["unlimited"]
    _on(gym, "basic_v2")
    usage = client.get("/api/v1/workspaces/billing", headers=gym.headers["OWNER"]).json()["usage"]
    assert (usage["members"]["limit"], usage["trainers"]["limit"]) == (100, 2)


# --- super admin: suspend, free access and higher limits ---------------------------------------------------

def _do(gym, action, headers=None, **body):
    return client.post(f"{ADMIN}/{gym.id}/{action}", headers=headers or _admin(), json={"reason": "Agreed by phone", **body})


def _can_change(gym):
    return client.post("/api/v1/memberships/plans", headers=gym.headers["OWNER"],
                       json={"name": f"P{next(_n)}", "price": 500, "duration_days": 30})


def _state(gym):
    with TestingSessionLocal() as db:
        sub = _sub(db, gym)
        return sub.status, as_utc(sub.paid_until), sub.is_complimentary


def _old(gym):
    from app.models.billing import GymSubscription
    with TestingSessionLocal() as db:
        return db.query(GymSubscription).filter_by(workspace_id=gym.id).one().status


def test_suspend_really_locks_a_business_and_restore_gives_back_its_paid_plan(cf):
    gym = _gym()
    _on(gym, "growth_v2", days=20)
    until = _state(gym)[1]
    assert _can_change(gym).status_code in (200, 201)
    assert _do(gym, "status", status="suspended").status_code == 200
    assert _state(gym)[0] == _old(gym) == _row(gym)["subscription"]["status"] == "suspended"
    refused = _can_change(gym)
    assert refused.status_code == 402
    message = refused.json()["detail"]["message"]
    assert "suspended" in message and "contact@repsi.app" in message and "choose a plan" not in message
    assert client.get("/api/v1/memberships/plans", headers=gym.headers["OWNER"]).status_code == 200  # can still look
    assert _do(gym, "status", status="suspended").status_code == 409

    res = _do(gym, "status", status="active")
    assert res.status_code == 200 and "Growth" in res.json()["message"]
    assert _state(gym)[:2] == ("active", until) and _old(gym) == "active"
    assert _can_change(gym).status_code in (200, 201)
    assert _do(gym, "status", status="active").status_code == 409
    with TestingSessionLocal() as db:
        rows = db.query(SaasAudit).filter_by(entity_id=_sub(db, gym).id, reason="Agreed by phone").all()
        assert {"suspended", "active"} <= {r.to_state for r in rows}


@pytest.mark.parametrize("before,after", [
    ({"status": "trialing", "trial_ends_at": 5}, "trialing"),
    ({"status": "trialing", "trial_ends_at": -1}, "read_only"),
    ({"status": "active", "billing_cycle": "monthly", "paid_until": -1}, "grace"),
    ({"status": "active", "billing_cycle": "monthly", "paid_until": -90}, "read_only"),
    ({"status": "active", "billing_cycle": "monthly", "paid_until": -1, "cancel_at_period_end": True}, "read_only"),
    ({"status": "active", "is_complimentary": True, "paid_until": None}, "active"),
    ({"status": "active", "is_complimentary": True, "paid_until": -1}, "read_only"),
])
def test_restore_never_gives_more_than_the_business_has_left(cf, before, after):
    gym = _gym()
    _set(gym, **{k: datetime.now(UTC) + timedelta(days=v) if isinstance(v, int) and not isinstance(v, bool) else v
                 for k, v in before.items()})
    assert _do(gym, "status", status="suspended").status_code == 200
    assert _do(gym, "status", status="active").status_code == 200
    assert _state(gym)[0] == after
    with TestingSessionLocal() as db:
        lifecycle_tick(db)
        assert _sub(db, gym).status == after


def test_free_days_unlock_a_lapsed_business_then_end(cf):
    gym = _gym()
    _set(gym, trial_ends_at=datetime.now(UTC) - timedelta(days=1))
    with TestingSessionLocal() as db:
        lifecycle_tick(db)
    assert _can_change(gym).status_code == 402
    assert _do(gym, "complimentary", days=30).status_code == 200
    status, until, free = _state(gym)
    assert (status, free) == ("active", True) and _near(until, datetime.now(UTC) + timedelta(days=30))
    assert _can_change(gym).status_code in (200, 201)
    shown = _row(gym)["subscription"]
    assert shown["is_complimentary"] and shown["complimentary_until"]
    with TestingSessionLocal() as db:
        lifecycle_tick(db, datetime.now(UTC) + timedelta(days=31))
    assert _state(gym)[0] == "read_only"


def test_free_days_are_added_to_what_a_business_already_has(cf):
    paid, trial = _gym(), _gym()
    _on(paid, "pro_v2", days=20)
    assert _do(paid, "complimentary", days=10).status_code == 200
    status, until, free = _state(paid)
    assert (status, free) == ("active", False) and _near(until, datetime.now(UTC) + timedelta(days=30))  # still a paying customer
    _set(trial, trial_ends_at=datetime.now(UTC) + timedelta(days=5))
    assert _do(trial, "complimentary", days=10).status_code == 200
    assert _near(_state(trial)[1], datetime.now(UTC) + timedelta(days=15))


def test_free_for_good_matches_the_business_page_and_is_not_given_while_suspended(cf):
    gym = _gym()
    _set(gym, status="suspended")
    assert _do(gym, "complimentary", days=10).status_code == 409
    assert _do(gym, "complimentary", is_indefinite=True).status_code == 409
    assert _do(gym, "status", status="active").status_code == 200
    assert _do(gym, "complimentary", is_indefinite=True).status_code == 200
    assert _state(gym) == ("active", None, True)
    assert _do(gym, "complimentary", days=10).status_code == 409  # already free for good
    for bad in ({}, {"days": 0}, {"days": 4000}, {"days": 5, "reason": " "}):
        assert _do(gym, "complimentary", **bad).status_code == 422


def test_higher_limits_count_and_can_be_removed(cf, monkeypatch):
    gym = _gym()
    _on(gym, "basic_v2")
    assert _do(gym, "override", custom_member_limit=150, custom_trainer_limit=4).status_code == 200
    row = _row(gym)
    assert (row["usage"]["members"]["limit"], row["usage"]["trainers"]["limit"], row["usage"]["staff"]["limit"]) == (150, 4, 2)
    assert row["subscription"]["custom_limits"] == {"members": 150, "trainers": 4}
    assert row["subscription"]["plan_limits"]["members"] == 100
    with monkeypatch.context() as m:
        _usage(m, members=140, trainers=3)
        with TestingSessionLocal() as db:
            assert saas_billing.saas_capacity_error(db, _sub(db, gym), gym.id, "members") is None
            assert saas_billing.saas_capacity_error(db, _sub(db, gym), gym.id, "trainers") is None
            assert saas_billing.saas_capacity_error(db, _sub(db, gym), gym.id, "trainers", 2)
        assert _quote(gym, "basic_v2").json()["over_limits"] == []  # so it can still renew
    # A bigger plan is never held back by an older custom limit.
    assert _change(gym, "growth_v2").status_code == 200
    with TestingSessionLocal() as db:
        assert entitlements_for(db, _sub(db, gym))["limits"] == {"members": -1, "trainers": 10, "staff": 10, "branches": 1}
    assert _do(gym, "override").status_code == 200  # all blank: back to the plan
    with TestingSessionLocal() as db:
        assert _sub(db, gym).custom_limits is None


def test_a_limit_that_is_not_higher_than_the_plan_is_refused(cf):
    gym = _gym()
    _on(gym, "growth_v2")
    for body in ({"custom_trainer_limit": 10}, {"custom_member_limit": 500}):
        res = _do(gym, "override", **body)
        assert res.status_code == 409 and "Growth already allows" in res.json()["detail"]
    assert _do(gym, "override", custom_trainer_limit=-5).status_code == 422


def test_limits_saved_on_the_older_record_do_not_start_counting(cf):
    from app.services.billing import BillingService
    gym = _gym()
    _on(gym, "basic_v2")
    with TestingSessionLocal() as db:
        BillingService.set_gym_overrides(db, gym.id, custom_member_limit=5, reason="long ago")
        assert entitlements_for(db, _sub(db, gym))["limits"]["members"] == 100


def test_only_a_super_admin_can_suspend_give_free_access_or_raise_limits(cf):
    gym = _gym()
    for action, body in (("status", {"status": "suspended"}), ("complimentary", {"days": 5}), ("override", {"custom_member_limit": 900})):
        for role in ("OWNER", "TRAINER"):
            assert _do(gym, action, headers=gym.headers[role], **body).status_code == 403
    assert _row(gym)["subscription"]["status"] == "trialing"
    assert _do(gym, "status", status="cancelled").status_code == 422
