"""Super admin > Costs and traffic: Gemini cost, Fast2SMS wallet and delivery, message log, visits, alerts, profit."""
import json
import uuid
from datetime import date, datetime, timedelta, timezone

import httpx
import pytest
from fastapi.testclient import TestClient
from sqlalchemy.exc import OperationalError

from app.core import rate_limit
from app.core.config import settings
from app.main import app
from app.models.ai import AiPlatformSetting, AiUsageLog
from app.models.platform_admin import PlatformSetting
from app.models.platform_usage import MessageLog, SiteEvent, WalletReading
from app.models.saas import SaasOrder, SaasPlan, SaasRefund, SaasSubscription
from app.models.system import Notification
from app.services import ai_core, fast2sms, message_log, otp, platform_costs, platform_metrics, site_traffic
from tests.conftest import TestingSessionLocal
from tests.factories import make_gym
from tests.test_superadmin_control_center import hdr, make_admin

client = TestClient(app)
API = "/api/v1"
COSTS = f"{API}/superadmin/control/costs"
CHROME = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/131.0 Safari/537.36"
IPHONE = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148 Safari/604.1"


def naive_now():
    return datetime.now(timezone.utc).replace(tzinfo=None)


@pytest.fixture(autouse=True)
def clean():
    def wipe():
        db = TestingSessionLocal()
        for m in (MessageLog, SiteEvent, WalletReading, AiUsageLog, AiPlatformSetting):
            db.query(m).delete()
        db.query(PlatformSetting).filter(PlatformSetting.key.like("alert_sent:%") | PlatformSetting.key.like("fast2sms_%")).delete(synchronize_session=False)
        db.commit()
        db.close()
        fast2sms.reset_cache()
        rate_limit.reset_rate_limits()
    wipe()
    yield
    wipe()


@pytest.fixture
def db():
    s = TestingSessionLocal()
    yield s
    s.close()


@pytest.fixture
def provider(monkeypatch):
    """A pretend Fast2SMS: set .wallet / .summary to a body, a status, or an exception."""
    class Fake:
        wallet = {"return": True, "wallet": "150.5000", "sms_count": 600}
        summary = {"success": True, "data": {"sent": 1, "accepted": 2, "delivered": 30, "read": 5, "failed": 3, "rejected": 1, "pending": 0}}
        status = 200
        calls: list = []

        def __call__(self, method, url, params=None, headers=None, timeout=None):
            self.calls.append((method, url, params))
            assert headers == {"authorization": "secret-key"}
            body = self.wallet if url.endswith("/wallet") else self.summary
            if isinstance(body, Exception):
                raise body
            return httpx.Response(self.status, json=body, request=httpx.Request(method, url))
    fake = Fake()
    fake.calls = []
    monkeypatch.setattr(settings, "FAST2SMS_API_KEY", "secret-key")
    monkeypatch.setattr(fast2sms.httpx, "request", fake)
    return fake


def ai_row(db, status="ok", model="gemini-3.5-flash-lite", tin=1_000_000, tout=1_000_000, **kw):
    db.add(AiUsageLog(feature=kw.pop("feature", "assistant"), status=status, model=model, input_tokens=tin, output_tokens=tout, **kw))
    db.commit()


# ─── Gemini ───────────────────────────────────────────────────────────────

def test_cost_uses_each_models_own_price(db, monkeypatch):
    monkeypatch.setattr(settings, "AI_USD_TO_INR", 100.0)
    assert ai_core.estimate_cost_inr(1_000_000, 1_000_000, "gemini-3.5-flash-lite") == 280.0
    assert ai_core.estimate_cost_inr(1_000_000, 1_000_000, "gemini-3.1-flash-lite") == 175.0
    assert ai_core.estimate_cost_inr(1_000_000, 1_000_000, "groq:llama-3.3-70b-versatile") == 0.0
    ai_row(db)
    ai_row(db, model="gemini-3.1-flash-lite", feature="workout")
    ai_row(db, model="groq:llama-3.3-70b-versatile")
    ai_row(db, status="own_key", model="own:gemini-3.5-flash-lite")
    ai_row(db, status="retried", tin=0, tout=40_000)  # an answer we threw away is still paid for
    assert ai_core.month_spend_inr(db) == 280.0 + 175.0 + 10.0
    by = ai_core.cost_by(db, naive_now() - timedelta(days=1), by=AiUsageLog.feature)
    assert by["workout"]["cost_inr"] == 175.0 and by["assistant"]["cost_inr"] == 290.0


