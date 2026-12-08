"""
Super admin analytics computed from real rows (no sample data).

Definitions, so the numbers can be audited:
- last login  = newest AuthSession.created_at for the user; last active = newest AuthSession.last_used_at.
- active user in a window = at least one session used in that window (DAU/WAU/MAU use 1/7/30 days).
- individual user = users.fitness_mode == "independent"; gym owner = OWNER membership of any workspace.
- workouts = personal activity sessions + completed gym workout sessions linked to the user's member rows.
- retention(day N) = share of users registered in a cohort week whose sessions were used N+ days after sign-up.
- churn = gym subscriptions that ended (expired/cancelled/suspended) in the window / paid+ended at window start.
Timestamps are stored as naive UTC.
"""
from __future__ import annotations

import csv
import io
from datetime import datetime, timedelta, timezone
from typing import Any, Iterable, Optional

from sqlalchemy import and_, case, distinct, func, or_, select
from sqlalchemy.orm import Session

from app.models.auth import AuthSession
from app.models.billing import GymSubscription, PaymentStatus, SubscriptionPayment, SubscriptionPlan
from app.models.fitness import WorkoutSession
from app.models.member import Member
from app.models.personal import PersonalActivitySession
from app.models.platform_admin import PlatformAdminProfile, PlatformUserControl
from app.models.shop import SponsoredOffer, SponsoredOfferClick
from app.models.support import SupportTicket
from app.models.user import User, UserRole, Workspace, WorkspaceMember
from app.services import platform_metrics

PAID = platform_metrics.PAID_STATUSES


def now_utc() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def parse_day(value: Optional[str], default: datetime) -> datetime:
    if not value:
        return default
    try:
        return datetime.fromisoformat(value[:10])
    except ValueError:
        return default


def window(start: Optional[str], end: Optional[str], days: int = 30) -> tuple[datetime, datetime]:
    """[start, end) as naive UTC; `end` is inclusive of the given day."""
    end_dt = parse_day(end, now_utc().replace(hour=0, minute=0, second=0, microsecond=0)) + timedelta(days=1)
    start_dt = parse_day(start, end_dt - timedelta(days=days))
    if start_dt >= end_dt:
        start_dt = end_dt - timedelta(days=1)
    return start_dt, end_dt


def _day_counts(db: Session, col, start: datetime, end: datetime, *where) -> dict[str, int]:
    rows = db.execute(select(func.date(col), func.count()).where(col >= start, col < end, *where)
                      .group_by(func.date(col))).all()
    return {str(d)[:10]: int(c) for d, c in rows}


def _series(counts: dict[str, int], start: datetime, end: datetime) -> list[dict]:
    out, day = [], start
    while day < end:
        k = day.strftime("%Y-%m-%d")
        out.append({"date": k, "value": counts.get(k, 0)})
        day += timedelta(days=1)
    return out


def _active_users_between(db: Session, start: datetime, end: datetime) -> int:
    return db.scalar(select(func.count(distinct(AuthSession.user_id))).where(
        AuthSession.last_used_at >= start, AuthSession.last_used_at < end)) or 0


# ─── Overview ─────────────────────────────────────────────────────────────

