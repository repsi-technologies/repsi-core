"""
Super admin platform modules: overview, tasks, analytics (+export), gym operations, feature flags,
system settings, maintenance mode and platform health.
"""
import hashlib
import os
import platform as py_platform
import shutil
import sys
import time
from datetime import datetime, timedelta, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from pydantic import BaseModel, Field, field_validator
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.database import get_db
from app.core.rate_limit import enforce_rate_limit
from app.middleware.tenant import TenantContext, get_current_tenant
from app.models.billing import GymSubscription, PaymentStatus, SubscriptionPayment
from app.models.finance import Payment
from app.models.jobs import JobRun
from app.models.member import Member
from app.models.platform_admin import (
    PlatformCampaignRecipient, PlatformFeatureChange, PlatformFeatureFlag, PlatformFeatureOverride, PlatformGymState,
    PlatformSetting,
)
from app.models.shop import SponsoredOffer
from app.models.site_content import SiteMessage
from app.models.support import SupportTicket
from app.models.trainer import Trainer
from app.models.user import User, UserRole, Workspace, WorkspaceMember
from app.services import fast2sms, lifetime_free, payment_check, platform_costs
from app.services import platform_analytics as pa
from app.services import platform_metrics
from app.services import superadmin_rbac as rbac
from app.services.superadmin_rbac import AdminContext, audit, require

router = APIRouter(prefix="/superadmin/control", tags=["Super Admin · Control center"])
gyms_router = APIRouter(prefix="/superadmin/gym-ops", tags=["Super Admin · Gyms"])
features_router = APIRouter(prefix="/superadmin/features", tags=["Super Admin · Features"])
system_router = APIRouter(prefix="/superadmin/system", tags=["Super Admin · System"])
public_router = APIRouter(prefix="/public", tags=["Public"])
feature_eval_router = APIRouter(prefix="/features", tags=["Features"])

STARTED_AT = time.time()


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


# ─── Overview, tasks, analytics ───────────────────────────────────────────

@router.get("/overview")
def overview(start: Optional[str] = None, end: Optional[str] = None, ctx: AdminContext = Depends(require("overview.read")),
             db: Session = Depends(get_db)):
    s, e = pa.window(start, end, 30)
    return pa.overview(db, s, e)


@router.get("/tasks")
def tasks(ctx: AdminContext = Depends(require("overview.read")), db: Session = Depends(get_db)):
    """Work waiting for an administrator, computed live. Only what this admin may act on is returned."""
    now = _now()
    out = []

    def add(key, label, count, href, perm, items=None, severity="normal"):
        if ctx.has(perm):
            out.append({"key": key, "label": label, "count": int(count), "href": href, "severity": severity, "items": items or []})

    pending = db.execute(select(Workspace.id, Workspace.name, PlatformGymState.created_at).join(
        PlatformGymState, PlatformGymState.workspace_id == Workspace.id).where(PlatformGymState.approval_status == "pending")
        .order_by(PlatformGymState.created_at).limit(5)).all()
    pending_n = db.scalar(select(func.count(PlatformGymState.id)).where(PlatformGymState.approval_status == "pending")) or 0
    add("gym_approvals", "Gym registrations waiting for approval", pending_n, "/superadmin/gyms", "gyms.read",
        [{"id": i, "title": n} for i, n, _ in pending], "high" if pending_n else "normal")
    open_t = db.execute(select(SupportTicket.id, SupportTicket.number, SupportTicket.subject, SupportTicket.priority).where(
        SupportTicket.status.in_(("open", "in_progress"))).order_by(SupportTicket.created_at).limit(5)).all()
    open_n = db.scalar(select(func.count(SupportTicket.id)).where(SupportTicket.status.in_(("open", "in_progress")))) or 0
    urgent = db.scalar(select(func.count(SupportTicket.id)).where(SupportTicket.status.in_(("open", "in_progress")),
                                                                  SupportTicket.priority == "urgent")) or 0
    add("tickets", "Unresolved support tickets", open_n, "/superadmin/support", "support.read",
        [{"id": i, "title": f"{n}: {s}"} for i, n, s, _ in open_t], "high" if urgent else "normal")
    failed = db.execute(select(SubscriptionPayment.id, SubscriptionPayment.amount, SubscriptionPayment.workspace_id).where(
        SubscriptionPayment.status == PaymentStatus.FAILED, SubscriptionPayment.created_at >= now - timedelta(days=7))
        .order_by(SubscriptionPayment.created_at.desc()).limit(5)).all()
    failed_n = db.scalar(select(func.count(SubscriptionPayment.id)).where(
        SubscriptionPayment.status == PaymentStatus.FAILED, SubscriptionPayment.created_at >= now - timedelta(days=7))) or 0
    add("failed_payments", "Failed subscription payments (7 days)", failed_n, "/superadmin/payments", "billing.read",
        [{"id": i, "title": f"{a:.2f} INR"} for i, a, _ in failed], "high" if failed_n else "normal")
    exp_n = db.scalar(select(func.count(GymSubscription.id)).where(
        GymSubscription.status.in_(platform_metrics.PAID_STATUSES), GymSubscription.current_period_end.is_not(None),
        GymSubscription.current_period_end >= now, GymSubscription.current_period_end <= now + timedelta(days=7))) or 0
    trial_n = db.scalar(select(func.count(GymSubscription.id)).where(
        GymSubscription.status == "trialing", GymSubscription.trial_ends_at.is_not(None),
        GymSubscription.trial_ends_at >= now, GymSubscription.trial_ends_at <= now + timedelta(days=3))) or 0
    add("expirations", "Subscriptions expiring within 7 days", exp_n, "/superadmin/subscriptions", "billing.read")
    add("trial_endings", "Trials ending within 3 days", trial_n, "/superadmin/subscriptions", "billing.read")
    prod_n = db.scalar(select(func.count(SponsoredOffer.id)).where(SponsoredOffer.approval_status == "pending")) or 0
    prods = db.execute(select(SponsoredOffer.id, SponsoredOffer.title).where(SponsoredOffer.approval_status == "pending").limit(5)).all()
    add("product_approvals", "Shop products waiting for approval", prod_n, "/superadmin/shop", "shop.approve",
        [{"id": i, "title": t} for i, t in prods], "high" if prod_n else "normal")
    new_n = db.scalar(select(func.count(SiteMessage.id)).where(SiteMessage.status == "new")) or 0
    news = db.execute(select(SiteMessage.id, SiteMessage.name, SiteMessage.subject).where(SiteMessage.status == "new")
                      .order_by(SiteMessage.created_at).limit(5)).all()
    add("site_messages", "New messages from the website", new_n, "/superadmin/inbox", "support.read",
        [{"id": i, "title": f"{n}: {s}" if s else n} for i, n, s in news], "high" if new_n else "normal")
    for a in platform_costs.alerts(db):
        add(a["key"], a["title"], 1, platform_costs.PAGE, "analytics.read", [{"id": a["key"], "title": a["detail"]}], a["severity"])
    return {"tasks": out, "total": sum(t["count"] for t in out)}


