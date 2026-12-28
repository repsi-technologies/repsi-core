"""Super admin: single tools and the public website off for one gym, corrections, refunds and coupon codes."""
import uuid
from datetime import datetime, timedelta

import pytest

from app.models.platform_admin import PlatformCoupon, PlatformCouponRedemption
from app.models.saas import SaasOrder, SaasSubscription
from app.models.system import AuditLog
from tests.conftest import TestingSessionLocal
from tests.factories import make_gym
from tests.test_saas_payments import _gym, _order, cf, client  # noqa: F401  (cf is a fixture)
from tests.test_superadmin_control_center import hdr, make_admin

API = "/api/v1"
OPS = f"{API}/superadmin/gym-ops"


@pytest.fixture
def admin():
    return hdr(make_admin(root=True))


def _switch(admin, gym, tool, on, reason="Asked for by the owner", expect=200):
    r = client.put(f"{OPS}/{gym.id}/tools/{tool}", json={"enabled": on, "reason": reason}, headers=admin)
    assert r.status_code == expect, r.text
    return r.json()


def test_a_tool_can_be_turned_off_and_on_for_one_gym(admin):
    gym, other = make_gym("Blocked"), make_gym("Other")
    owner, path = gym.headers["OWNER"], f"{API}/expenses/"
    ok = client.get(path, headers=owner).status_code
    assert ok != 403
    view = _switch(admin, gym, "expenses", False, "Unpaid invoice")
    row = next(t for t in view["tools"] if t["key"] == "expenses")
    assert row["on"] is False and row["why"] == "blocked" and row["reason"] == "Unpaid invoice"
    r = client.get(path, headers=owner)
    assert r.status_code == 403 and r.json()["detail"]["error_code"] == "TOOL_TURNED_OFF"
    assert "Unpaid invoice" in r.json()["detail"]["message"] and "contact@repsi.app" in r.json()["detail"]["message"]
    assert client.get(path, headers=other.headers["OWNER"]).status_code == ok  # only this gym
    assert client.get(f"{API}/members/", headers=owner).status_code == 200  # only this tool
    _switch(admin, gym, "expenses", False, expect=409)
    view = _switch(admin, gym, "expenses", True, "Paid now")
    assert client.get(path, headers=owner).status_code == ok
    assert view["history"][0]["reason"] == "Unpaid invoice" and view["history"][0]["note"] == "Paid now"
    with TestingSessionLocal() as db:
        actions = [a for (a,) in db.query(AuditLog.action).filter_by(resource_id=gym.id)]
    assert {"GYM_TOOL_OFF", "GYM_TOOL_ON"} <= set(actions)


def test_only_admins_with_the_right_can_turn_tools_off():
    gym = make_gym()
    body = {"enabled": False, "reason": "Because"}
    assert client.put(f"{OPS}/{gym.id}/tools/crm", json=body, headers=gym.headers["OWNER"]).status_code in (401, 403)
    reader = hdr(make_admin(permissions=["gyms.read"]))
    assert client.get(f"{OPS}/{gym.id}/tools", headers=reader).status_code == 200
    assert client.put(f"{OPS}/{gym.id}/tools/crm", json=body, headers=reader).status_code == 403
    writer = hdr(make_admin(permissions=["gyms.read", "gyms.write"]))
    assert client.put(f"{OPS}/{gym.id}/tools/crm", json={"enabled": False, "reason": "  "}, headers=writer).status_code == 422
    assert client.put(f"{OPS}/{gym.id}/tools/nothing", json=body, headers=writer).status_code == 404


def test_a_website_is_blocked_alone_and_the_owner_cannot_put_it_back(admin):
    gym = make_gym("Website Gym")
    owner = gym.headers["OWNER"]
    r = client.post(f"{OPS}/{gym.id}/website", json={"action": "launch", "reason": "Owner asked on the phone"}, headers=admin)
    assert r.status_code == 200, r.text
    site = r.json()
    assert site["live"] is True
    public = f"{API}/websites/public/{site['address']}"
    assert client.get(public).status_code == 200
    r = client.post(f"{OPS}/{gym.id}/website", json={"action": "block", "reason": "Copied photos"}, headers=admin)
    assert r.json()["blocked"] is True and r.json()["live"] is False
    assert client.get(public).status_code == 404
    lead = {"name": "Asha", "phone": "+919800000111", "email": "a@example.com"}
    assert client.post(f"{public}/lead", json=lead).status_code == 404
    mine = client.get(f"{API}/websites/my-website", headers=owner)  # the gym keeps working, builder included
    assert mine.status_code == 200 and mine.json()["blocked_reason"] == "Copied photos"
    assert client.get(f"{API}/members/", headers=owner).status_code == 200
    again = client.post(f"{API}/websites/my-website/publish", headers=owner)
    assert again.status_code == 403 and again.json()["detail"]["error_code"] == "WEBSITE_BLOCKED"
    r = client.post(f"{OPS}/{gym.id}/website", json={"action": "restore", "reason": "Photos changed"}, headers=admin)
    assert r.json()["live"] is True and client.get(public).status_code == 200


def test_correcting_people_stays_inside_the_gym_and_is_logged(admin):
    gym, other = make_gym(), make_gym()
    url = f"{OPS}/{gym.id}/people/members/{gym.member_id}"
    r = client.patch(url, json={"first_name": "Mira", "reason": "Spelling"}, headers=admin)
    assert r.status_code == 200 and r.json()["changed"] == ["first_name"]
    assert client.patch(f"{OPS}/{other.id}/people/members/{gym.member_id}", json={"first_name": "X", "reason": "Wrong gym"},
                        headers=admin).status_code == 404
    taken = client.patch(url, json={"phone": "+919800000002", "reason": "New number"}, headers=admin)
    assert taken.status_code == 409
    r = client.patch(f"{OPS}/{gym.id}/people/trainers/{gym.trainer_id}", json={"specialization": "Yoga", "reason": "Added"}, headers=admin)
    assert r.status_code == 200