def test_an_answer_that_was_thrown_away_is_counted_but_uses_no_allowance(db, monkeypatch):
    monkeypatch.setattr(settings, "GEMINI_API_KEY", "k")
    replies = iter(["not json", '{"answer": "ok"}'])
    monkeypatch.setattr(ai_core.httpx, "post", lambda url, **kw: httpx.Response(200, request=httpx.Request("POST", url), json={
        "candidates": [{"content": {"parts": [{"text": next(replies)}]}}], "usageMetadata": {"promptTokenCount": 100, "candidatesTokenCount": 50}}))
    monkeypatch.setattr("app.services.ai_age.age_status", lambda *a: "adult")
    user = f"u-{uuid.uuid4().hex[:8]}"
    got = ai_core.run(db, ai_core.AiContext(None, user, "USER"), "assistant", system="s", prompt="p", validate=lambda d: d, fallback=dict)
    assert got.source == "ai" and got.model == settings.GEMINI_FALLBACK_MODEL
    rows = {r.status: r for r in db.query(AiUsageLog).filter(AiUsageLog.user_id == user)}
    assert set(rows) == {"retried", "ok"} and rows["retried"].model == settings.GEMINI_MODEL and rows["retried"].output_tokens == 50
    assert ai_core.quota_status(db, ai_core.AiContext(None, user, "USER"))["person_used"] == 1


# ─── Fast2SMS ─────────────────────────────────────────────────────────────

def test_wallet_readings_only_grow_when_the_balance_changes(db, provider):
    fast2sms.read_wallet(db)
    fast2sms.read_wallet(db)
    assert db.query(WalletReading).count() == 1
    provider.wallet = {"return": "true", "wallet": "1,140.25"}
    assert fast2sms.read_wallet(db).balance_inr == 1140.25
    assert provider.calls[0][:2] == ("POST", "https://www.fast2sms.com/dev/wallet")


def test_a_top_up_is_not_negative_spending(db):
    start = naive_now() - timedelta(days=5)
    assert fast2sms.wallet_spend(db, start, naive_now()) is None  # not known, rather than zero
    for hours, balance in ((-30, 100.0), (1, 90.0), (2, 590.0), (3, 585.5)):
        at = start + timedelta(hours=hours)
        db.add(WalletReading(balance_inr=balance, checked_at=at, created_at=at))
    db.commit()
    assert fast2sms.wallet_spend(db, start, naive_now()) == 14.5
    assert fast2sms.wallet_spend(db, start - timedelta(days=30), start - timedelta(days=10)) is None


def test_delivery_totals_are_asked_for_in_parts_and_kept(provider):
    got = fast2sms.whatsapp_totals(date(2026, 10, 1), date(2026, 12, 9))  # 70 days
    parts = [c[2] for c in provider.calls]
    assert [(p["from"], p["to"]) for p in parts] == [("2026-10-01", "2026-10-30"), ("2026-10-31", "2026-11-29"), ("2026-11-30", "2026-12-09")]
    assert got == {"total": 126, "delivered": 105, "read": 15, "on_the_way": 9, "failed": 12}
    fast2sms.whatsapp_totals(date(2026, 10, 1), date(2026, 12, 9))
    assert len(provider.calls) == 3
    provider.summary = {"success": "true", "data": [{"delivered": 4}]}  # the other shape their docs show
    assert fast2sms.whatsapp_totals(date(2026, 1, 1), date(2026, 1, 2))["total"] == 4


@pytest.mark.parametrize("broken", [httpx.ConnectTimeout("slow"), {"return": False, "message": "Invalid"}, {"unexpected": 1}, []])
def test_the_page_opens_when_fast2sms_does_not_answer(db, provider, broken):
    fast2sms.read_wallet(db)
    db.query(WalletReading).update({WalletReading.checked_at: naive_now() - timedelta(hours=2)})
    db.commit()
    provider.wallet = provider.summary = broken
    res = client.get(COSTS, headers=hdr(make_admin(preset="analyst")))
    assert res.status_code == 200, res.text
    f = res.json()["fast2sms"]
    assert f["wallet"]["balance_inr"] == 150.5 and f["wallet"]["error"] and f["delivery"] is None and f["delivery_error"]
    assert "secret-key" not in res.text