# ─── Costs and traffic ────────────────────────────────────────────────────

@router.get("/costs")
def costs(start: Optional[str] = None, end: Optional[str] = None, ctx: AdminContext = Depends(require("analytics.read")),
          db: Session = Depends(get_db)):
    """Gemini, Fast2SMS, messages and repsi.app visits. Money received is left out without billing.read."""
    s, e = pa.window(start, end, 30)
    if (e - s).days > 366:
        raise HTTPException(status_code=422, detail="Choose a year or less.")
    return platform_costs.report(db, s, e, ctx.has("billing.read"))


@router.get("/costs/summary")
def costs_summary(start: Optional[str] = None, end: Optional[str] = None, ctx: AdminContext = Depends(require("analytics.read")),
                  db: Session = Depends(get_db)):
    s, e = pa.window(start, end, 30)
    return platform_costs.summary(db, s, e)


@router.post("/costs/wallet")
def check_wallet(ctx: AdminContext = Depends(require("analytics.read")), db: Session = Depends(get_db)):
    """Asks Fast2SMS for the balance now."""
    enforce_rate_limit(f"wallet-check:{ctx.id}", 6, 60)
    return fast2sms.wallet(db, force=True)


class CostSettings(BaseModel):
    # Only the keys sent change; null clears the rate, so the cost comes from the wallet again.
    rate_inr: Optional[float] = Field(default=None, ge=0, le=100)
    low_balance_inr: Optional[float] = Field(default=None, ge=0, le=1_000_000)


@router.put("/costs/settings")
def put_cost_settings(body: CostSettings, ctx: AdminContext = Depends(require("settings.write")), db: Session = Depends(get_db)):
    now = lambda: {"rate_inr": platform_costs.rate_inr(db), "low_balance_inr": platform_costs.low_balance_inr(db)}  # noqa: E731
    before = now()
    for field, key in (("rate_inr", platform_costs.RATE), ("low_balance_inr", platform_costs.LOW_BALANCE)):
        if field in body.model_fields_set:
            value = getattr(body, field)
            platform_costs.put(db, key, None if value is None else str(value), ctx.id)
    db.flush()
    after = now()
    audit(db, ctx, "SETTINGS_CHANGED", resource_type="settings", before=before, after=after)
    db.commit()
    return after


@router.get("/gyms-to-call")
def gyms_to_call(limit: int = Query(50, ge=1, le=500), ctx: AdminContext = Depends(require("gyms.read")), db: Session = Depends(get_db)):
    """Gyms that look stuck or about to leave, worst first, with why and who to call. Computed live; nothing is stored."""
    from app.models.attendance import Attendance

    now = _now()
    gyms = db.scalars(select(Workspace).where(Workspace.is_active.is_(True))).all()
    members = dict(db.execute(select(Member.workspace_id, func.count(Member.id)).group_by(Member.workspace_id)).all())
    visits = dict(db.execute(select(Attendance.workspace_id, func.max(Attendance.check_in_time)).group_by(Attendance.workspace_id)).all())
    subs = {x.workspace_id: x for x in db.scalars(select(GymSubscription))}
    unapproved = set(db.scalars(select(PlatformGymState.workspace_id).where(PlatformGymState.approval_status != "approved")))
    naive = lambda d: d.replace(tzinfo=None) if d and d.tzinfo else d  # noqa: E731
    out = []
    for ws in gyms:
        if ws.id in unapproved:
            continue
        reasons, age = [], (now - naive(ws.created_at)).days
        sub, count, last = subs.get(ws.id), members.get(ws.id, 0), naive(visits.get(ws.id))
        state = platform_metrics._status(sub.status) if sub else None
        ends = naive(sub.trial_ends_at) if sub else None
        if state in ("expired", "past_due", "grace_period") and not lifetime_free.is_lifetime_free(sub):
            reasons.append((3, "plan_ended", "Their plan has ended" if state == "expired" else "Their last payment is overdue"))
        elif state == "trialing" and ends and now <= ends <= now + timedelta(days=5):
            left = (ends - now).days
            reasons.append((2, "trial_ending", "Trial ends within a day" if left < 1 else f"Trial ends in {left} day{'s' if left > 1 else ''}"))
        if count == 0 and age >= 3:
            reasons.append((1, "no_members", f"No members added in {age} days"))
        elif count and last is None and age >= 7:
            reasons.append((1, "no_checkins", "Has members but no check-ins yet"))
        elif last and (now - last).days >= 14:
            reasons.append((2, "quiet", f"No check-ins for {(now - last).days} days"))
        if reasons:
            reasons.sort(reverse=True)
            out.append((-sum(r[0] for r in reasons), -count, ws, reasons, count, last))
    out.sort(key=lambda r: (r[0], r[1], r[2].name or ""))
    top = out[:limit]
    owners = {}
    for wid, name, email, phone in db.execute(select(WorkspaceMember.workspace_id, User.full_name, User.email, User.phone_e164).join(
            User, User.id == WorkspaceMember.user_id).where(WorkspaceMember.role == UserRole.OWNER, WorkspaceMember.is_active.is_(True),
                                                           WorkspaceMember.workspace_id.in_([r[2].id for r in top] or ["-"]))
            .order_by(WorkspaceMember.created_at)):
        owners.setdefault(wid, (name, email, phone))
    return {"total": len(out), "items": [
        {"id": ws.id, "name": ws.name, "city": ws.city, "members": count, "last_check_in": last,
         "owner_name": owners.get(ws.id, (None,) * 3)[0], "email": owners.get(ws.id, (None,) * 3)[1] or ws.email,
         "phone": owners.get(ws.id, (None,) * 3)[2] or ws.phone, "reasons": [{"key": k, "text": t} for _, k, t in reasons]}
        for _, _, ws, reasons, count, last in top]}


