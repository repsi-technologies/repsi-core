"""
What Repsi spends and what it brings in, for Super admin > Costs and traffic.

- Gemini: worked out from tokens and Google's list price (ai_core). Google gives no bill through an API key.
- Fast2SMS: the owner's rate per message when they entered one, else what left the wallet between readings.
- A number we can't know yet is None, never 0.
Days and months are UTC, like the rest of the control center.
"""
from __future__ import annotations

from datetime import datetime, timedelta, timezone
from typing import Optional

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.email import real_email, send_notification_email
from app.models.ai import AiUsageLog
from app.models.billing import PaymentStatus, SubscriptionPayment
from app.models.communication import NotificationDelivery
from app.models.platform_admin import PlatformCampaignRecipient, PlatformSetting
from app.models.platform_usage import MessageLog, WalletReading
from app.models.saas import SaasOrder
from app.models.system import Notification
from app.models.user import User, Workspace
from app.services import ai_core, fast2sms, message_log, platform_metrics, site_traffic

PAGE = "/superadmin/costs"
GEMINI_BILL_URL = "https://aistudio.google.com/spend"
FAST2SMS_URL = "https://www.fast2sms.com/dashboard"
CHANNELS = {"whatsapp": "WhatsApp", "sms": "SMS", "email": "Email", "push": "App notification"}

# PlatformSetting keys the owner changes on the page.
RATE, LOW_BALANCE = "fast2sms_rate_inr", "fast2sms_low_balance_inr"
DEFAULT_LOW_BALANCE = 100.0
FAILED_CODES_MIN, FAILED_CODES_SHARE = 3, 0.3


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _month(at: datetime) -> datetime:
    return at.replace(day=1, hour=0, minute=0, second=0, microsecond=0)


# ─── Settings ─────────────────────────────────────────────────────────────

def _row(db: Session, key: str) -> Optional[PlatformSetting]:
    return db.query(PlatformSetting).filter_by(key=key).first()


def _number(db: Session, key: str) -> Optional[float]:
    row = _row(db, key)
    try:
        return float(row.value) if row and row.value else None
    except ValueError:
        return None


def rate_inr(db: Session) -> Optional[float]:
    return _number(db, RATE)


def low_balance_inr(db: Session) -> float:
    value = _number(db, LOW_BALANCE)
    return DEFAULT_LOW_BALANCE if value is None else value


def put(db: Session, key: str, value: Optional[str], admin_id: Optional[str] = None) -> None:
    """Doesn't commit."""
    row = _row(db, key)
    if row is None:
        row = PlatformSetting(key=key, is_secret=False)
        db.add(row)
    row.value, row.updated_by = value, admin_id


# ─── Messages ─────────────────────────────────────────────────────────────

def _message_rows(db: Session, start: datetime, end: datetime) -> list[tuple[str, str, str, int]]:
    """(day, channel, sent | failed | unconfirmed, count) over everything Repsi sends outside the app itself."""
    out = []
    for model, statuses in ((MessageLog, {"sent": "sent", "failed": "failed", "unconfirmed": "unconfirmed"}),
                            (NotificationDelivery, {"sent": "sent", "failed": "failed"}),
                            (PlatformCampaignRecipient, {"sent": "sent", "failed": "failed", "bounced": "failed"})):
        at = model.created_at if model is MessageLog else func.coalesce(model.sent_at, model.created_at)
        day = func.date(at)
        for d, channel, status, n in db.execute(
                select(day, model.channel, model.status, func.count()).where(
                    at >= start, at < end, model.status.in_(list(statuses)), model.channel.in_(list(CHANNELS)))
                .group_by(day, model.channel, model.status)):
            out.append((str(d)[:10], channel, statuses[status], int(n)))
    return out


def _codes(db: Session, start: datetime, end: datetime) -> dict:
    """WhatsApp sign-in codes, from our own log."""
    got = dict(db.execute(select(MessageLog.status, func.count()).where(
        MessageLog.channel == "whatsapp", MessageLog.purpose == "code", MessageLog.created_at >= start,
        MessageLog.created_at < end).group_by(MessageLog.status)).all())
    return {k: int(got.get(k, 0)) for k in ("sent", "failed", "unconfirmed")}