def _coupon(admin, **kw):
    code = f"T{uuid.uuid4().hex[:8]}".upper()
    r = client.post(f"{API}/superadmin/commerce/coupons", json={"code": code, **kw}, headers=admin)
    assert r.status_code == 201, r.text
    return r.json()


def _quote(gym, code, cycle="monthly", plan="growth"):
    return client.post(f"{API}/saas-billing/quote", json={"plan_code": plan, "billing_cycle": cycle, "coupon_code": code},
                       headers=gym.headers["OWNER"])


def test_coupon_takes_money_off_one_payment_and_counts_once_paid(cf, admin):  # noqa: F811
    gym = _gym()
    c = _coupon(admin, percent_off=20, max_redemptions=1)
    q = _quote(gym, c["code"].lower()).json()
    assert q["amount_minor"] == 79920 and q["recurring_minor"] == 99900  # the renewal price doesn't change
    assert q["line_items"][-1]["amount_minor"] == -19980 and q["coupon"]["before_minor"] == 99900
    order = _order(gym, coupon_code=c["code"], amount_minor=1).json()
    assert order["amount_minor"] == 79920 and order["coupon"]["code"] == c["code"]
    assert cf.orders[order["order_ref"]]["order_amount"] == 799.2
    with TestingSessionLocal() as db:
        assert db.get(PlatformCoupon, c["id"]).redeemed_count == 0  # not paid yet
    cf.pay(order["order_ref"])
    client.get(f"{API}/saas-billing/orders/{order['order_ref']}", headers=gym.headers["OWNER"])
    client.get(f"{API}/saas-billing/orders/{order['order_ref']}", headers=gym.headers["OWNER"])
    with TestingSessionLocal() as db:
        assert db.get(PlatformCoupon, c["id"]).redeemed_count == 1
        assert db.query(PlatformCouponRedemption).filter_by(coupon_id=c["id"]).one().discount_minor == 19980
        assert db.query(SaasSubscription).filter_by(workspace_id=gym.id).one().status == "active"
    r = _quote(gym, c["code"])
    assert r.status_code == 400 and "used" in r.json()["detail"]["message"]
    assert _quote(_gym(), c["code"]).status_code == 400  # one use in total
    renewal = _order(gym).json()
    assert renewal["amount_minor"] == 99900 and renewal["coupon"] is None
    uses = client.get(f"{API}/superadmin/commerce/coupons/{c['id']}/uses", headers=admin).json()
    assert uses[0]["workspace_id"] == gym.id


def test_coupon_rules(cf, admin):  # noqa: F811
    gym = _gym()
    big = _coupon(admin, amount_off_inr=5000)
    assert _quote(gym, big["code"]).json()["amount_minor"] == 100  # never below one rupee
    free = _coupon(admin, percent_off=100)
    assert _quote(gym, free["code"]).json()["amount_minor"] == 100
    past, later = (datetime.now() - timedelta(days=3)).isoformat(), (datetime.now() + timedelta(days=3)).isoformat()
    for kw in ({"valid_until": past}, {"valid_from": later}, {"plan_codes": ["flex"]}, {"is_active": False}):
        c = _coupon(admin, percent_off=10, **kw)
        assert _quote(gym, c["code"]).status_code == 400, kw
        assert _order(gym, coupon_code=c["code"]).status_code == 400, kw
    assert _quote(gym, "NO-SUCH-CODE").status_code == 400
    key = uuid.uuid4().hex
    assert _order(gym, key=key, coupon_code=big["code"]).status_code == 201
    assert _order(gym, key=key).status_code == 409  # same key, different price


def test_two_paid_orders_with_the_same_code_keep_both_payments(cf, admin):  # noqa: F811
    gym = _gym()
    c = _coupon(admin, percent_off=10)
    a, b = _order(gym, coupon_code=c["code"]).json(), _order(gym, coupon_code=c["code"]).json()
    for o in (a, b):
        cf.pay(o["order_ref"])
        client.get(f"{API}/saas-billing/orders/{o['order_ref']}", headers=gym.headers["OWNER"])
    with TestingSessionLocal() as db:
        first, second = (db.query(SaasOrder).filter_by(order_ref=o["order_ref"]).one() for o in (a, b))
        assert first.status == second.status == "paid" and second.needs_review is True
        assert db.get(PlatformCoupon, c["id"]).redeemed_count == 1


def test_a_refund_is_written_down_next_to_the_payment(cf, admin):  # noqa: F811
    gym = _gym()
    order = _order(gym).json()
    url = f"{OPS}/{gym.id}/orders/{order['order_ref']}/refund"
    body = {"amount": 400, "reference": f"cf-{uuid.uuid4().hex[:8]}", "reason": "Charged twice"}
    assert client.post(url, json=body, headers=admin).status_code == 409  # not paid
    cf.pay(order["order_ref"])
    client.get(f"{API}/saas-billing/orders/{order['order_ref']}", headers=gym.headers["OWNER"])
    assert client.post(url, json=body, headers=admin).status_code == 201
    assert client.post(url, json=body, headers=admin).status_code == 409  # same reference
    assert client.post(url, json={**body, "amount": 700, "reference": "cf-other"}, headers=admin).status_code == 422
    row = client.get(f"{OPS}/{gym.id}/orders", headers=admin).json()[0]
    assert row["amount_minor"] == 99900 and row["refunded_minor"] == 40000 and row["status"] == "paid"