def test_cost_comes_from_the_rate_when_there_is_one(db, provider):
    h = hdr(make_admin(root=True))
    assert client.get(COSTS, headers=h).json()["fast2sms"]["cost"]["basis"] == "wallet"
    got = client.put(f"{COSTS}/settings", headers=h, json={"rate_inr": 0.25})
    assert got.json() == {"rate_inr": 0.25, "low_balance_inr": 100.0}
    cost = client.get(COSTS, headers=h).json()["fast2sms"]["cost"]
    assert cost["basis"] == "rate" and cost["inr"] == 9.5  # 42 messages, 4 of them failed
    assert client.put(f"{COSTS}/settings", headers=h, json={"rate_inr": None}).json()["rate_inr"] is None
    assert client.put(f"{COSTS}/settings", headers=h, json={"low_balance_inr": -1}).status_code == 422


# ─── Message log ──────────────────────────────────────────────────────────

class Resp:
    def __init__(self, code, body):
        self.status_code, self._body = code, body

    def json(self):
        return self._body


@pytest.mark.parametrize("answer,status,error", [
    (Resp(200, {"return": True}), "sent", None),
    (Resp(200, {"return": False, "message": "Insufficient balance"}), "failed", "fast2sms_insufficient_balance"),
    (httpx.ReadTimeout("slow"), "unconfirmed", "fast2sms_timeout"),
])
def test_every_code_leaves_a_row_without_the_phone(db, monkeypatch, answer, status, error):
    def post(*a, **k):
        if isinstance(answer, Exception):
            raise answer
        return answer
    monkeypatch.setattr(settings, "FAST2SMS_API_KEY", "k")
    monkeypatch.setattr(settings, "FAST2SMS_WHATSAPP_MESSAGE_ID", "1")
    monkeypatch.setattr(otp.httpx, "post", post)
    phone = f"+9198{uuid.uuid4().int % 10**8:08d}"
    service = otp.PhoneOtpService(db, provider=otp.Fast2SmsOtpProvider())
    try:
        service.request(phone, "auth")
    except Exception as exc:
        assert getattr(exc, "status_code", None) == 503 and status != "sent"
    row = db.query(MessageLog).one()
    assert (row.channel, row.provider, row.purpose, row.status, row.error) == ("whatsapp", "fast2sms", "code", status, error)
    assert phone[3:] not in json.dumps({c.name: str(getattr(row, c.name)) for c in MessageLog.__table__.columns})


def test_sign_in_still_works_when_counting_fails(db, monkeypatch):
    monkeypatch.setattr(settings, "FAST2SMS_API_KEY", "k")
    monkeypatch.setattr(settings, "FAST2SMS_WHATSAPP_MESSAGE_ID", "1")
    monkeypatch.setattr(otp.httpx, "post", lambda *a, **k: Resp(200, {"return": True}))

    def broken(**kw):
        raise OperationalError("insert", {}, Exception("disk full"))
    monkeypatch.setattr(message_log, "MessageLog", broken)
    got = otp.PhoneOtpService(db, provider=otp.Fast2SmsOtpProvider()).request(f"+9197{uuid.uuid4().int % 10**8:08d}", "auth")
    assert got["channel"] == "whatsapp"


# ─── Visits ───────────────────────────────────────────────────────────────

def hit(agent=CHROME, raw=None, **body):
    return client.post(f"{API}/site/event", content=raw if raw is not None else json.dumps({"kind": "view", "path": "/", **body}),
                       headers={"content-type": "text/plain;charset=UTF-8", "user-agent": agent})


def test_visits_visitors_and_presses(db):
    for args in ({"source": "www.google.com"}, {"path": "/pricing"}, {"kind": "click", "name": "start_free"}, {"kind": "click", "name": "start_free"}):
        assert hit(**args).status_code == 204
    hit(agent=IPHONE, source="instagram")
    site = site_traffic.report(db, naive_now().replace(hour=0, minute=0, second=0, microsecond=0), naive_now() + timedelta(days=1))
    assert (site["visits"], site["visitors"]) == (3, 2)
    assert site["pages"][0] == {"path": "/", "visits": 2}
    assert {s["source"] for s in site["sources"]} == {"google.com", "instagram"}
    assert site["devices"] == {"computer": 1, "phone": 1}
    assert site["clicks"][0] == {"name": "start_free", "label": "Start free", "presses": 2, "people": 1}
    assert sum(d["visits"] for d in site["days"]) == 3


def test_odd_visits_are_dropped_quietly(db):
    for kw in ({"agent": "Googlebot/2.1"}, {"agent": ""}, {"raw": "not json"}, {"raw": "[1]"}, {"raw": "{" + "x" * 5000}, {"kind": "other"},
               {"path": "https://evil.example"}, {"path": "/" + "a" * 300}, {"path": "/a b<script>"}, {"path": 5},
               {"kind": "click", "name": "nope"}, {"kind": "click", "name": ["start_free"]}):
        assert hit(**kw).status_code == 204, kw
    assert db.query(SiteEvent).count() == 0
    hit(source="<script>alert(1)</script>")
    assert db.query(SiteEvent).one().source is None