def overview(db: Session, start: datetime, end: datetime) -> dict:
    now = now_utc()
    today = now.replace(hour=0, minute=0, second=0, microsecond=0)
    week = today - timedelta(days=today.weekday())
    month = today.replace(day=1)

    total_users = db.scalar(select(func.count(User.id))) or 0
    deleted = db.scalar(select(func.count(PlatformUserControl.id)).where(PlatformUserControl.status == "deleted")) or 0
    active_30 = _active_users_between(db, now - timedelta(days=30), now + timedelta(days=1))
    active_range = _active_users_between(db, start, end)

    def new_since(since: datetime) -> int:
        return db.scalar(select(func.count(User.id)).where(User.created_at >= since)) or 0

    owner_count = db.scalar(select(func.count(distinct(WorkspaceMember.user_id))).where(
        WorkspaceMember.role == UserRole.OWNER)) or 0
    gyms_total = db.scalar(select(func.count(Workspace.id))) or 0
    gyms_active = db.scalar(select(func.count(Workspace.id)).where(Workspace.is_active.is_(True))) or 0
    individuals = db.scalar(select(func.count(User.id)).where(User.fitness_mode == "independent")) or 0

    status_counts = {platform_metrics._status(k): int(v) for k, v in db.execute(
        select(GymSubscription.status, func.count(GymSubscription.id)).group_by(GymSubscription.status)).all()}
    mrr = 0.0
    for sub, plan in db.execute(select(GymSubscription, SubscriptionPlan).join(
            SubscriptionPlan, SubscriptionPlan.id == GymSubscription.plan_id)
            .where(GymSubscription.status.in_(PAID))).all():
        mrr += platform_metrics.subscription_mrr(sub, plan)
    revenue_total = db.scalar(select(func.coalesce(func.sum(SubscriptionPayment.amount), 0.0)).where(
        SubscriptionPayment.status == PaymentStatus.SUCCESS)) or 0.0
    revenue_range = db.scalar(select(func.coalesce(func.sum(SubscriptionPayment.amount), 0.0)).where(
        SubscriptionPayment.status == PaymentStatus.SUCCESS, SubscriptionPayment.created_at >= start,
        SubscriptionPayment.created_at < end)) or 0.0

    clicks_total = db.scalar(select(func.count(SponsoredOfferClick.id))) or 0
    clicks_range = db.scalar(select(func.count(SponsoredOfferClick.id)).where(
        SponsoredOfferClick.created_at >= start, SponsoredOfferClick.created_at < end)) or 0
    conversions, commission = db.execute(select(func.coalesce(func.sum(SponsoredOffer.conversions), 0),
                                                func.coalesce(func.sum(SponsoredOffer.commission_total), 0.0))).one()
    tickets = dict(db.execute(select(SupportTicket.status, func.count(SupportTicket.id))
                              .group_by(SupportTicket.status)).all())

    reg = _series(_day_counts(db, User.created_at, start, end), start, end)
    act = _series(_day_counts(db, AuthSession.last_used_at, start, end), start, end)
    gyms = _series(_day_counts(db, Workspace.created_at, start, end), start, end)
    return {
        "range": {"start": start.strftime("%Y-%m-%d"), "end": (end - timedelta(days=1)).strftime("%Y-%m-%d")},
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "users": {
            "total": total_users, "active_30d": active_30, "inactive_30d": max(total_users - active_30, 0),
            "active_in_range": active_range, "deleted": deleted,
            "new_today": new_since(today), "new_this_week": new_since(week), "new_this_month": new_since(month),
            "new_in_range": sum(p["value"] for p in reg),
            "gym_owners": owner_count, "individual": individuals,
        },
        "gyms": {"total": gyms_total, "active": gyms_active, "suspended": gyms_total - gyms_active,
                 "new_in_range": sum(p["value"] for p in gyms)},
        "subscriptions": {
            "total": sum(status_counts.values()),
            "active": sum(status_counts.get(s, 0) for s in PAID), "trialing": status_counts.get("trialing", 0),
            "expired": status_counts.get("expired", 0),
            "cancelled": status_counts.get("cancelled", 0) + status_counts.get("canceled", 0),
            "by_status": status_counts,
        },
        "revenue": {"total": round(float(revenue_total), 2), "in_range": round(float(revenue_range), 2),
                    "mrr": round(mrr, 2), "currency": "INR"},
        "affiliate": {"clicks_total": clicks_total, "clicks_in_range": clicks_range,
                      "conversions": int(conversions or 0), "commission_total": round(float(commission or 0), 2)},
        "shop": {"products_listed": db.scalar(select(func.count(SponsoredOffer.id)).where(
            SponsoredOffer.is_active.is_(True), SponsoredOffer.approval_status == "approved")) or 0,
                 "products_total": db.scalar(select(func.count(SponsoredOffer.id))) or 0},
        "support": {"total": sum(tickets.values()), "open": tickets.get("open", 0) + tickets.get("in_progress", 0)
                    + tickets.get("waiting_on_customer", 0), "by_status": tickets},
        "charts": {"registrations": reg, "active_users": act, "new_gyms": gyms},
    }


# ─── Per-user facts (batched) ─────────────────────────────────────────────

