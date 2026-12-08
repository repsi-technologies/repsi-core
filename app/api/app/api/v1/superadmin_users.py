"""
Super admin user management: directory, profile viewer, moderation, support mode and bulk actions.

Privacy: profiles never include password hashes, tokens, OTPs or card data. Phone numbers are shown
because admins need them for support; they cannot be edited here (an unverified phone must never be
stored in users.phone, see CLAUDE.md).
"""
import json
import secrets
from datetime import datetime, timedelta, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import and_, func, or_, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.security import create_access_token, decode_access_token, get_password_hash
from app.models.auth import AuthSession
from app.models.billing import GymSubscription, SubscriptionPayment
from app.models.communication import DeviceToken
from app.models.fitness import WorkoutSession
from app.models.member import Member, Membership
from app.models.personal import PersonalActivitySession, PersonalFitnessProfile, PersonalMeasurement
from app.models.platform_admin import PlatformCampaignRecipient, PlatformUserControl
from app.models.support import SupportTicket
from app.models.system import AuditLog
from app.models.user import User, UserRole, Workspace, WorkspaceMember
from app.services import platform_analytics as pa
from app.services import superadmin_rbac as rbac
from app.services.auth import AuthService
from app.services.superadmin_rbac import AdminContext, audit, require

router = APIRouter(prefix="/superadmin/accounts", tags=["Super Admin · Users"])

ASSIGNABLE_ROLES = ("ADMIN", "MANAGER", "TRAINER", "STAFF", "USER")
SUPPORT_MODE_MINUTES = 30


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _control(db: Session, user_id: str) -> PlatformUserControl:
    ctl = db.query(PlatformUserControl).filter(PlatformUserControl.user_id == user_id).first()
    if ctl is None:
        ctl = PlatformUserControl(user_id=user_id, status="active")
        db.add(ctl)
        db.flush()
    return ctl


def _target(db: Session, user_id: str, ctx: AdminContext, *, allow_self: bool = False) -> User:
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=404, detail="User not found.")
    if user.is_superadmin:
        raise HTTPException(status_code=403, detail="Super admins are managed under Super Admins.")
    if user.id == ctx.id and not allow_self:
        raise HTTPException(status_code=403, detail="You cannot do this to your own account.")
    return user


def _row(u: User, f: dict) -> dict:
    return {"id": u.id, "rep_id": u.rep_id, "full_name": u.full_name, "email": u.email, "phone": u.phone or u.phone_e164,
            "avatar_url": u.avatar_url, "created_at": u.created_at, "email_verified": u.email_verified,
            "phone_verified": u.phone_verified, "preferred_language": u.preferred_language, **f}


def _last_session_subq():
    return (select(AuthSession.user_id.label("uid"), func.max(AuthSession.created_at).label("last_login"),
                   func.max(AuthSession.last_used_at).label("last_active")).group_by(AuthSession.user_id).subquery())