@router.get("/analytics")
def analytics(start: Optional[str] = None, end: Optional[str] = None, ctx: AdminContext = Depends(require("analytics.read")),
              db: Session = Depends(get_db)):
    s, e = pa.window(start, end, 30)
    return pa.analytics(db, s, e)


@router.get("/analytics/export")
def analytics_export(format: Literal["csv", "xlsx"] = "csv", table: Optional[str] = None, start: Optional[str] = None,
                     end: Optional[str] = None, ctx: AdminContext = Depends(require("analytics.read", "analytics.export")),
                     db: Session = Depends(get_db)):
    s, e = pa.window(start, end, 30)
    tables = pa.analytics_tables(pa.analytics(db, s, e))
    if table:
        if table not in tables:
            raise HTTPException(status_code=404, detail=f"Unknown table. Choose from: {', '.join(tables)}")
        tables = {table: tables[table]}
    audit(db, ctx, "ANALYTICS_EXPORTED", resource_type="analytics", note=f"{format}: {', '.join(tables)}")
    db.commit()
    if format == "xlsx":
        return Response(pa.xlsx_bytes(tables), media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                        headers={"Content-Disposition": 'attachment; filename="repsi-analytics.xlsx"'})
    rows = []
    for name, t in tables.items():
        rows += [[name]] + t + [[]]
    return Response(pa.csv_text(rows), media_type="text/csv", headers={"Content-Disposition": 'attachment; filename="repsi-analytics.csv"'})


# ─── Gym operations ───────────────────────────────────────────────────────

class GymEdit(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=255)
    email: Optional[str] = Field(default=None, max_length=255)
    phone: Optional[str] = Field(default=None, max_length=50)
    city: Optional[str] = Field(default=None, max_length=100)
    gym_type: Optional[str] = Field(default=None, max_length=100)


class ApprovalBody(BaseModel):
    decision: Literal["approve", "reject", "pending"]
    reason: Optional[str] = Field(default=None, max_length=500)


class LifetimeFreeBody(BaseModel):
    enabled: bool
    reason: str = Field(min_length=3, max_length=500)


def _gym(db: Session, gym_id: str) -> Workspace:
    ws = db.get(Workspace, gym_id)
    if ws is None:
        raise HTTPException(status_code=404, detail="Gym not found.")
    return ws


@gyms_router.get("/approvals")
def approvals(status: Literal["pending", "approved", "rejected"] = "pending", limit: int = Query(50, ge=1, le=200),
              ctx: AdminContext = Depends(require("gyms.read")), db: Session = Depends(get_db)):
    rows = db.execute(select(Workspace, PlatformGymState).join(PlatformGymState, PlatformGymState.workspace_id == Workspace.id)
                      .where(PlatformGymState.approval_status == status).order_by(PlatformGymState.updated_at.desc()).limit(limit)).all()
    owners = {wid: (n, e) for wid, n, e in db.execute(select(WorkspaceMember.workspace_id, User.full_name, User.email).join(
        User, User.id == WorkspaceMember.user_id).where(WorkspaceMember.role == UserRole.OWNER,
                                                       WorkspaceMember.workspace_id.in_([w.id for w, _ in rows] or ["-"])))}
    return [{"id": w.id, "name": w.name, "slug": w.slug, "city": w.city, "created_at": w.created_at, "approval_status": s.approval_status,
             "reason": s.reason, "decided_at": s.decided_at, "owner_name": owners.get(w.id, (None, None))[0],
             "owner_email": owners.get(w.id, (None, None))[1]} for w, s in rows]