def user_facts(db: Session, users: list[User]) -> dict[str, dict]:
    """Last login/active, total workouts, mode, subscription status and moderation state for a page of users."""
    ids = [u.id for u in users]
    if not ids:
        return {}
    sess = {r[0]: (r[1], r[2]) for r in db.execute(
        select(AuthSession.user_id, func.max(AuthSession.created_at), func.max(AuthSession.last_used_at))
        .where(AuthSession.user_id.in_(ids)).group_by(AuthSession.user_id)).all()}
    personal = dict(db.execute(select(PersonalActivitySession.user_id, func.count(PersonalActivitySession.id))
                               .where(PersonalActivitySession.user_id.in_(ids))
                               .group_by(PersonalActivitySession.user_id)).all())
    gym_workouts = dict(db.execute(
        select(Member.user_id, func.count(WorkoutSession.id))
        .join(WorkoutSession, WorkoutSession.member_id == Member.id)
        .where(Member.user_id.in_(ids), WorkoutSession.status == "completed").group_by(Member.user_id)).all())
    controls = {c.user_id: c for c in db.scalars(select(PlatformUserControl).where(PlatformUserControl.user_id.in_(ids)))}
    memberships: dict[str, list[tuple]] = {}
    for uid, role, ws_id, ws_name, slug in db.execute(
            select(WorkspaceMember.user_id, WorkspaceMember.role, Workspace.id, Workspace.name, Workspace.slug)
            .join(Workspace, Workspace.id == WorkspaceMember.workspace_id)
            .where(WorkspaceMember.user_id.in_(ids), WorkspaceMember.is_active.is_(True))
            .order_by(WorkspaceMember.created_at)).all():
        memberships.setdefault(uid, []).append((role, ws_id, ws_name, slug))
    ws_ids = {m[1] for ms in memberships.values() for m in ms}
    sub_status = {r[0]: platform_metrics._status(r[1]) for r in db.execute(
        select(GymSubscription.workspace_id, GymSubscription.status).where(GymSubscription.workspace_id.in_(ws_ids))).all()} if ws_ids else {}
    admin_profiles = set(db.scalars(select(PlatformAdminProfile.user_id).where(PlatformAdminProfile.user_id.in_(ids))))
    out = {}
    for u in users:
        ms = memberships.get(u.id, [])
        ctl = controls.get(u.id)
        role = "SUPER_ADMIN" if u.is_superadmin else (ms[0][0].value if ms else "USER")
        owner_ws = next((m for m in ms if m[0] == UserRole.OWNER), None)
        mode = "gym" if ms else ("individual" if u.fitness_mode == "independent" else "unassigned")
        status = ctl.status if ctl else "active"
        if status == "active" and not u.is_active:
            status = "suspended"
        last_login, last_active = sess.get(u.id, (None, None))
        out[u.id] = {
            "role": role, "mode": mode,
            "account_type": ("super_admin" if u.is_superadmin else "gym_owner" if owner_ws else
                             "gym_member_or_staff" if ms else "individual" if u.fitness_mode == "independent" else "user"),
            "gym_name": (owner_ws or (ms[0] if ms else (None, None, None, None)))[2] if ms else None,
            "workspace_id": (owner_ws or ms[0])[1] if ms else None,
            "subscription_status": sub_status.get((owner_ws or (ms[0] if ms else (None,) * 4))[1]) if ms else None,
            "last_login": last_login, "last_active": last_active,
            "total_workouts": int(personal.get(u.id, 0)) + int(gym_workouts.get(u.id, 0)),
            "status": status, "status_reason": ctl.status_reason if ctl else None,
            "admin_verified": bool(ctl.admin_verified) if ctl else False,
            "is_admin": u.id in admin_profiles or bool(u.is_superadmin),
        }
    return out


# ─── Segments ─────────────────────────────────────────────────────────────

SEGMENTS = {
    "inactive_7": "No sign-in activity for 7+ days",
    "inactive_30": "No sign-in activity for 30+ days",
    "inactive_90": "No sign-in activity for 90+ days",
    "never_onboarded": "Registered but never completed onboarding",
    "stopped_workouts": "Logged workouts before, none in the last 30 days",
    "failed_payments": "Gym owners with a failed subscription payment in the last 30 days",
}