def _directory_query(q, role, status, mode, registered_from, registered_to, activity, include_deleted):
    last = _last_session_subq()
    stmt = select(User).outerjoin(last, last.c.uid == User.id).outerjoin(
        PlatformUserControl, PlatformUserControl.user_id == User.id)
    if q:
        term = f"%{q.strip().lower()}%"
        stmt = stmt.where(or_(func.lower(User.full_name).like(term), func.lower(User.email).like(term),
                              func.lower(func.coalesce(User.phone, "")).like(term), func.lower(User.id).like(term),
                              func.lower(func.coalesce(User.rep_id, "")).like(term),
                              func.lower(func.coalesce(User.phone_e164, "")).like(term)))
    if role:
        r = role.upper()
        if r == "SUPER_ADMIN":
            stmt = stmt.where(User.is_superadmin.is_(True))
        elif r == "INDIVIDUAL":
            stmt = stmt.where(User.fitness_mode == "independent", ~User.id.in_(select(WorkspaceMember.user_id)))
        elif r == "USER":
            stmt = stmt.where(~User.id.in_(select(WorkspaceMember.user_id)), User.is_superadmin.is_(False))
        else:
            try:
                wanted = UserRole(r)
            except ValueError:
                raise HTTPException(status_code=422, detail="Unknown role filter.")
            stmt = stmt.where(User.id.in_(select(WorkspaceMember.user_id).where(WorkspaceMember.role == wanted)))
    if status == "deleted":
        stmt = stmt.where(PlatformUserControl.status == "deleted")
    else:
        if not include_deleted:
            stmt = stmt.where(or_(PlatformUserControl.status.is_(None), PlatformUserControl.status != "deleted"))
        if status == "active":
            stmt = stmt.where(User.is_active.is_(True))
        elif status in ("suspended", "blocked"):
            stmt = stmt.where(PlatformUserControl.status == status)
    if mode == "gym":
        stmt = stmt.where(User.id.in_(select(WorkspaceMember.user_id).where(WorkspaceMember.is_active.is_(True))))
    elif mode == "individual":
        stmt = stmt.where(User.fitness_mode == "independent")
    if registered_from:
        stmt = stmt.where(User.created_at >= pa.parse_day(registered_from, _now()))
    if registered_to:
        stmt = stmt.where(User.created_at < pa.parse_day(registered_to, _now()) + timedelta(days=1))
    if activity:
        now = _now()
        days = {"active_7": 7, "active_30": 30, "inactive_7": 7, "inactive_30": 30, "inactive_90": 90}.get(activity)
        if activity == "never_active":
            stmt = stmt.where(last.c.last_active.is_(None))
        elif days and activity.startswith("active"):
            stmt = stmt.where(last.c.last_active >= now - timedelta(days=days))
        elif days:
            stmt = stmt.where(or_(last.c.last_active.is_(None), last.c.last_active < now - timedelta(days=days)))
        else:
            raise HTTPException(status_code=422, detail="Unknown activity filter.")
    return stmt, last


@router.get("")
def list_users(response: Response, q: Optional[str] = Query(None, max_length=100), role: Optional[str] = None,
               status: Optional[Literal["active", "suspended", "blocked", "deleted"]] = None,
               mode: Optional[Literal["gym", "individual"]] = None, registered_from: Optional[str] = None,
               registered_to: Optional[str] = None, activity: Optional[str] = None,
               sort: Literal["newest", "oldest", "name", "last_active"] = "newest",
               limit: int = Query(25, ge=1, le=200), offset: int = Query(0, ge=0),
               ctx: AdminContext = Depends(require("users.read")), db: Session = Depends(get_db)):
    stmt, last = _directory_query(q, role, status, mode, registered_from, registered_to, activity, False)
    response.headers["X-Total-Count"] = str(db.scalar(select(func.count()).select_from(stmt.subquery())) or 0)
    order = {"newest": User.created_at.desc(), "oldest": User.created_at.asc(), "name": func.lower(User.full_name),
             "last_active": last.c.last_active.desc().nulls_last() if hasattr(last.c.last_active, "desc") else User.created_at.desc()}[sort]
    users = db.scalars(stmt.order_by(order, User.id).offset(offset).limit(limit)).unique().all()
    facts = pa.user_facts(db, list(users))
    return [_row(u, facts[u.id]) for u in users]


@router.get("/segments")
def segments(kind: Optional[str] = None, limit: int = Query(50, ge=1, le=500), offset: int = Query(0, ge=0),
             ctx: AdminContext = Depends(require("users.read")), db: Session = Depends(get_db)):
    """Counts for every monitoring segment, or the users in one segment."""
    if kind is None:
        return [{"kind": k, "label": label, "count": len(pa.segment_user_ids(db, k, 100000))} for k, label in pa.SEGMENTS.items()]
    if kind not in pa.SEGMENTS:
        raise HTTPException(status_code=422, detail="Unknown segment.")
    ids = pa.segment_user_ids(db, kind, 100000)
    page = ids[offset:offset + limit]
    users = db.scalars(select(User).where(User.id.in_(page or ["-"]))).all()
    facts = pa.user_facts(db, list(users))
    return {"kind": kind, "label": pa.SEGMENTS[kind], "total": len(ids), "items": [_row(u, facts[u.id]) for u in users]}