def messages(db: Session, start: datetime, end: datetime) -> dict:
    channels = {c: {"channel": c, "label": label, "sent": 0, "failed": 0, "unconfirmed": 0} for c, label in CHANNELS.items()}
    days = {(start + timedelta(days=i)).strftime("%Y-%m-%d"): 0 for i in range((end - start).days)}
    for day, channel, status, n in _message_rows(db, start, end):
        channels[channel][status] += n
        if status == "sent" and day in days:
            days[day] += n
    return {"sent": sum(c["sent"] for c in channels.values()), "failed": sum(c["failed"] for c in channels.values()),
            "channels": list(channels.values()), "days": [{"date": d, "value": n} for d, n in days.items()],
            "codes": _codes(db, start, end), "codes_since": db.scalar(select(func.min(MessageLog.created_at)))}


# ─── Fast2SMS ─────────────────────────────────────────────────────────────

def _fast2sms_sent(db: Session, start: datetime, end: datetime) -> Optional[int]:
    """Messages our log says went through Fast2SMS; None before we began counting."""
    since = db.scalar(select(func.min(MessageLog.created_at)))
    if since is None or since >= end:
        return None
    return int(db.scalar(select(func.count(MessageLog.id)).where(
        MessageLog.provider == fast2sms.PROVIDER, MessageLog.status != "failed", MessageLog.created_at >= start,
        MessageLog.created_at < end)) or 0)


def fast2sms_cost(db: Session, start: datetime, end: datetime, delivery: Optional[dict] = None) -> dict:
    rate = rate_inr(db)
    if rate is not None:
        n = delivery["total"] - delivery["failed"] if delivery else _fast2sms_sent(db, start, end)
        return {"inr": None if n is None else round(n * rate, 2), "basis": "rate", "since": None}
    return {"inr": fast2sms.wallet_spend(db, start, end), "basis": "wallet",
            "since": db.scalar(select(func.min(WalletReading.created_at)))}


def fast2sms_report(db: Session, start: datetime, end: datetime) -> dict:
    configured, delivery, error = fast2sms.configured(), None, None
    if configured:
        try:
            delivery = fast2sms.whatsapp_totals(start.date(), (end - timedelta(days=1)).date())
        except fast2sms.Fast2SmsError as exc:
            error = str(exc)
    wallet = fast2sms.wallet(db)
    low = low_balance_inr(db)
    return {"configured": configured, "sends_codes": settings.OTP_PROVIDER.lower() == "fast2sms", "url": FAST2SMS_URL,
            "wallet": {**wallet, "low_limit_inr": low, "low": wallet["balance_inr"] is not None and wallet["balance_inr"] < low},
            "delivery": delivery, "delivery_error": error, "rate_inr": rate_inr(db), "cost": fast2sms_cost(db, start, end, delivery)}


# ─── Gemini ───────────────────────────────────────────────────────────────

def gemini_report(db: Session, start: datetime, end: datetime) -> dict:
    now = _now()
    by_day = {str(d)[:10]: v["cost_inr"] for d, v in ai_core.cost_by(db, start, end, func.date(AiUsageLog.created_at)).items()}
    days = [(start + timedelta(days=i)).strftime("%Y-%m-%d") for i in range((end - start).days)]
    per_in, per_out = ai_core.model_price(settings.GEMINI_MODEL)
    return {
        "configured": bool(settings.GEMINI_API_KEY), "model": settings.GEMINI_MODEL, "bill_url": GEMINI_BILL_URL,
        "today_inr": ai_core.spend_inr(db, now.replace(hour=0, minute=0, second=0, microsecond=0)),
        "month_inr": ai_core.month_spend_inr(db), "month_budget_inr": ai_core.monthly_budget_inr(db),
        "range": ai_core.cost_by(db, start, end).get(None, ai_core.NO_COST),
        "days": [{"date": d, "value": by_day.get(d, 0.0)} for d in days],
        "features": sorted(({"feature": f, **v} for f, v in ai_core.cost_by(db, start, end, AiUsageLog.feature).items()),
                           key=lambda r: -r["cost_inr"]),
        "price": {"input_usd": per_in, "output_usd": per_out, "usd_to_inr": settings.AI_USD_TO_INR},
    }