def segment_user_ids(db: Session, kind: str, limit: int = 5000) -> list[str]:
    now = now_utc()
    base_users = select(User.id).where(User.is_superadmin.is_(False))

    def inactive(days: int):
        cutoff = now - timedelta(days=days)
        last = select(AuthSession.user_id.label("uid"), func.max(AuthSession.last_used_at).label("last")).group_by(
            AuthSession.user_id).subquery()
        q = (select(User.id).outerjoin(last, last.c.uid == User.id)
             .where(User.is_superadmin.is_(False), User.is_active.is_(True), User.created_at < cutoff,
                    or_(last.c.last.is_(None), last.c.last < cutoff)))
        return [r[0] for r in db.execute(q.limit(limit)).all()]

    if kind in ("inactive_7", "inactive_30", "inactive_90"):
        return inactive(int(kind.split("_")[1]))
    if kind == "never_onboarded":
        no_ws = ~User.id.in_(select(WorkspaceMember.user_id))
        owners_pending = User.id.in_(select(WorkspaceMember.user_id).join(
            Workspace, Workspace.id == WorkspaceMember.workspace_id).where(
            WorkspaceMember.role == UserRole.OWNER, Workspace.onboarding_completed.is_(False)))
        q = select(User.id).where(User.is_superadmin.is_(False), User.is_active.is_(True),
                                  or_(and_(no_ws, or_(User.fitness_mode.is_(None), User.fitness_mode != "independent")),
                                      owners_pending))
        return [r[0] for r in db.execute(q.limit(limit)).all()]
    if kind == "stopped_workouts":
        cutoff = now - timedelta(days=30)
        ever = select(PersonalActivitySession.user_id).group_by(PersonalActivitySession.user_id)
        recent = select(PersonalActivitySession.user_id).where(PersonalActivitySession.started_at >= cutoff)
        q = select(User.id).where(User.id.in_(ever), ~User.id.in_(recent), User.is_active.is_(True))
        return [r[0] for r in db.execute(q.limit(limit)).all()]
    if kind == "failed_payments":
        since = now - timedelta(days=30)
        failed_ws = select(SubscriptionPayment.workspace_id).where(
            SubscriptionPayment.status == PaymentStatus.FAILED, SubscriptionPayment.created_at >= since)
        q = select(distinct(WorkspaceMember.user_id)).where(WorkspaceMember.role == UserRole.OWNER,
                                                           WorkspaceMember.workspace_id.in_(failed_ws))
        return [r[0] for r in db.execute(q.limit(limit)).all()]
    raise ValueError(kind)


# ─── Analytics module ─────────────────────────────────────────────────────