@gyms_router.get("/{gym_id}")
def gym_detail(gym_id: str, ctx: AdminContext = Depends(require("gyms.read")), db: Session = Depends(get_db)):
    ws = _gym(db, gym_id)
    state = db.query(PlatformGymState).filter_by(workspace_id=ws.id).first()
    sub = db.query(GymSubscription).filter_by(workspace_id=ws.id).first()
    now = _now()
    people = db.execute(select(WorkspaceMember, User).join(User, User.id == WorkspaceMember.user_id)
                        .where(WorkspaceMember.workspace_id == ws.id).order_by(WorkspaceMember.created_at)).all()
    members_total = db.scalar(select(func.count(Member.id)).where(Member.workspace_id == ws.id)) or 0
    members_active = db.scalar(select(func.count(Member.id)).where(Member.workspace_id == ws.id, Member.status == "ACTIVE")) or 0
    trainers = db.scalar(select(func.count(Trainer.id)).where(Trainer.workspace_id == ws.id)) or 0
    revenue = db.scalar(select(func.coalesce(func.sum(Payment.amount - Payment.refunded_amount), 0.0)).where(
        Payment.workspace_id == ws.id, Payment.status == "SUCCESS")) or 0.0
    rev30 = db.scalar(select(func.coalesce(func.sum(Payment.amount - Payment.refunded_amount), 0.0)).where(
        Payment.workspace_id == ws.id, Payment.status == "SUCCESS", Payment.paid_at >= now - timedelta(days=30))) or 0.0
    since = (now - timedelta(days=180)).replace(day=1, hour=0, minute=0, second=0, microsecond=0)
    growth = {}
    for (d,) in db.execute(select(Member.created_at).where(Member.workspace_id == ws.id, Member.created_at >= since)):
        growth[d.strftime("%Y-%m")] = growth.get(d.strftime("%Y-%m"), 0) + 1
    from app.models.attendance import Attendance

    checkins_30 = db.scalar(select(func.count(Attendance.id)).where(Attendance.workspace_id == ws.id,
                                                                    Attendance.check_in_time >= now - timedelta(days=30))) or 0
    return {
        "id": ws.id, "name": ws.name, "slug": ws.slug, "email": ws.email, "phone": ws.phone, "city": ws.city, "gym_type": ws.gym_type,
        "is_active": ws.is_active, "created_at": ws.created_at, "onboarding_completed": ws.onboarding_completed,
        "approval": {"status": state.approval_status if state else "approved", "reason": state.reason if state else None,
                     "decided_at": state.decided_at if state else None},
        "subscription": {"plan": sub.plan.name if sub and sub.plan else None, "plan_code": sub.plan.code if sub and sub.plan else None,
                         "status": platform_metrics._status(sub.status) if sub else None,
                         "period_end": sub.current_period_end if sub else None, "trial_ends_at": sub.trial_ends_at if sub else None,
                         "complimentary": bool(sub.is_complimentary) if sub else False,
                         "complimentary_until": sub.complimentary_until if sub else None,
                         "lifetime_free": lifetime_free.is_lifetime_free(sub)},
        "analytics": {"members_total": members_total, "members_active": members_active, "trainers": trainers,
                      "team_size": len(people), "revenue_total": round(float(revenue), 2), "revenue_30d": round(float(rev30), 2),
                      "checkins_30d": checkins_30,
                      "member_growth": [{"month": k, "new_members": v} for k, v in sorted(growth.items())]},
        "team": [{"user_id": u.id, "name": u.full_name, "email": u.email, "role": wm.role.value, "active": wm.is_active} for wm, u in people],
    }


@gyms_router.get("/{gym_id}/people")
def gym_people(gym_id: str, response: Response, kind: Literal["members", "trainers"] = "members", q: Optional[str] = None,
               limit: int = Query(25, ge=1, le=100), offset: int = Query(0, ge=0),
               ctx: AdminContext = Depends(require("gyms.read")), db: Session = Depends(get_db)):
    _gym(db, gym_id)
    if kind == "members":
        stmt = select(Member).where(Member.workspace_id == gym_id)
        if q:
            like = f"%{q.strip().lower()}%"
            stmt = stmt.where(or_(func.lower(Member.first_name).like(like), func.lower(func.coalesce(Member.last_name, "")).like(like),
                                  func.lower(func.coalesce(Member.email, "")).like(like), func.coalesce(Member.phone, "").like(like)))
        response.headers["X-Total-Count"] = str(db.scalar(select(func.count()).select_from(stmt.subquery())) or 0)
        rows = db.scalars(stmt.order_by(Member.created_at.desc()).offset(offset).limit(limit)).all()
        return [{"id": m.id, "name": f"{m.first_name} {m.last_name or ''}".strip(), "email": m.email, "phone": m.phone,
                 "status": m.status.value if hasattr(m.status, "value") else str(m.status), "joined": m.joined_date, "plan": m.plan_name} for m in rows]
    stmt = select(Trainer).where(Trainer.workspace_id == gym_id)
    response.headers["X-Total-Count"] = str(db.scalar(select(func.count()).select_from(stmt.subquery())) or 0)
    rows = db.scalars(stmt.order_by(Trainer.created_at.desc()).offset(offset).limit(limit)).all()
    return [{"id": t.id, "name": t.name, "email": t.email, "phone": t.phone,
             "status": t.status.value if hasattr(t.status, "value") else str(t.status), "specialization": t.specialization} for t in rows]


@gyms_router.patch("/{gym_id}")
def gym_edit(gym_id: str, data: GymEdit, ctx: AdminContext = Depends(require("gyms.write")), db: Session = Depends(get_db)):
    ws = _gym(db, gym_id)
    before, after = {}, {}
    for k, v in data.model_dump(exclude_unset=True).items():
        if v is not None and v != getattr(ws, k):
            before[k], after[k] = getattr(ws, k), v
            setattr(ws, k, v)
    if not after:
        raise HTTPException(status_code=422, detail="Nothing to change.")
    audit(db, ctx, "GYM_UPDATED", resource_type="gym", resource_id=ws.id, before=before, after=after)
    db.commit()
    return {"status": "updated", "changed": list(after)}