@router.get("/export")
def export_users(q: Optional[str] = None, role: Optional[str] = None, status: Optional[str] = None,
                 mode: Optional[str] = None, activity: Optional[str] = None, ids: Optional[str] = None,
                 format: Literal["csv", "xlsx"] = "csv",
                 ctx: AdminContext = Depends(require("users.read", "analytics.export")), db: Session = Depends(get_db)):
    stmt, _ = _directory_query(q, role, status, mode, None, None, activity, False)
    if ids:
        stmt = stmt.where(User.id.in_([i for i in ids.split(",") if i][:5000]))
    users = db.scalars(stmt.order_by(User.created_at.desc()).limit(20000)).unique().all()
    facts = pa.user_facts(db, list(users))
    table = [["User ID", "Name", "Email", "Phone", "Registered", "Account type", "Mode", "Subscription", "Last login",
              "Last active", "Workouts", "Status"]]
    for u in users:
        f = facts[u.id]
        table.append([u.id, u.full_name, u.email, u.phone or "", u.created_at.isoformat(), f["account_type"], f["mode"],
                      f["subscription_status"] or "", f["last_login"].isoformat() if f["last_login"] else "",
                      f["last_active"].isoformat() if f["last_active"] else "", f["total_workouts"], f["status"]])
    audit(db, ctx, "USERS_EXPORTED", resource_type="user", note=f"{len(users)} rows, {format}")
    db.commit()
    if format == "xlsx":
        return Response(pa.xlsx_bytes({"Users": table}),
                        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                        headers={"Content-Disposition": 'attachment; filename="repsi-users.xlsx"'})
    return Response(pa.csv_text(table), media_type="text/csv",
                    headers={"Content-Disposition": 'attachment; filename="repsi-users.csv"'})


# ─── Create / edit ────────────────────────────────────────────────────────