def analytics(db: Session, start: datetime, end: datetime) -> dict:
    now = now_utc()
    days = max((end - start).days, 1)
    dau = _active_users_between(db, now - timedelta(days=1), now + timedelta(days=1))
    wau = _active_users_between(db, now - timedelta(days=7), now + timedelta(days=1))
    mau = _active_users_between(db, now - timedelta(days=30), now + timedelta(days=1))

    # Daily active users across the window (distinct users per day of last use).
    dau_rows = db.execute(select(func.date(AuthSession.last_used_at), func.count(distinct(AuthSession.user_id)))
                          .where(AuthSession.last_used_at >= start, AuthSession.last_used_at < end)
                          .group_by(func.date(AuthSession.last_used_at))).all()
    dau_series = _series({str(d)[:10]: int(c) for d, c in dau_rows}, start, end)

    registrations = _series(_day_counts(db, User.created_at, start, end), start, end)
    gym_growth = _series(_day_counts(db, Workspace.created_at, start, end), start, end)
    workouts_personal = _day_counts(db, PersonalActivitySession.started_at, start, end)
    workouts_gym = _day_counts(db, WorkoutSession.started_at, start, end, WorkoutSession.status == "completed")
    workouts = _series({k: workouts_personal.get(k, 0) + workouts_gym.get(k, 0)
                        for k in set(workouts_personal) | set(workouts_gym)}, start, end)

    # Retention: weekly cohorts registered in the window, share still active N days after sign-up.
    cohorts = []
    week = start
    while week < end and len(cohorts) < 12:
        nxt = min(week + timedelta(days=7), end)
        ids = [r[0] for r in db.execute(select(User.id).where(User.created_at >= week, User.created_at < nxt,
                                                              User.is_superadmin.is_(False))).all()]
        row: dict[str, Any] = {"cohort": week.strftime("%Y-%m-%d"), "users": len(ids)}
        for n in (1, 7, 30):
            if not ids:
                row[f"d{n}"] = None
                continue
            if week + timedelta(days=n) > now:
                row[f"d{n}"] = None  # the cohort is too young to measure
                continue
            retained = db.scalar(
                select(func.count(distinct(AuthSession.user_id)))
                .join(User, User.id == AuthSession.user_id)
                .where(AuthSession.user_id.in_(ids), AuthSession.last_used_at >= User.created_at + timedelta(days=n))) or 0
            row[f"d{n}"] = round(100.0 * retained / len(ids), 1)
        cohorts.append(row)
        week = nxt

    # Subscription conversion & churn.
    trial_total = db.scalar(select(func.count(GymSubscription.id)).where(GymSubscription.trial_started_at.is_not(None))) or 0
    converted = db.scalar(select(func.count(GymSubscription.id)).where(GymSubscription.trial_converted_at.is_not(None))) or 0
    paid_now = db.scalar(select(func.count(GymSubscription.id)).where(GymSubscription.status.in_(PAID))) or 0
    ended = db.scalar(select(func.count(GymSubscription.id)).where(
        GymSubscription.status.in_(("expired", "cancelled", "canceled", "suspended")),
        GymSubscription.updated_at >= start, GymSubscription.updated_at < end)) or 0
    base = paid_now + ended
    churn_rate = round(100.0 * ended / base, 1) if base else 0.0

    revenue_months = platform_metrics.revenue_by_month(db, 12)
    clicks = _series(_day_counts(db, SponsoredOfferClick.created_at, start, end), start, end)
    clicks_total = sum(p["value"] for p in clicks)
    conversions, commission = db.execute(select(func.coalesce(func.sum(SponsoredOffer.conversions), 0),
                                                func.coalesce(func.sum(SponsoredOffer.commission_total), 0.0))).one()
    top_offers = db.execute(
        select(SponsoredOffer.title, SponsoredOffer.merchant, func.count(SponsoredOfferClick.id).label("c"))
        .join(SponsoredOfferClick, SponsoredOfferClick.offer_id == SponsoredOffer.id)
        .where(SponsoredOfferClick.created_at >= start, SponsoredOfferClick.created_at < end)
        .group_by(SponsoredOffer.id, SponsoredOffer.title, SponsoredOffer.merchant).order_by(func.count(SponsoredOfferClick.id).desc()).limit(8)).all()

    # Most-used features: distinct users and events per feature in the window.
    from app.models.ai import AiUsageLog
    from app.models.attendance import Attendance
    from app.models.personal import PersonalFoodLog, PersonalWaterLog, PersonalMeasurement

    def feature(label, model, user_col, time_col, *where):
        users_n, events = db.execute(select(func.count(distinct(user_col)), func.count()).where(
            time_col >= start, time_col < end, *where)).one()
        return {"feature": label, "users": int(users_n or 0), "events": int(events or 0)}

    features = [
        feature("Workout logging", PersonalActivitySession, PersonalActivitySession.user_id, PersonalActivitySession.started_at),
        feature("Gym workout sessions", WorkoutSession, WorkoutSession.performed_by_user_id, WorkoutSession.started_at),
        feature("Food diary", PersonalFoodLog, PersonalFoodLog.user_id, PersonalFoodLog.created_at),
        feature("Water tracking", PersonalWaterLog, PersonalWaterLog.user_id, PersonalWaterLog.created_at),
        feature("Body measurements", PersonalMeasurement, PersonalMeasurement.user_id, PersonalMeasurement.created_at),
        feature("AI assistant", AiUsageLog, AiUsageLog.user_id, AiUsageLog.created_at, AiUsageLog.status.in_(("ok", "cached", "kb", "rules"))),
        feature("Gym check-ins", Attendance, Attendance.member_id, Attendance.check_in_time),
        feature("Shop clicks", SponsoredOfferClick, SponsoredOfferClick.offer_id, SponsoredOfferClick.created_at),
    ]
    features.sort(key=lambda f: -f["events"])

    engagement_active = _active_users_between(db, start, end)
    total_users = db.scalar(select(func.count(User.id))) or 0
    return {
        "range": {"start": start.strftime("%Y-%m-%d"), "end": (end - timedelta(days=1)).strftime("%Y-%m-%d"), "days": days},
        "active_users": {"dau": dau, "wau": wau, "mau": mau, "stickiness_pct": round(100.0 * dau / mau, 1) if mau else 0.0,
                         "series": dau_series},
        "registrations": {"total": sum(p["value"] for p in registrations), "series": registrations},
        "engagement": {"active_in_range": engagement_active, "total_users": total_users,
                       "engagement_rate_pct": round(100.0 * engagement_active / total_users, 1) if total_users else 0.0,
                       "workouts_in_range": sum(p["value"] for p in workouts), "workouts_series": workouts},
        "retention": cohorts,
        "gym_growth": {"new_in_range": sum(p["value"] for p in gym_growth), "series": gym_growth,
                       "total": db.scalar(select(func.count(Workspace.id))) or 0},
        "subscription_conversion": {"trials_started": trial_total, "converted": converted,
                                    "conversion_pct": round(100.0 * converted / trial_total, 1) if trial_total else 0.0,
                                    "paid_now": paid_now},
        "revenue_trend": revenue_months,
        "affiliate": {"clicks": clicks_total, "series": clicks, "conversions": int(conversions or 0),
                      "commission_total": round(float(commission or 0), 2),
                      "top_products": [{"title": t, "merchant": m, "clicks": int(c)} for t, m, c in top_offers]},
        "features": features,
        "churn": {"ended_in_range": ended, "paid_now": paid_now, "churn_rate_pct": churn_rate},
        "inactive": {k: len(segment_user_ids(db, k, 100000)) for k in ("inactive_7", "inactive_30", "inactive_90")},
    }