# ─── From visitor to customer ─────────────────────────────────────────────

def _first_payments(db: Session, start: datetime, end: datetime) -> int:
    """Gyms whose first ever successful payment to Repsi falls in [start, end)."""
    first: dict[str, datetime] = {}
    for ws, at in [*db.execute(select(SaasOrder.workspace_id, func.min(SaasOrder.paid_at)).where(
                       SaasOrder.status == "paid", SaasOrder.paid_at.is_not(None)).group_by(SaasOrder.workspace_id)),
                   *db.execute(select(SubscriptionPayment.workspace_id, func.min(SubscriptionPayment.created_at)).where(
                       SubscriptionPayment.status == PaymentStatus.SUCCESS).group_by(SubscriptionPayment.workspace_id))]:
        at = at.astimezone(timezone.utc).replace(tzinfo=None) if at.tzinfo else at
        first[ws] = min(at, first.get(ws, at))
    return sum(start <= at < end for at in first.values())


def steps(db: Session, start: datetime, end: datetime, site: dict) -> list[dict]:
    gyms = db.scalar(select(func.count(Workspace.id)).where(Workspace.created_at >= start, Workspace.created_at < end)) or 0
    alone = db.scalar(select(func.count(User.id)).where(User.fitness_mode == "independent", User.created_at >= start,
                                                       User.created_at < end)) or 0
    people = next(c["people"] for c in site["clicks"] if c["name"] == "start_free")
    return [{"key": "visited", "label": "Visited repsi.app", "value": site["visitors"], "hint": None},
            {"key": "start_free", "label": "Pressed Start free", "value": people, "hint": None},
            {"key": "signed_up", "label": "Signed up", "value": gyms + alone, "hint": f"Gyms: {gyms}. Training alone: {alone}"},
            {"key": "paid", "label": "Paid for the first time", "value": _first_payments(db, start, end), "hint": None}]


def profit(db: Session, months: int = 6) -> list[dict]:
    """Newest month last. Messages are None for months before we began counting them, and then left out of the result."""
    out, start = [], _month(_now())
    for _ in range(months):
        end = _month(start + timedelta(days=32))
        money = platform_metrics.subscription_income(db, start, end)
        gemini, sms = ai_core.spend_inr(db, start, end), fast2sms_cost(db, start, end)["inr"]
        out.append({"month": start.strftime("%Y-%m"), "label": start.strftime("%b %Y"), "received_inr": money["inr"],
                    "other_currencies": money["other"], "gemini_inr": gemini, "messages_inr": sms,
                    "profit_inr": round(money["inr"] - gemini - (sms or 0.0), 2)})
        start = _month(start - timedelta(days=1))
    return out[::-1]


# ─── Alerts ───────────────────────────────────────────────────────────────

def alerts(db: Session) -> list[dict]:
    """What needs the owner now, from numbers we already hold (asks no provider). `episode` changes when it is news again."""
    out, now = [], _now()

    def add(key, title, detail, episode="on", severity="high"):
        out.append({"key": key, "title": title, "detail": detail, "episode": episode, "severity": severity})

    reading, low = fast2sms.last_reading(db), low_balance_inr(db)
    if fast2sms.configured() and reading is not None and reading.balance_inr < low:
        add("wallet_low", f"Fast2SMS wallet is low: ₹{reading.balance_inr:,.2f} left",
            "Top it up. When it is empty, WhatsApp sign-in codes stop.")
    budget, spent = ai_core.monthly_budget_inr(db), ai_core.month_spend_inr(db)
    if budget > 0 and spent >= budget * 0.8:
        full = spent >= budget
        add("ai_budget", f"Gemini has used {'all' if full else f'{spent / budget:.0%}'} of this month's ₹{budget:,.0f} limit",
            "AI now gives standard answers until next month, or until you raise the limit." if full else
            "At the limit, AI gives standard answers until next month.", f"{now:%Y-%m}:{100 if full else 80}", "high" if full else "normal")
    codes = _codes(db, now - timedelta(hours=1), now + timedelta(minutes=1))
    bad, tried = codes["failed"] + codes["unconfirmed"], sum(codes.values())
    if bad >= FAILED_CODES_MIN and bad >= tried * FAILED_CODES_SHARE:
        add("codes_failing", f"{bad} of {tried} WhatsApp codes failed in the last hour",
            "People may not be able to sign in with their phone. Check the Fast2SMS wallet and template.")
    return out