def test_one_address_cannot_fill_the_table(db, monkeypatch):
    monkeypatch.setattr(settings, "RATE_LIMITS_ENABLED", True)
    for _ in range(65):
        assert hit().status_code == 204
    assert db.query(SiteEvent).count() == 60


def test_yesterdays_visitor_marks_are_erased_and_counts_stay(db):
    hit()
    row = db.query(SiteEvent).one()
    assert row.visitor and "testclient" not in row.visitor
    row.created_at = naive_now() - timedelta(days=1)
    db.commit()
    assert site_traffic.forget_visitors(db) == 1
    db.expire_all()
    assert db.query(SiteEvent).one().visitor is None and db.query(SiteEvent).one().is_first is True


# ─── Permissions, money and alerts ────────────────────────────────────────

def test_who_may_see_and_change(provider):
    support, analyst, finance = (hdr(make_admin(preset=p)) for p in ("support_agent", "analyst", "finance"))
    assert client.get(COSTS).status_code == 401
    assert client.get(COSTS, headers=make_gym().headers["OWNER"]).status_code == 403
    for path in ("", "/summary"):
        assert client.get(COSTS + path, headers=support).status_code == 403
    seen = client.get(COSTS, headers=analyst).json()
    assert seen["profit"] is None and "paid" not in [s["key"] for s in seen["steps"]]
    assert len(client.get(COSTS, headers=finance).json()["profit"]) == 6
    assert client.put(f"{COSTS}/settings", headers=analyst, json={"rate_inr": 1}).status_code == 403
    assert client.get(COSTS, headers=analyst, params={"start": "2020-01-01"}).status_code == 422


def paid_order(db, amount_minor, currency="INR", at=None, ws=None, status="paid"):
    ws = ws or make_gym().id
    plan = db.query(SaasPlan).first()
    if plan is None:
        plan = SaasPlan(code=f"p{uuid.uuid4().hex[:6]}", name="Plan")
        db.add(plan)
        db.flush()
    sub = db.query(SaasSubscription).filter_by(workspace_id=ws).first()
    if sub is None:
        sub = SaasSubscription(workspace_id=ws, plan_id=plan.id, status="active", billing_cycle="monthly", currency=currency)
        db.add(sub)
        db.flush()
    order = SaasOrder(workspace_id=ws, subscription_id=sub.id, order_ref=uuid.uuid4().hex, kind="new", plan_id=plan.id, billing_cycle="monthly",
                      period_months=1, currency=currency, amount_minor=amount_minor, status=status, idempotency_key=uuid.uuid4().hex,
                      paid_at=at or datetime.now(timezone.utc))
    db.add(order)
    db.commit()
    return order


def test_money_received_counts_paid_orders_less_refunds(db):
    start, end = naive_now() - timedelta(hours=1), naive_now() + timedelta(hours=1)
    before = platform_metrics.subscription_income(db, start, end)
    order = paid_order(db, 99900)
    paid_order(db, 1200, currency="USD")
    paid_order(db, 50000, status="failed")
    paid_order(db, 70000, at=datetime.now(timezone.utc) - timedelta(days=3))
    for state, amount in (("success", 9900), ("pending", 5000)):
        db.add(SaasRefund(order_id=order.id, workspace_id=order.workspace_id, provider_refund_id=uuid.uuid4().hex, amount_minor=amount,
                          currency="INR", status=state))
    db.commit()
    after = platform_metrics.subscription_income(db, start, end)
    assert round(after["inr"] - before["inr"], 2) == 900.0 and after["payments"] - before["payments"] == 2
    assert round(after["other"]["USD"] - before["other"].get("USD", 0), 2) == 12.0
    ov = client.get(f"{API}/superadmin/control/overview", headers=hdr(make_admin(root=True))).json()
    assert ov["revenue"]["in_range"] >= 1600.0  # Home used to miss these orders altogether


def test_steps_count_only_a_gyms_first_payment(db):
    day = naive_now().replace(hour=0, minute=0, second=0, microsecond=0)
    window = (day, day + timedelta(days=1))
    before = platform_costs._first_payments(db, *window)
    old = make_gym().id
    paid_order(db, 1000, at=datetime.now(timezone.utc) - timedelta(days=40), ws=old)
    paid_order(db, 1000, ws=old)
    paid_order(db, 1000)
    assert platform_costs._first_payments(db, *window) == before + 1