@gyms_router.post("/{gym_id}/lifetime-free")
def gym_lifetime_free(gym_id: str, body: LifetimeFreeBody, ctx: AdminContext = Depends(require("billing.write")),
                      db: Session = Depends(get_db)):
    """Make a partner/pilot gym free forever (top plan, no end date), or end that. Payment history is kept."""
    ws = _gym(db, gym_id)
    before = lifetime_free.status(db, ws.id)
    if body.enabled:
        after = lifetime_free.grant(db, ws.id, ctx.id, body.reason)
    else:
        after = lifetime_free.revoke(db, ws.id, ctx.id, body.reason)
    audit(db, ctx, "GYM_LIFETIME_FREE_GRANTED" if body.enabled else "GYM_LIFETIME_FREE_REVOKED", resource_type="gym",
          resource_id=ws.id, before=before, after=after, note=body.reason)
    db.commit()
    return after


@gyms_router.post("/{gym_id}/approval")
def gym_approval(gym_id: str, body: ApprovalBody, ctx: AdminContext = Depends(require("gyms.write")), db: Session = Depends(get_db)):
    """Approve, reject (also suspends the gym) or put a registration back to pending."""
    ws = _gym(db, gym_id)
    if body.decision in ("reject", "pending") and not (body.reason or "").strip():
        raise HTTPException(status_code=422, detail="A reason is required.")
    state = db.query(PlatformGymState).filter_by(workspace_id=ws.id).first()
    if state is None:
        state = PlatformGymState(workspace_id=ws.id, approval_status="approved")
        db.add(state)
    before = {"approval": state.approval_status, "is_active": ws.is_active}
    new = {"approve": "approved", "reject": "rejected", "pending": "pending"}[body.decision]
    state.approval_status, state.reason, state.decided_by, state.decided_at = new, body.reason, ctx.id, _now()
    ws.is_active = new == "approved"
    from app.services.billing import invalidate_entitlements

    invalidate_entitlements(ws.id)
    audit(db, ctx, f"GYM_{body.decision.upper()}", resource_type="gym", resource_id=ws.id, before=before,
          after={"approval": new, "is_active": ws.is_active}, note=body.reason)
    db.commit()
    return {"approval_status": new, "is_active": ws.is_active}


# ─── Feature flags ────────────────────────────────────────────────────────

class FlagIn(BaseModel):
    key: str = Field(min_length=2, max_length=80, pattern=r"^[a-z0-9][a-z0-9_.-]*$")
    name: str = Field(min_length=2, max_length=120)
    description: Optional[str] = Field(default=None, max_length=1000)
    enabled: bool = False
    audience: Literal["all", "gyms", "individuals"] = "all"
    rollout_percent: int = Field(default=100, ge=0, le=100)