class UserCreate(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    email: EmailStr
    password: Optional[str] = Field(default=None, min_length=8, max_length=128)
    account_type: Literal["independent", "unassigned"] = "independent"
    verified: bool = True


class UserUpdate(BaseModel):
    full_name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    email: Optional[EmailStr] = None
    preferred_language: Optional[str] = Field(default=None, max_length=10)


@router.post("", status_code=201)
def create_user(data: UserCreate, ctx: AdminContext = Depends(require("users.write")), db: Session = Depends(get_db)):
    email = data.email.strip().lower()
    if db.query(User).filter(func.lower(User.email) == email).first():
        raise HTTPException(status_code=409, detail="A user with this email already exists.")
    temp = None
    password = data.password
    if not password:
        temp = password = secrets.token_urlsafe(12)
    user = User(email=email, full_name=data.full_name.strip(), hashed_password=get_password_hash(password), is_active=True,
                email_verified=data.verified, fitness_mode="independent" if data.account_type == "independent" else None)
    db.add(user)
    db.flush()
    if data.verified:
        _control(db, user.id).admin_verified = True
    audit(db, ctx, "USER_CREATED", resource_type="user", resource_id=user.id,
          after={"email": email, "account_type": data.account_type})
    db.commit()
    facts = pa.user_facts(db, [user])[user.id]
    # The temporary password is shown once, to the admin, and never stored or logged in clear text.
    return {**_row(user, facts), "temporary_password": temp}


@router.patch("/{user_id}")
def update_user(user_id: str, data: UserUpdate, ctx: AdminContext = Depends(require("users.write")), db: Session = Depends(get_db)):
    user = _target(db, user_id, ctx, allow_self=True)
    before, after = {}, {}
    if data.full_name and data.full_name.strip() != user.full_name:
        before["full_name"], after["full_name"] = user.full_name, data.full_name.strip()
        user.full_name = data.full_name.strip()
    if data.email and data.email.strip().lower() != user.email:
        new = data.email.strip().lower()
        if db.query(User).filter(func.lower(User.email) == new, User.id != user.id).first():
            raise HTTPException(status_code=409, detail="Another user already uses this email.")
        before["email"], after["email"] = user.email, new
        user.email, user.email_verified = new, False
        rbac.revoke_user_sessions(db, user.id, "email_changed")
    if data.preferred_language and data.preferred_language != user.preferred_language:
        before["preferred_language"], after["preferred_language"] = user.preferred_language, data.preferred_language
        user.preferred_language = data.preferred_language
    if not after:
        raise HTTPException(status_code=422, detail="Nothing to change.")
    audit(db, ctx, "USER_UPDATED", resource_type="user", resource_id=user.id, before=before, after=after)
    db.commit()
    return _row(user, pa.user_facts(db, [user])[user.id])


# ─── Moderation ───────────────────────────────────────────────────────────

class StatusBody(BaseModel):
    action: Literal["suspend", "reactivate", "block", "unblock"]
    reason: Optional[str] = Field(default=None, max_length=500)


def apply_status(db: Session, ctx: AdminContext, user: User, action: str, reason: Optional[str]) -> str:
    ctl = _control(db, user.id)
    if ctl.status == "deleted":
        raise HTTPException(status_code=409, detail="This account is deleted. Restore it first.")
    new = {"suspend": "suspended", "block": "blocked", "reactivate": "active", "unblock": "active"}[action]
    if action == "unblock" and ctl.status != "blocked":
        raise HTTPException(status_code=409, detail="This account is not blocked.")
    if action == "reactivate" and ctl.status == "blocked":
        raise HTTPException(status_code=409, detail="Use Unblock for a blocked account.")
    if action in ("suspend", "block") and not (reason or "").strip():
        raise HTTPException(status_code=422, detail="A reason is required.")
    before = ctl.status
    ctl.status, ctl.status_reason, ctl.status_changed_by, ctl.status_changed_at = new, reason, ctx.id, _now()
    user.is_active = new == "active"
    n = rbac.revoke_user_sessions(db, user.id, f"admin_{action}") if new != "active" else 0
    audit(db, ctx, f"USER_{action.upper()}", resource_type="user", resource_id=user.id,
          before={"status": before}, after={"status": new}, note=reason)
    return f"{new}; {n} sessions revoked" if n else new


@router.post("/{user_id}/status")
def change_status(user_id: str, body: StatusBody, ctx: AdminContext = Depends(require("users.write")), db: Session = Depends(get_db)):
    user = _target(db, user_id, ctx)
    result = apply_status(db, ctx, user, body.action, body.reason)
    db.commit()
    return {"status": result}


class VerifyBody(BaseModel):
    verified: bool


@router.post("/{user_id}/verify")
def set_verification(user_id: str, body: VerifyBody, ctx: AdminContext = Depends(require("users.write")), db: Session = Depends(get_db)):
    user = _target(db, user_id, ctx)
    ctl = _control(db, user.id)
    before = {"email_verified": user.email_verified, "admin_verified": ctl.admin_verified}
    user.email_verified, ctl.admin_verified = body.verified, body.verified
    audit(db, ctx, "USER_VERIFIED" if body.verified else "USER_VERIFICATION_REVOKED", resource_type="user",
          resource_id=user.id, before=before, after={"email_verified": body.verified, "admin_verified": body.verified})
    db.commit()
    return {"verified": body.verified}


@router.post("/{user_id}/reset-password")
def reset_password(user_id: str, ctx: AdminContext = Depends(require("users.write")), db: Session = Depends(get_db)):
    """Emails the user a single-use reset link and ends their sessions. The admin never sees or sets a password."""
    user = _target(db, user_id, ctx)
    if not user.is_active:
        raise HTTPException(status_code=409, detail="Reactivate the account before resetting its password.")
    AuthService(db).request_password_reset(user.email)
    n = rbac.revoke_user_sessions(db, user.id, "admin_password_reset")
    audit(db, ctx, "USER_PASSWORD_RESET_SENT", resource_type="user", resource_id=user.id, note=f"{n} sessions revoked")
    db.commit()
    return {"status": "reset_link_sent", "sessions_revoked": n}


class RoleBody(BaseModel):
    workspace_id: str
    role: str


@router.post("/{user_id}/role")
def change_role(user_id: str, body: RoleBody, ctx: AdminContext = Depends(require("users.write")), db: Session = Depends(get_db)):
    user = _target(db, user_id, ctx)
    role = body.role.upper()
    if role not in ASSIGNABLE_ROLES:
        raise HTTPException(status_code=422, detail=f"Role must be one of {', '.join(ASSIGNABLE_ROLES)}. Owner and Super Admin cannot be assigned here.")
    wm = db.query(WorkspaceMember).filter(WorkspaceMember.user_id == user.id, WorkspaceMember.workspace_id == body.workspace_id).first()
    if wm is None:
        raise HTTPException(status_code=404, detail="This user is not a member of that gym.")
    if wm.role == UserRole.OWNER:
        raise HTTPException(status_code=403, detail="A gym owner's role cannot be changed here.")
    before = wm.role.value
    wm.role = UserRole(role)
    audit(db, ctx, "USER_ROLE_CHANGED", resource_type="user", resource_id=user.id, before={"role": before, "workspace_id": wm.workspace_id},
          after={"role": role})
    db.commit()
    return {"role": role}


class DeleteBody(BaseModel):
    confirm_email: str
    password: str
    reason: str = Field(min_length=3, max_length=300)


@router.post("/{user_id}/delete")
def soft_delete(user_id: str, body: DeleteBody, ctx: AdminContext = Depends(require("users.delete")), db: Session = Depends(get_db)):
    """Soft delete: the account is disabled and hidden, sessions end, data is kept so it can be restored."""
    user = _target(db, user_id, ctx)
    if body.confirm_email.strip().lower() != user.email.lower():
        raise HTTPException(status_code=400, detail="The email you typed does not match this account.")
    rbac.verify_admin_password(db, ctx, body.password)
    owns = db.scalar(select(func.count(WorkspaceMember.id)).where(
        WorkspaceMember.user_id == user.id, WorkspaceMember.role == UserRole.OWNER)) or 0
    if owns:
        raise HTTPException(status_code=409, detail="This user owns a gym. Suspend or delete the gym first.")
    ctl = _control(db, user.id)
    before = ctl.status
    ctl.status, ctl.status_reason, ctl.status_changed_by, ctl.status_changed_at, ctl.deleted_at = (
        "deleted", body.reason, ctx.id, _now(), _now())
    user.is_active = False
    n = rbac.revoke_user_sessions(db, user.id, "admin_deleted")
    audit(db, ctx, "USER_DELETED", resource_type="user", resource_id=user.id, before={"status": before, "email": user.email},
          after={"status": "deleted"}, note=body.reason)
    db.commit()
    return {"status": "deleted", "sessions_revoked": n}


@router.post("/{user_id}/restore")
def restore(user_id: str, ctx: AdminContext = Depends(require("users.delete")), db: Session = Depends(get_db)):
    user = _target(db, user_id, ctx)
    ctl = _control(db, user.id)
    if ctl.status != "deleted":
        raise HTTPException(status_code=409, detail="This account is not deleted.")
    ctl.status, ctl.deleted_at, ctl.status_changed_by, ctl.status_changed_at = "active", None, ctx.id, _now()
    user.is_active = True
    audit(db, ctx, "USER_RESTORED", resource_type="user", resource_id=user.id)
    db.commit()
    return {"status": "active"}


# ─── Bulk actions ─────────────────────────────────────────────────────────

class BulkBody(BaseModel):
    ids: list[str] = Field(min_length=1, max_length=500)
    action: Literal["suspend", "reactivate", "assign_role"]
    reason: Optional[str] = Field(default=None, max_length=500)
    role: Optional[str] = None
    workspace_id: Optional[str] = None


@router.post("/bulk")
def bulk(body: BulkBody, ctx: AdminContext = Depends(require("users.write")), db: Session = Depends(get_db)):
    """Applies one action to many users. Each user is handled on its own; failures are reported, not hidden."""
    done, failed = [], []
    for uid in dict.fromkeys(body.ids):
        try:
            with db.begin_nested():  # a failure undoes only this user, not the ones already done
                user = _target(db, uid, ctx)
                if body.action == "assign_role":
                    role = (body.role or "").upper()
                    if role not in ASSIGNABLE_ROLES or not body.workspace_id:
                        raise HTTPException(status_code=422, detail="Pick a permitted role and a gym.")
                    wm = db.query(WorkspaceMember).filter_by(user_id=user.id, workspace_id=body.workspace_id).first()
                    if wm is None or wm.role == UserRole.OWNER:
                        raise HTTPException(status_code=409, detail="Not a changeable member of that gym.")
                    before, wm.role = wm.role.value, UserRole(role)
                    audit(db, ctx, "USER_ROLE_CHANGED", resource_type="user", resource_id=user.id, before={"role": before}, after={"role": role}, note="bulk")
                else:
                    apply_status(db, ctx, user, "suspend" if body.action == "suspend" else "reactivate", body.reason)
            done.append(uid)
        except HTTPException as exc:
            failed.append({"id": uid, "error": exc.detail})
    audit(db, ctx, f"USERS_BULK_{body.action.upper()}", resource_type="user", note=f"{len(done)} done, {len(failed)} failed")
    db.commit()
    return {"done": len(done), "failed": failed}


# ─── Profile ──────────────────────────────────────────────────────────────

def _profile_dict(p: Optional[PersonalFitnessProfile]) -> Optional[dict]:
    if p is None:
        return None
    out = {}
    for c in PersonalFitnessProfile.__table__.columns:
        if c.name in ("id", "user_id", "created_at", "updated_at"):
            continue
        out[c.name] = getattr(p, c.name)
    return out


@router.get("/{user_id}")
def profile(user_id: str, ctx: AdminContext = Depends(require("users.read")), db: Session = Depends(get_db)):
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(status_code=404, detail="User not found.")
    facts = pa.user_facts(db, [user])[user.id]
    fit = db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == user.id).first()
    personal = db.scalars(select(PersonalActivitySession).where(PersonalActivitySession.user_id == user.id)
                          .order_by(PersonalActivitySession.started_at.desc()).limit(20)).all()
    member_ids = [m.id for m in db.scalars(select(Member).where(Member.user_id == user.id))]
    gym_sessions = db.scalars(select(WorkoutSession).where(WorkoutSession.member_id.in_(member_ids or ["-"]))
                              .order_by(WorkoutSession.started_at.desc()).limit(10)).all()
    latest = {}
    for m in db.scalars(select(PersonalMeasurement).where(PersonalMeasurement.user_id == user.id, PersonalMeasurement.voided_at.is_(None))
                        .order_by(PersonalMeasurement.measured_on.desc()).limit(60)):
        latest.setdefault(m.metric, {"metric": m.metric, "value": m.value, "unit": m.unit, "measured_on": m.measured_on})
    memberships = []
    for wm, ws in db.execute(select(WorkspaceMember, Workspace).join(Workspace, Workspace.id == WorkspaceMember.workspace_id)
                             .where(WorkspaceMember.user_id == user.id)).all():
        sub = db.query(GymSubscription).filter(GymSubscription.workspace_id == ws.id).first()
        memberships.append({"workspace_id": ws.id, "gym_name": ws.name, "slug": ws.slug, "role": wm.role.value, "active": wm.is_active,
                            "gym_active": ws.is_active, "joined_at": wm.created_at,
                            "plan_status": pa.platform_metrics._status(sub.status) if sub else None,
                            "plan": sub.plan.name if sub and sub.plan else None,
                            "period_end": sub.current_period_end if sub else None})
    gym_member_rows = []
    for m in db.scalars(select(Member).where(Member.user_id == user.id)):
        ms = db.query(Membership).filter(Membership.member_id == m.id).order_by(Membership.created_at.desc()).first()
        gym_member_rows.append({"workspace_id": m.workspace_id, "status": m.status.value if hasattr(m.status, "value") else str(m.status),
                                "plan": ms.plan.name if ms and ms.plan else None, "membership_ends": getattr(ms, "end_date", None) if ms else None})
    owned = [m["workspace_id"] for m in memberships if m["role"] == "OWNER"]
    payments = db.scalars(select(SubscriptionPayment).where(SubscriptionPayment.workspace_id.in_(owned or ["-"]))
                          .order_by(SubscriptionPayment.created_at.desc()).limit(15)).all()
    sessions = db.scalars(select(AuthSession).where(AuthSession.user_id == user.id).order_by(AuthSession.created_at.desc()).limit(25)).all()
    tickets = db.scalars(select(SupportTicket).where(SupportTicket.created_by_user_id == user.id)
                         .order_by(SupportTicket.created_at.desc()).limit(15)).all()
    devices = [{"platform": d.platform, "last_seen_at": d.last_seen_at, "revoked": bool(d.revoked_at)} for d in
               db.scalars(select(DeviceToken).where(DeviceToken.user_id == user.id).limit(20))]
    admin_actions = db.scalars(select(AuditLog).where(AuditLog.workspace_id == rbac.PLATFORM, AuditLog.resource_type == "user",
                                                      AuditLog.resource_id == user.id).order_by(AuditLog.created_at.desc()).limit(30)).all()
    ctl = db.query(PlatformUserControl).filter(PlatformUserControl.user_id == user.id).first()
    campaigns = db.scalars(select(PlatformCampaignRecipient).where(PlatformCampaignRecipient.user_id == user.id)
                           .order_by(PlatformCampaignRecipient.created_at.desc()).limit(15)).all()

    timeline = [{"at": user.created_at, "type": "registered", "text": "Account created"}]
    timeline += [{"at": s.created_at, "type": "login", "text": f"Signed in from {s.ip_address or 'unknown IP'}"} for s in sessions[:10]]
    timeline += [{"at": a.started_at, "type": "workout", "text": f"{a.activity_type}: {a.title}"} for a in personal[:10]]
    timeline += [{"at": w.started_at, "type": "workout", "text": f"Gym workout: {w.day_name} ({w.status})"} for w in gym_sessions]
    timeline += [{"at": t.created_at, "type": "support", "text": f"Ticket {t.number}: {t.subject} [{t.status}]"} for t in tickets]
    timeline += [{"at": p.created_at, "type": "payment", "text": f"Subscription payment {p.amount:.2f} {p.currency}: {pa.platform_metrics._status(p.status)}"} for p in payments]
    timeline += [{"at": a.created_at, "type": "admin", "text": f"Admin action: {a.action}"} for a in admin_actions]
    timeline += [{"at": r.created_at, "type": "message", "text": f"Received {r.channel} message ({r.status})"} for r in campaigns]
    timeline.sort(key=lambda e: e["at"], reverse=True)

    actors = {u.id: u for u in db.scalars(select(User).where(User.id.in_({a.user_id for a in admin_actions if a.user_id} or {"-"})))}
    return {
        **_row(user, facts),
        "personal": {"fitness_mode": user.fitness_mode, "status_reason": facts["status_reason"], "admin_verified": facts["admin_verified"]},
        "fitness_profile": _profile_dict(fit),
        "goals_progress": {"goal": fit.goal if fit else None, "latest_measurements": list(latest.values())},
        "workouts": {"total": facts["total_workouts"],
                     "personal": [{"id": a.id, "type": a.activity_type, "title": a.title, "started_at": a.started_at,
                                   "duration_seconds": a.duration_seconds, "calories_kcal": a.calories_kcal,
                                   "distance_meters": a.distance_meters, "source": a.source} for a in personal],
                     "gym": [{"id": w.id, "day": w.day_name, "status": w.status, "started_at": w.started_at,
                              "duration_seconds": w.duration_seconds} for w in gym_sessions]},
        "memberships": memberships, "gym_member_records": gym_member_rows,
        "payments": [{"id": p.id, "amount": p.amount, "currency": p.currency, "status": pa.platform_metrics._status(p.status),
                      "method": p.payment_method, "created_at": p.created_at, "failure_reason": p.failure_reason} for p in payments],
        "affiliate_activity": {"available": False,
                               "note": "Shop clicks are recorded anonymously, so they cannot be attributed to a user."},
        "login_history": [{"id": s.id, "at": s.created_at, "last_used_at": s.last_used_at, "ip": s.ip_address, "device": s.user_agent,
                           "revoked": bool(s.revoked_at), "revoked_reason": s.revoked_reason} for s in sessions],
        "devices": devices,
        "support_requests": [{"id": t.id, "number": t.number, "subject": t.subject, "status": t.status, "priority": t.priority,
                              "created_at": t.created_at} for t in tickets],
        "restrictions": {"status": facts["status"], "reason": ctl.status_reason if ctl else None,
                         "changed_at": ctl.status_changed_at if ctl else None, "deleted_at": ctl.deleted_at if ctl else None},
        "activity_logs": [{"id": a.id, "action": a.action, "outcome": a.outcome, "at": a.created_at,
                           "admin": actors[a.user_id].full_name if a.user_id in actors else None} for a in admin_actions],
        "timeline": timeline[:60],
    }