def test_profit_says_not_known_for_months_before_counting(db, monkeypatch):
    monkeypatch.setattr(settings, "AI_USD_TO_INR", 100.0)
    ai_row(db)
    rows = platform_costs.profit(db)
    assert rows[-1]["gemini_inr"] == 280.0 and rows[-1]["messages_inr"] is None
    assert rows[-1]["profit_inr"] == round(rows[-1]["received_inr"] - 280.0, 2)
    assert [r["month"] for r in rows] == sorted(r["month"] for r in rows)
    platform_costs.put(db, platform_costs.RATE, "0.5")
    message_log.record(db, "whatsapp", "fast2sms", "code", "sent")
    message_log.record(db, "whatsapp", "fast2sms", "code", "failed")
    rows = platform_costs.profit(db)
    assert rows[-1]["messages_inr"] == 0.5 and rows[0]["messages_inr"] is None


def keys(db):
    db.expire_all()
    return {a["key"] for a in platform_costs.alerts(db)}


def test_alerts_go_out_once_until_they_are_news_again(db, provider, monkeypatch):
    admin = make_admin(preset="analyst")
    support = make_admin(preset="support_agent")
    mails = []
    monkeypatch.setattr(platform_costs, "send_notification_email", lambda to, subject, body: (mails.append((to, subject)), ("sent", None))[1])
    mine = lambda: [m for m in mails if m[0] == admin["email"]]  # noqa: E731
    assert platform_costs.run_checks(db)["alerts_sent"] == 0
    provider.wallet = {"return": True, "wallet": "42.10"}
    assert platform_costs.run_checks(db)["alerts_sent"] == 1
    assert platform_costs.run_checks(db)["alerts_sent"] == 0  # still low, already told
    assert len(mine()) == 1 and "₹42.10 left" in mine()[0][1]
    assert not [m for m in mails if m[0] == support["email"]]
    assert db.query(Notification).filter_by(user_id=admin["id"], action_url=platform_costs.PAGE).count() == 1
    provider.wallet = {"return": True, "wallet": "900"}
    platform_costs.run_checks(db)
    provider.wallet = {"return": True, "wallet": "10"}
    assert platform_costs.run_checks(db)["alerts_sent"] == 1
    tasks = client.get(f"{API}/superadmin/control/tasks", headers=hdr(admin)).json()["tasks"]
    assert any(t["key"] == "wallet_low" and t["href"] == platform_costs.PAGE for t in tasks)


def test_gemini_alert_at_80_percent_and_again_at_the_limit(db, monkeypatch):
    monkeypatch.setattr(settings, "AI_USD_TO_INR", 100.0)
    monkeypatch.setattr(platform_costs, "send_notification_email", lambda *a: ("skipped_not_configured", None))
    ai_core.save_setting(db, "monthly_budget_inr", 340)
    ai_row(db)  # 280 of 340
    assert platform_costs.send_alerts(db) == 1 and platform_costs.send_alerts(db) == 0
    assert "82%" in platform_costs.alerts(db)[0]["title"]
    ai_row(db)
    assert platform_costs.send_alerts(db) == 1 and platform_costs.send_alerts(db) == 0
    ai_core.save_setting(db, "monthly_budget_inr", 0)  # AI switched off on purpose is not news
    assert keys(db) == set()


def test_failed_codes_need_both_a_number_and_a_share(db):
    for status in ("failed", "unconfirmed"):
        message_log.record(db, "whatsapp", "fast2sms", "code", status)
    assert keys(db) == set()
    message_log.record(db, "whatsapp", "fast2sms", "code", "failed")
    assert keys(db) == {"codes_failing"}
    for _ in range(8):
        message_log.record(db, "whatsapp", "fast2sms", "code", "sent")
    assert keys(db) == set()  # 3 of 11


def test_home_summary_never_calls_fast2sms(db, provider):
    fast2sms.read_wallet(db)
    provider.calls.clear()
    message_log.record_email(db, "invitation", True)
    message_log.record_email(db, "invitation", None)
    got = client.get(f"{COSTS}/summary", headers=hdr(make_admin(preset="analyst"))).json()
    assert provider.calls == [] and got["wallet"]["balance_inr"] == 150.5 and got["messages"]["sent"] >= 1
    assert got["site"] == {"visits": 0, "visitors": 0, "since": None}