ALERT_KEYS = ("wallet_low", "ai_budget", "codes_failing")


def send_alerts(db: Session) -> int:
    """Tells each super admin who may see costs, once per episode, in the control center and by email."""
    from app.services.superadmin_rbac import PLATFORM, build_context

    now_on = {a["key"]: a for a in alerts(db)}
    fresh = []
    for key in ALERT_KEYS:
        row, alert = _row(db, f"alert_sent:{key}"), now_on.get(key)
        if alert is None:
            if row is not None and row.value and key != "ai_budget":  # over: the next time is news again
                row.value = None
        elif row is None or row.value != alert["episode"]:
            put(db, f"alert_sent:{key}", alert["episode"])
            fresh.append(alert)
    admins = []
    if fresh:
        for user in db.scalars(select(User).where(User.is_superadmin.is_(True), User.is_active.is_(True))):
            try:
                if build_context(db, user).has("analytics.read"):
                    admins.append(user)
            except Exception:  # a deactivated administrator
                continue
    for alert in fresh:
        for user in admins:
            db.add(Notification(workspace_id=PLATFORM, user_id=user.id, title=alert["title"][:255], message=alert["detail"],
                                action_url=PAGE, is_read=False))
    db.commit()  # marked as told before any email goes out, so a slow mail server can't cause a second round
    results = []
    for alert in fresh:
        for user in admins:
            if real_email(user.email):
                state, _ = send_notification_email(user.email, f"Repsi: {alert['title']}",
                                                   f"{alert['title']}.\n\n{alert['detail']}\n\nhttps://repsi.app{PAGE}\n")
                results.append({"sent": True, "failed": False}.get(state))
    for sent in results:
        message_log.record_email(db, "alert", sent)
    return len(fresh)


def run_checks(db: Session) -> dict:
    """The background job: read the wallet, tell the owner what needs them, and forget yesterday's visitors."""
    wallet = "not set up"
    if fast2sms.configured():
        try:
            wallet = f"{fast2sms.read_wallet(db).balance_inr:.2f}"
        except fast2sms.Fast2SmsError as exc:
            wallet = str(exc)
    return {"wallet": wallet, "alerts_sent": send_alerts(db), "visitors_forgotten": site_traffic.forget_visitors(db)}


# ─── The page ─────────────────────────────────────────────────────────────

def summary(db: Session, start: datetime, end: datetime) -> dict:
    """The cards on Home. Only numbers we already hold, so Home never waits for Fast2SMS."""
    reading, sent = fast2sms.last_reading(db), messages(db, start, end)
    return {"gemini": {"month_inr": ai_core.month_spend_inr(db), "month_budget_inr": ai_core.monthly_budget_inr(db)},
            "wallet": {"configured": fast2sms.configured(), "balance_inr": reading.balance_inr if reading else None,
                       "checked_at": reading.checked_at if reading else None, "low": any(a["key"] == "wallet_low" for a in alerts(db))},
            "messages": {"sent": sent["sent"], "failed": sent["failed"], "codes": sent["codes"]},
            "site": {**site_traffic.totals(db, start, end), "since": site_traffic.counting_since(db)}}


def report(db: Session, start: datetime, end: datetime, with_money: bool) -> dict:
    site = site_traffic.report(db, start, end)
    return {"range": {"start": start.strftime("%Y-%m-%d"), "end": (end - timedelta(days=1)).strftime("%Y-%m-%d")},
            "gemini": gemini_report(db, start, end), "fast2sms": fast2sms_report(db, start, end),
            "messages": messages(db, start, end), "site": site,
            "steps": [s for s in steps(db, start, end, site) if with_money or s["key"] != "paid"],
            "profit": profit(db) if with_money else None, "alerts": alerts(db)}