def analytics_tables(data: dict) -> dict[str, list[list]]:
    """Flattens analytics() into named tables for CSV/Excel export."""
    t: dict[str, list[list]] = {}
    t["Daily active users"] = [["Date", "Active users"]] + [[p["date"], p["value"]] for p in data["active_users"]["series"]]
    t["Registrations"] = [["Date", "New users"]] + [[p["date"], p["value"]] for p in data["registrations"]["series"]]
    t["Workouts"] = [["Date", "Workouts"]] + [[p["date"], p["value"]] for p in data["engagement"]["workouts_series"]]
    t["Gym growth"] = [["Date", "New gyms"]] + [[p["date"], p["value"]] for p in data["gym_growth"]["series"]]
    t["Retention"] = [["Cohort week", "Users", "Day 1 %", "Day 7 %", "Day 30 %"]] + [
        [c["cohort"], c["users"], c["d1"], c["d7"], c["d30"]] for c in data["retention"]]
    t["Revenue"] = [["Month", "Collected (INR)", "Payments", "Failed"]] + [
        [m["month"], m["collected"], m["payments"], m["failed_payments"]] for m in data["revenue_trend"]]
    t["Features"] = [["Feature", "Users", "Events"]] + [[f["feature"], f["users"], f["events"]] for f in data["features"]]
    t["Affiliate"] = [["Product", "Merchant", "Clicks"]] + [[p["title"], p["merchant"], p["clicks"]] for p in data["affiliate"]["top_products"]]
    return t


def csv_text(rows: Iterable[Iterable]) -> str:
    buf = io.StringIO()
    w = csv.writer(buf)
    for r in rows:
        # Neutralise spreadsheet formula injection from user-controlled text.
        w.writerow([("'" + v) if isinstance(v, str) and v[:1] in ("=", "+", "-", "@") else v for v in r])
    return buf.getvalue()


def xlsx_bytes(tables: dict[str, list[list]]) -> bytes:
    from openpyxl import Workbook

    wb = Workbook()
    wb.remove(wb.active)
    for name, rows in tables.items():
        ws = wb.create_sheet(name[:31])
        for r in rows:
            ws.append([("'" + v) if isinstance(v, str) and v[:1] in ("=", "+", "-", "@") else v for v in r])
    out = io.BytesIO()
    wb.save(out)
    return out.getvalue()