class FlagPatch(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    description: Optional[str] = Field(default=None, max_length=1000)
    enabled: Optional[bool] = None
    audience: Optional[Literal["all", "gyms", "individuals"]] = None
    rollout_percent: Optional[int] = Field(default=None, ge=0, le=100)


def _flag_state(f: PlatformFeatureFlag) -> dict:
    return {"name": f.name, "description": f.description, "enabled": f.enabled, "audience": f.audience, "rollout_percent": f.rollout_percent}


def _flag_out(db: Session, f: PlatformFeatureFlag) -> dict:
    overrides = db.scalars(select(PlatformFeatureOverride).where(PlatformFeatureOverride.flag_id == f.id)).all()
    return {"id": f.id, "key": f.key, **_flag_state(f), "version": f.version, "updated_at": f.updated_at,
            "overrides": [{"id": o.id, "subject_type": o.subject_type, "subject_id": o.subject_id, "enabled": o.enabled} for o in overrides]}


def _bucket(key: str, subject: str) -> int:
    return int(hashlib.sha256(f"{key}:{subject}".encode()).hexdigest()[:8], 16) % 100


def evaluate_flag(f: PlatformFeatureFlag, overrides: dict, user_id: str, workspace_id: Optional[str], personal: bool) -> bool:
    if ("user", user_id) in overrides:
        return overrides[("user", user_id)]
    if workspace_id and ("workspace", workspace_id) in overrides:
        return overrides[("workspace", workspace_id)]
    if not f.enabled:
        return False
    if f.audience == "gyms" and not workspace_id:
        return False
    if f.audience == "individuals" and workspace_id:
        return False
    # A gym moves as one: everyone in it lands in the same bucket.
    return _bucket(f.key, workspace_id or user_id) < f.rollout_percent


@features_router.get("")
def list_flags(ctx: AdminContext = Depends(require("features.manage")), db: Session = Depends(get_db)):
    return [_flag_out(db, f) for f in db.scalars(select(PlatformFeatureFlag).order_by(PlatformFeatureFlag.key))]


@features_router.post("", status_code=201)
def create_flag(data: FlagIn, ctx: AdminContext = Depends(require("features.manage")), db: Session = Depends(get_db)):
    if db.query(PlatformFeatureFlag).filter_by(key=data.key).first():
        raise HTTPException(status_code=409, detail="A feature with this key already exists.")
    f = PlatformFeatureFlag(**data.model_dump(), updated_by=ctx.id)
    db.add(f)
    db.flush()
    db.add(PlatformFeatureChange(flag_id=f.id, version=1, before={}, after=_flag_state(f), changed_by=ctx.id))
    audit(db, ctx, "FEATURE_CREATED", resource_type="feature", resource_id=f.id, after={"key": f.key, **_flag_state(f)})
    db.commit()
    return _flag_out(db, f)


@features_router.patch("/{flag_id}")
def patch_flag(flag_id: str, data: FlagPatch, ctx: AdminContext = Depends(require("features.manage")), db: Session = Depends(get_db)):
    f = db.get(PlatformFeatureFlag, flag_id)
    if f is None:
        raise HTTPException(status_code=404, detail="Feature not found.")
    before = _flag_state(f)
    for k, v in data.model_dump(exclude_unset=True).items():
        if v is not None:
            setattr(f, k, v)
    after = _flag_state(f)
    if after == before:
        raise HTTPException(status_code=422, detail="Nothing to change.")
    f.version, f.updated_by = f.version + 1, ctx.id
    db.add(PlatformFeatureChange(flag_id=f.id, version=f.version, before=before, after=after, changed_by=ctx.id))
    audit(db, ctx, "FEATURE_CHANGED", resource_type="feature", resource_id=f.id, before={"key": f.key, **before}, after=after)
    db.commit()
    return _flag_out(db, f)


@features_router.get("/{flag_id}/history")
def flag_history(flag_id: str, ctx: AdminContext = Depends(require("features.manage")), db: Session = Depends(get_db)):
    rows = db.scalars(select(PlatformFeatureChange).where(PlatformFeatureChange.flag_id == flag_id)
                      .order_by(PlatformFeatureChange.version.desc()).limit(50)).all()
    names = {u.id: u.full_name for u in db.scalars(select(User).where(User.id.in_({r.changed_by for r in rows if r.changed_by} or {"-"})))}
    return [{"version": r.version, "before": r.before, "after": r.after, "changed_at": r.created_at, "changed_by": names.get(r.changed_by)} for r in rows]


class RollbackBody(BaseModel):
    to_version: int = Field(ge=1)


@features_router.post("/{flag_id}/rollback")
def rollback_flag(flag_id: str, body: RollbackBody, ctx: AdminContext = Depends(require("features.manage")), db: Session = Depends(get_db)):
    """Restores the state a feature had at an earlier version (recorded as a new version, so history is kept)."""
    f = db.get(PlatformFeatureFlag, flag_id)
    if f is None:
        raise HTTPException(status_code=404, detail="Feature not found.")
    target = db.query(PlatformFeatureChange).filter_by(flag_id=f.id, version=body.to_version).first()
    if target is None:
        raise HTTPException(status_code=404, detail="That version does not exist.")
    before = _flag_state(f)
    for k, v in target.after.items():
        setattr(f, k, v)
    f.version, f.updated_by = f.version + 1, ctx.id
    db.add(PlatformFeatureChange(flag_id=f.id, version=f.version, before=before, after=_flag_state(f), changed_by=ctx.id))
    audit(db, ctx, "FEATURE_ROLLED_BACK", resource_type="feature", resource_id=f.id, before=before, after=_flag_state(f),
          note=f"restored version {body.to_version}")
    db.commit()
    return _flag_out(db, f)


class OverrideBody(BaseModel):
    subject_type: Literal["user", "workspace"]
    subject_id: str = Field(min_length=1, max_length=64)
    enabled: bool


@features_router.post("/{flag_id}/overrides", status_code=201)
def set_override(flag_id: str, body: OverrideBody, ctx: AdminContext = Depends(require("features.manage")), db: Session = Depends(get_db)):
    f = db.get(PlatformFeatureFlag, flag_id)
    if f is None:
        raise HTTPException(status_code=404, detail="Feature not found.")
    model = User if body.subject_type == "user" else Workspace
    if db.get(model, body.subject_id) is None:
        raise HTTPException(status_code=404, detail=f"That {body.subject_type} does not exist.")
    o = db.query(PlatformFeatureOverride).filter_by(flag_id=f.id, subject_type=body.subject_type, subject_id=body.subject_id).first()
    if o is None:
        o = PlatformFeatureOverride(flag_id=f.id, subject_type=body.subject_type, subject_id=body.subject_id, enabled=body.enabled)
        db.add(o)
    o.enabled = body.enabled
    audit(db, ctx, "FEATURE_OVERRIDE_SET", resource_type="feature", resource_id=f.id, after=body.model_dump())
    db.commit()
    return _flag_out(db, f)


@features_router.delete("/{flag_id}/overrides/{override_id}")
def delete_override(flag_id: str, override_id: str, ctx: AdminContext = Depends(require("features.manage")), db: Session = Depends(get_db)):
    o = db.query(PlatformFeatureOverride).filter_by(id=override_id, flag_id=flag_id).first()
    if o is None:
        raise HTTPException(status_code=404, detail="Override not found.")
    db.delete(o)
    audit(db, ctx, "FEATURE_OVERRIDE_REMOVED", resource_type="feature", resource_id=flag_id, before={"subject": o.subject_id})
    db.commit()
    return {"status": "removed"}


@feature_eval_router.get("/evaluate")
def evaluate(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """What the signed-in user's apps may show. Gym mode vs individual mode comes from the token."""
    flags = db.scalars(select(PlatformFeatureFlag)).all()
    ov = {}
    for o in db.scalars(select(PlatformFeatureOverride).where(or_(
            (PlatformFeatureOverride.subject_type == "user") & (PlatformFeatureOverride.subject_id == tenant.user_id),
            (PlatformFeatureOverride.subject_type == "workspace") & (PlatformFeatureOverride.subject_id == (tenant.workspace_id or "-"))))):
        ov.setdefault(o.flag_id, {})[(o.subject_type, o.subject_id)] = o.enabled
    ws = tenant.workspace_id if tenant.workspace_id and tenant.workspace_id != "platform" else None
    return {f.key: evaluate_flag(f, ov.get(f.id, {}), tenant.user_id, ws, tenant.personal_mode) for f in flags}


# ─── System settings ──────────────────────────────────────────────────────

SETTINGS_CATALOG: dict[str, dict] = {
    "app_name": {"label": "App name", "type": "text", "default": "REPSI", "max": 60, "group": "Branding"},
    "logo_url": {"label": "Logo URL (https)", "type": "url", "default": "", "group": "Branding"},
    "brand_color": {"label": "Brand colour", "type": "color", "default": "#7c3aed", "group": "Branding"},
    "support_email": {"label": "Support email", "type": "email", "default": "", "group": "Contact"},
    "terms_url": {"label": "Terms of service link", "type": "url", "default": "", "group": "Legal"},
    "privacy_url": {"label": "Privacy policy link", "type": "url", "default": "", "group": "Legal"},
    "affiliate_disclosure": {"label": "Affiliate disclosure text", "type": "text", "default": "Sponsored · REPSI may earn a commission", "max": 160, "group": "Shop"},
    "maintenance_mode": {"label": "Maintenance mode", "type": "bool", "default": "false", "group": "Platform"},
    "maintenance_message": {"label": "Maintenance message", "type": "text", "default": "REPSI is briefly down for maintenance. Please try again soon.", "max": 300, "group": "Platform"},
    "announcement_active": {"label": "Show a notice on repsi.app", "type": "bool", "default": "false", "group": "Website notice"},
    "system_announcement": {"label": "Notice", "type": "text", "default": "", "max": 400, "group": "Website notice"},
    "announcement_url": {"label": "Link for the notice (optional)", "type": "url", "default": "", "group": "Website notice"},
}
_maint_cache: dict = {"until": 0.0, "value": None}


def get_setting(db: Session, key: str) -> str:
    row = db.query(PlatformSetting).filter_by(key=key).first()
    return row.value if row and row.value is not None else SETTINGS_CATALOG[key]["default"]


def maintenance_state(db: Session) -> Optional[dict]:
    """Cached for 5 s so the check costs at most one query per interval. None when the platform is open."""
    now = time.monotonic()
    if _maint_cache["until"] > now and _maint_cache.get("db") == id(db.get_bind()):
        return _maint_cache["value"]
    on = get_setting(db, "maintenance_mode") == "true"
    value = {"message": get_setting(db, "maintenance_message"), "support_email": get_setting(db, "support_email")} if on else None
    _maint_cache.update(until=now + 5, value=value, db=id(db.get_bind()))
    return value


def _validate_setting(key: str, value) -> str:
    spec = SETTINGS_CATALOG[key]
    v = ("true" if value else "false") if spec["type"] == "bool" else str(value if value is not None else "").strip()
    if spec["type"] == "bool":
        return v
    if len(v) > spec.get("max", 500):
        raise HTTPException(status_code=422, detail=f"{spec['label']} is too long.")
    if v and spec["type"] == "url" and not v.lower().startswith("https://"):
        raise HTTPException(status_code=422, detail=f"{spec['label']} must start with https://")
    if v and spec["type"] == "email" and ("@" not in v or " " in v):
        raise HTTPException(status_code=422, detail=f"{spec['label']} is not a valid email.")
    if v and spec["type"] == "color" and not (len(v) == 7 and v.startswith("#") and all(c in "0123456789abcdefABCDEF" for c in v[1:])):
        raise HTTPException(status_code=422, detail=f"{spec['label']} must look like #7c3aed.")
    return v


def _integration_status() -> list[dict]:
    """Provider configuration is environment-managed; only whether it is set is shown, never the value."""
    from app.core.push import push_configured
    from app.core.sms import sms_configured

    def item(name, ok, hint):
        return {"name": name, "configured": bool(ok), "detail": hint if ok else "Not configured"}

    return [
        item("Email (SMTP)", settings.SMTP_USER and settings.SMTP_PASSWORD and settings.EMAIL_FROM, f"Sending via {settings.SMTP_HOST} as {settings.EMAIL_FROM}"),
        item("Push notifications (FCM)", push_configured(), f"Project {settings.FCM_PROJECT_ID}"),
        item("SMS", sms_configured(), f"Provider {settings.SMS_PROVIDER}"),
        item("WhatsApp codes (Fast2SMS)", settings.FAST2SMS_API_KEY, "API key is set"),
        item("AI (Gemini)", settings.GEMINI_API_KEY, f"Model {settings.GEMINI_MODEL}"),
        item("WhatsApp (AiSensy)", settings.AISENSY_API_KEY, "API key is set"),
        item("Cashfree payments", settings.CASHFREE_APP_ID and settings.CASHFREE_SECRET_KEY, f"Environment {settings.CASHFREE_ENV}"),
        item("Google sign-in", settings.GOOGLE_CLIENT_ID, "Client id is set"),
        item("Error monitoring (Sentry)", getattr(settings, "SENTRY_DSN", ""), "Capturing errors"),
    ]


@system_router.get("/settings")
def get_settings(ctx: AdminContext = Depends(require("settings.read")), db: Session = Depends(get_db)):
    rows = {r.key: r for r in db.scalars(select(PlatformSetting))}
    items = []
    for key, spec in SETTINGS_CATALOG.items():
        items.append({"key": key, "label": spec["label"], "type": spec["type"], "group": spec["group"],
                      "value": rows[key].value if key in rows and rows[key].value is not None else spec["default"],
                      "is_default": key not in rows, "updated_at": rows[key].updated_at if key in rows else None})
    return {"settings": items, "integrations": _integration_status(),
            "notes": "Passwords, API keys and tokens live in the server environment and are never shown here."}


class SettingsPatch(BaseModel):
    values: dict[str, object]

    @field_validator("values")
    @classmethod
    def _known(cls, v):
        unknown = [k for k in v if k not in SETTINGS_CATALOG]
        if unknown:
            raise ValueError(f"Unknown setting(s): {', '.join(unknown)}")
        return v


@system_router.put("/settings")
def put_settings(body: SettingsPatch, ctx: AdminContext = Depends(require("settings.write")), db: Session = Depends(get_db)):
    before, after = {}, {}
    for key, raw in body.values.items():
        val = _validate_setting(key, raw)
        row = db.query(PlatformSetting).filter_by(key=key).first()
        old = row.value if row else SETTINGS_CATALOG[key]["default"]
        if val == old:
            continue
        before[key], after[key] = old, val
        if row is None:
            db.add(PlatformSetting(key=key, value=val, is_secret=False, updated_by=ctx.id))
        else:
            row.value, row.updated_by = val, ctx.id
    if not after:
        raise HTTPException(status_code=422, detail="Nothing to change.")
    audit(db, ctx, "MAINTENANCE_MODE_CHANGED" if "maintenance_mode" in after else "SETTINGS_CHANGED", resource_type="settings",
          before=before, after=after)
    db.commit()
    _maint_cache["until"] = 0.0
    return {"updated": list(after)}


@system_router.get("/payments")
def payments_status(ctx: AdminContext = Depends(require("health.read")), db: Session = Depends(get_db)):
    """Can gyms pay for Repsi online right now? From the last time a payment page was opened."""
    return payment_check.status(db)


@system_router.post("/payments/check")
def check_payments(ctx: AdminContext = Depends(require("settings.write")), db: Session = Depends(get_db)):
    """Opens a one-rupee payment page at Cashfree and leaves it unpaid, to see whether payments work."""
    ok, message = payment_check.open_order()
    audit(db, ctx, payment_check.CHECKED, resource_type="payments", note=message, outcome="success" if ok else "failure")
    db.commit()
    return {**payment_check.status(db), "message": message}


@public_router.get("/platform")
def public_platform(db: Session = Depends(get_db)):
    """Branding, legal links, maintenance and announcement for every client app (no sign-in)."""
    g = lambda k: get_setting(db, k)  # noqa: E731
    return {"app_name": g("app_name"), "logo_url": g("logo_url") or None, "brand_color": g("brand_color"),
            "support_email": g("support_email") or None, "terms_url": g("terms_url") or None, "privacy_url": g("privacy_url") or None,
            "maintenance": maintenance_state(db),
            "announcement": g("system_announcement") if g("announcement_active") == "true" and g("system_announcement") else None,
            "announcement_url": g("announcement_url") or None}


# ─── Health ───────────────────────────────────────────────────────────────

@system_router.get("/health")
def health(ctx: AdminContext = Depends(require("health.read")), db: Session = Depends(get_db)):
    """Live platform health on top of /superadmin/system-health: API, DB, jobs, email, errors and host."""
    from app.middleware import request_context

    now = datetime.now(timezone.utc)
    database = platform_metrics.database_health(db)
    stats = request_context.METRICS
    reqs = stats["requests"] or 0
    runs = db.execute(select(JobRun.job_name, func.max(JobRun.started_at), func.count(JobRun.id)).where(
        JobRun.started_at >= now - timedelta(days=1)).group_by(JobRun.job_name)).all()
    failed_runs = dict(db.execute(select(JobRun.job_name, func.count(JobRun.id)).where(
        JobRun.status == "failed", JobRun.started_at >= now - timedelta(days=1)).group_by(JobRun.job_name)).all())
    since = _now() - timedelta(hours=24)
    email = dict(db.execute(select(PlatformCampaignRecipient.status, func.count(PlatformCampaignRecipient.id)).where(
        PlatformCampaignRecipient.channel == "email", PlatformCampaignRecipient.created_at >= since)
        .group_by(PlatformCampaignRecipient.status)).all())
    attempted = email.get("sent", 0) + email.get("failed", 0) + email.get("bounced", 0)
    disk = shutil.disk_usage(os.getcwd())
    try:
        load = [round(x, 2) for x in os.getloadavg()]
    except (AttributeError, OSError):
        load = None
    from app.core.push import push_configured

    return {
        "checked_at": now,
        "api": {"status": "HEALTHY", "uptime_seconds": int(time.time() - STARTED_AT), "environment": settings.ENVIRONMENT if hasattr(settings, "ENVIRONMENT") else None,
                "requests_since_start": reqs, "error_rate_pct": round(100.0 * stats["errors_5xx"] / reqs, 2) if reqs else 0.0,
                "avg_latency_ms": round(stats["total_ms"] / reqs, 1) if reqs else None, "slow_requests": stats["slow"],
                "note": "Counters are per API worker and reset on restart."},
        "database": database,
        "jobs": [{"name": n, "last_run": last, "runs_24h": int(c), "failed_24h": int(failed_runs.get(n, 0))} for n, last, c in runs],
        "email": {"configured": bool(settings.SMTP_USER and settings.SMTP_PASSWORD and settings.EMAIL_FROM), "last_24h": email,
                  "delivery_rate_pct": round(100.0 * email.get("sent", 0) / attempted, 1) if attempted else None},
        "push": {"configured": push_configured()},
        "host": {"python": sys.version.split()[0], "platform": py_platform.platform(), "cpus": os.cpu_count(), "load_average": load,
                 "disk_total_gb": round(disk.total / 1e9, 1), "disk_free_gb": round(disk.free / 1e9, 1)},
    }