# ─── Support mode (read-only impersonation) ───────────────────────────────

class ImpersonateBody(BaseModel):
    reason: str = Field(min_length=10, max_length=300)
    workspace_id: Optional[str] = None


@router.post("/{user_id}/support-mode")
def start_support_mode(user_id: str, body: ImpersonateBody, request: Request,
                       ctx: AdminContext = Depends(require("users.impersonate")), db: Session = Depends(get_db)):
    """
    Issues a short-lived, read-only token for the user's account. Every request made with it is a
    GET (enforced in get_current_tenant), it expires in 30 minutes, ends with its own session, and
    both the start and the end are audited. No password or credential is revealed.
    """
    user = _target(db, user_id, ctx)
    if not user.is_active:
        raise HTTPException(status_code=409, detail="This account is suspended, blocked or deleted.")
    hint = body.workspace_id or ("__personal__" if user.fitness_mode == "independent" else None)
    svc = AuthService(db)
    user_response, next_path, onboarding_required = svc.describe_user(user, hint)
    now = datetime.now(timezone.utc)
    session = AuthSession(user_id=user.id, refresh_token_hash=secrets.token_hex(32), expires_at=now + timedelta(minutes=SUPPORT_MODE_MINUTES),
                          last_used_at=now, user_agent=f"support-mode by {ctx.user.email}"[:255], ip_address=ctx.ip)
    db.add(session)
    db.flush()
    token = create_access_token(subject=user.id, workspace_id=user_response.workspace_id, role=user_response.role,
                                session_id=session.id, personal_mode=(hint == "__personal__"),
                                expires_delta=timedelta(minutes=SUPPORT_MODE_MINUTES), impersonator_id=ctx.id)
    audit(db, ctx, "IMPERSONATION_STARTED", resource_type="user", resource_id=user.id, note=body.reason)
    db.commit()
    return {"access_token": token, "token_type": "bearer", "expires_in": SUPPORT_MODE_MINUTES * 60, "read_only": True,
            "user": user_response.model_dump(), "next_path": next_path,
            "workspace_id": user_response.workspace_id, "workspace_slug": user_response.workspace_slug,
            "role": user_response.role, "target_name": user.full_name, "admin_name": ctx.user.full_name}


@router.post("/support-mode/end")
def end_support_mode(request: Request, db: Session = Depends(get_db)):
    """Ends the support session that signed this request (callable with the support-mode token itself)."""
    auth = request.headers.get("authorization", "")
    payload = decode_access_token(auth.split(" ", 1)[1]) if auth.startswith("Bearer ") else None
    if not payload or not payload.get("imp"):
        raise HTTPException(status_code=400, detail="This is not a support-mode session.")
    sid, target_id, admin_id = payload.get("sid"), payload.get("sub"), payload["imp"]
    s = db.get(AuthSession, sid) if sid else None
    if s is not None and s.revoked_at is None:
        s.revoked_at, s.revoked_reason = datetime.now(timezone.utc), "support_mode_ended"
    rbac.audit(db, None, "IMPERSONATION_ENDED", resource_type="user", resource_id=target_id, actor_id=admin_id,
               ip=rbac._client_ip(request))
    db.commit()
    return {"status": "ended"}
