"""Super admin management (root only), admin sessions, two-factor auth, audit trail and security alerts."""
import json
from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.security import get_password_hash
from app.models.auth import AuthSession
from app.models.platform_admin import PlatformAdminProfile
from app.models.system import AuditLog
from app.models.user import User
from app.services import platform_analytics as pa
from app.services import superadmin_rbac as rbac
from app.services.superadmin_rbac import AdminContext, audit, require

router = APIRouter(prefix="/superadmin/admins", tags=["Super Admin · Admins"])
audit_router = APIRouter(prefix="/superadmin/audit", tags=["Super Admin · Audit"])


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _admin_view(db: Session, u: User, root_id: Optional[str], prof: Optional[PlatformAdminProfile]) -> dict:
    last = db.execute(select(func.max(AuthSession.created_at), func.max(AuthSession.last_used_at)).where(
        AuthSession.user_id == u.id)).one()
    live = db.scalar(select(func.count(AuthSession.id)).where(
        AuthSession.user_id == u.id, AuthSession.revoked_at.is_(None))) or 0
    is_root = u.id == root_id
    return {
        "id": u.id, "full_name": u.full_name, "email": u.email, "is_root": is_root,
        "is_active": bool(u.is_active) and not (prof and prof.deactivated_at),
        "role_label": "root" if is_root else (prof.role_label if prof else "legacy (full access)"),
        "permissions": sorted(rbac.ALL_PERMISSIONS if is_root else
                              (prof.permissions if prof else rbac.LEGACY_PERMISSIONS)),
        "two_factor_enabled": bool(prof and prof.totp_enabled),
        "created_at": u.created_at, "last_login": last[0], "last_active": last[1], "live_sessions": int(live),
        "last_login_ip": prof.last_login_ip if prof else None,
        "created_by": prof.created_by if prof else None,
    }


def _target(db: Session, admin_id: str, ctx: AdminContext) -> tuple[User, Optional[PlatformAdminProfile]]:
    user = db.get(User, admin_id)
    if user is None or not user.is_superadmin:
        raise HTTPException(status_code=404, detail="Administrator not found.")
    if user.id == rbac.root_user_id(db):
        raise HTTPException(status_code=403, detail="The root administrator cannot be changed.")
    if user.id == ctx.id:
        raise HTTPException(status_code=403, detail="You cannot change your own administrator account here.")
    return user, db.query(PlatformAdminProfile).filter(PlatformAdminProfile.user_id == user.id).first()


# ─── Identity & catalogue ─────────────────────────────────────────────────

@router.get("/me")
def me(ctx: AdminContext = Depends(require())):
    return {"id": ctx.id, "name": ctx.user.full_name, "email": ctx.user.email, "is_root": ctx.is_root,
            "permissions": sorted(ctx.permissions),
            "two_factor_enabled": bool(ctx.profile and ctx.profile.totp_enabled)}


@router.get("/permissions")
def permissions(ctx: AdminContext = Depends(require("admins.manage"))):
    return {"permissions": [{"key": k, "description": v, "root_only": k in rbac.ROOT_ONLY}
                            for k, v in rbac.PERMISSIONS.items()],
            "presets": rbac.PRESETS}


# ─── Admin accounts (root only) ───────────────────────────────────────────

class AdminCreate(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    email: EmailStr
    password: Optional[str] = Field(default=None, min_length=10, max_length=128)
    preset: Optional[str] = None
    permissions: Optional[list[str]] = None


class AdminUpdate(BaseModel):
    full_name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    preset: Optional[str] = None
    permissions: Optional[list[str]] = None


class PasswordBody(BaseModel):
    password: str = Field(min_length=1, max_length=256)
    reason: Optional[str] = Field(default=None, max_length=300)


def _perm_list(ctx: AdminContext, preset: Optional[str], perms: Optional[list[str]]) -> tuple[str, list[str]]:
    if preset:
        if preset not in rbac.PRESETS:
            raise HTTPException(status_code=422, detail="Unknown role preset.")
        return preset, rbac.grantable(ctx, rbac.PRESETS[preset])
    if perms is None:
        raise HTTPException(status_code=422, detail="Choose a role preset or a permission list.")
    return "custom", rbac.grantable(ctx, perms)


@router.get("")
def list_admins(ctx: AdminContext = Depends(require("admins.manage")), db: Session = Depends(get_db)):
    root_id = rbac.root_user_id(db)
    profiles = {p.user_id: p for p in db.scalars(select(PlatformAdminProfile))}
    users = db.scalars(select(User).where(User.is_superadmin.is_(True)).order_by(User.created_at)).all()
    return [_admin_view(db, u, root_id, profiles.get(u.id)) for u in users]


@router.post("", status_code=201)
def create_admin(data: AdminCreate, ctx: AdminContext = Depends(require("admins.manage")), db: Session = Depends(get_db)):
    label, perms = _perm_list(ctx, data.preset, data.permissions)
    email = data.email.strip().lower()
    user = db.query(User).filter(func.lower(User.email) == email).first()
    if user is not None and user.is_superadmin:
        raise HTTPException(status_code=409, detail="That person is already a super admin.")
    if user is None:
        if not data.password:
            raise HTTPException(status_code=422, detail="A password of at least 10 characters is required for a new account.")
        user = User(email=email, full_name=data.full_name.strip(), hashed_password=get_password_hash(data.password),
                    is_active=True, email_verified=True, is_superadmin=True)
        db.add(user)
    else:
        user.is_superadmin, user.is_active = True, True
    db.flush()
    db.add(PlatformAdminProfile(user_id=user.id, is_root=False, role_label=label, permissions=perms, created_by=ctx.id))
    audit(db, ctx, "ADMIN_CREATED", resource_type="admin", resource_id=user.id, after={"email": email, "role": label, "permissions": perms})
    db.commit()
    return _admin_view(db, user, rbac.root_user_id(db), db.query(PlatformAdminProfile).filter_by(user_id=user.id).first())


@router.patch("/{admin_id}")
def update_admin(admin_id: str, data: AdminUpdate, ctx: AdminContext = Depends(require("admins.manage")),
                 db: Session = Depends(get_db)):
    user, prof = _target(db, admin_id, ctx)
    if prof is None:
        prof = PlatformAdminProfile(user_id=user.id, permissions=sorted(rbac.LEGACY_PERMISSIONS), role_label="legacy",
                                    created_by=ctx.id)
        db.add(prof)
    before = {"name": user.full_name, "role": prof.role_label, "permissions": list(prof.permissions or [])}
    if data.full_name:
        user.full_name = data.full_name.strip()
    if data.preset or data.permissions is not None:
        prof.role_label, prof.permissions = _perm_list(ctx, data.preset, data.permissions)
        rbac.revoke_user_sessions(db, user.id, "permissions_changed")  # tokens re-evaluate on next sign-in
    audit(db, ctx, "ADMIN_PERMISSIONS_CHANGED", resource_type="admin", resource_id=user.id, before=before,
          after={"name": user.full_name, "role": prof.role_label, "permissions": list(prof.permissions or [])})
    db.commit()
    return _admin_view(db, user, rbac.root_user_id(db), prof)


@router.post("/{admin_id}/deactivate")
def deactivate_admin(admin_id: str, ctx: AdminContext = Depends(require("admins.manage")), db: Session = Depends(get_db)):
    user, prof = _target(db, admin_id, ctx)
    if prof is None:
        prof = PlatformAdminProfile(user_id=user.id, permissions=sorted(rbac.LEGACY_PERMISSIONS), role_label="legacy", created_by=ctx.id)
        db.add(prof)
    prof.deactivated_at, user.is_active = _now(), False
    n = rbac.revoke_user_sessions(db, user.id, "admin_deactivated")
    audit(db, ctx, "ADMIN_DEACTIVATED", resource_type="admin", resource_id=user.id, note=f"{n} sessions revoked")
    db.commit()
    return {"status": "deactivated", "sessions_revoked": n}


@router.post("/{admin_id}/reactivate")
def reactivate_admin(admin_id: str, ctx: AdminContext = Depends(require("admins.manage")), db: Session = Depends(get_db)):
    user, prof = _target(db, admin_id, ctx)
    if prof is not None:
        prof.deactivated_at = None
    user.is_active = True
    audit(db, ctx, "ADMIN_REACTIVATED", resource_type="admin", resource_id=user.id)
    db.commit()
    return {"status": "active"}


@router.post("/{admin_id}/remove")
def remove_admin(admin_id: str, body: PasswordBody, ctx: AdminContext = Depends(require("admins.manage")),
                 db: Session = Depends(get_db)):
    """Removes super admin rights (the account stays as an ordinary user). Needs the root admin's password."""
    user, prof = _target(db, admin_id, ctx)
    rbac.verify_admin_password(db, ctx, body.password)
    user.is_superadmin = False
    if prof is not None:
        db.delete(prof)
    n = rbac.revoke_user_sessions(db, user.id, "admin_removed")
    audit(db, ctx, "ADMIN_REMOVED", resource_type="admin", resource_id=user.id, note=body.reason or f"{n} sessions revoked")
    db.commit()
    return {"status": "removed", "sessions_revoked": n}


@router.post("/{admin_id}/revoke-sessions")
def revoke_admin_sessions(admin_id: str, ctx: AdminContext = Depends(require("security.manage")),
                          db: Session = Depends(get_db)):
    user = db.get(User, admin_id)
    if user is None or not user.is_superadmin:
        raise HTTPException(status_code=404, detail="Administrator not found.")
    if user.id == rbac.root_user_id(db) and user.id != ctx.id:
        raise HTTPException(status_code=403, detail="Only the root administrator can revoke their own sessions.")
    n = rbac.revoke_user_sessions(db, user.id, "revoked_by_admin", keep=ctx.session_id if user.id == ctx.id else None)
    audit(db, ctx, "ADMIN_SESSIONS_REVOKED", resource_type="admin", resource_id=user.id, note=f"{n} sessions")
    db.commit()
    return {"revoked": n}


@router.get("/sessions")
def admin_sessions(ctx: AdminContext = Depends(require("security.manage")), db: Session = Depends(get_db)):
    now = datetime.now(timezone.utc)
    rows = db.execute(select(AuthSession, User).join(User, User.id == AuthSession.user_id).where(
        User.is_superadmin.is_(True), AuthSession.revoked_at.is_(None)).order_by(AuthSession.last_used_at.desc())).all()
    out = []
    for s, u in rows:
        exp = s.expires_at if s.expires_at.tzinfo else s.expires_at.replace(tzinfo=timezone.utc)
        if exp < now:
            continue
        out.append({"id": s.id, "admin_id": u.id, "admin_name": u.full_name, "email": u.email, "ip": s.ip_address,
                    "device": s.user_agent, "created_at": s.created_at, "last_used_at": s.last_used_at,
                    "current": s.id == ctx.session_id})
    return out


@router.post("/sessions/{session_id}/revoke")
def revoke_one_session(session_id: str, ctx: AdminContext = Depends(require("security.manage")),
                       db: Session = Depends(get_db)):
    s = db.get(AuthSession, session_id)
    owner = db.get(User, s.user_id) if s else None
    if s is None or owner is None or not owner.is_superadmin:
        raise HTTPException(status_code=404, detail="Session not found.")
    if owner.id == rbac.root_user_id(db) and owner.id != ctx.id:
        raise HTTPException(status_code=403, detail="Only the root administrator can revoke their own sessions.")
    s.revoked_at, s.revoked_reason = datetime.now(timezone.utc), "revoked_by_admin"
    audit(db, ctx, "ADMIN_SESSION_REVOKED", resource_type="admin", resource_id=owner.id, note=session_id)
    db.commit()
    return {"status": "revoked"}


@router.get("/{admin_id}/activity")
def admin_activity(admin_id: str, response: Response, limit: int = Query(50, ge=1, le=200), offset: int = Query(0, ge=0),
                   ctx: AdminContext = Depends(require("audit.read")), db: Session = Depends(get_db)):
    q = select(AuditLog).where(AuditLog.workspace_id == rbac.PLATFORM, AuditLog.user_id == admin_id)
    response.headers["X-Total-Count"] = str(db.scalar(select(func.count()).select_from(q.subquery())) or 0)
    return [_event(r, {}) for r in db.scalars(q.order_by(AuditLog.created_at.desc()).offset(offset).limit(limit))]


# ─── Two-factor authentication (own account) ──────────────────────────────

class CodeBody(BaseModel):
    code: str = Field(min_length=6, max_length=10)


class DisableBody(CodeBody):
    password: str


def _my_profile(db: Session, ctx: AdminContext) -> PlatformAdminProfile:
    prof = ctx.profile
    if prof is None:
        prof = PlatformAdminProfile(user_id=ctx.id, is_root=ctx.is_root, role_label="root" if ctx.is_root else "legacy",
                                    permissions=sorted(ctx.permissions), created_by=None)
        db.add(prof)
        db.flush()
    return prof


@router.post("/me/2fa/setup")
def two_factor_setup(ctx: AdminContext = Depends(require()), db: Session = Depends(get_db)):
    prof = _my_profile(db, ctx)
    if prof.totp_enabled:
        raise HTTPException(status_code=409, detail="Two-factor authentication is already on.")
    prof.totp_secret = rbac.new_totp_secret()
    db.commit()
    return {"secret": prof.totp_secret, "otpauth_uri": rbac.totp_uri(prof.totp_secret, ctx.user.email)}


@router.post("/me/2fa/enable")
def two_factor_enable(body: CodeBody, ctx: AdminContext = Depends(require()), db: Session = Depends(get_db)):
    prof = _my_profile(db, ctx)
    if not prof.totp_secret or not rbac.verify_totp(prof.totp_secret, body.code):
        raise HTTPException(status_code=400, detail="That code is not valid. Check your authenticator app's clock.")
    prof.totp_enabled = True
    audit(db, ctx, "ADMIN_2FA_ENABLED", resource_type="admin", resource_id=ctx.id)
    db.commit()
    return {"two_factor_enabled": True}


@router.post("/me/2fa/disable")
def two_factor_disable(body: DisableBody, ctx: AdminContext = Depends(require()), db: Session = Depends(get_db)):
    prof = _my_profile(db, ctx)
    rbac.verify_admin_password(db, ctx, body.password)
    if not prof.totp_secret or not rbac.verify_totp(prof.totp_secret, body.code):
        raise HTTPException(status_code=400, detail="That code is not valid.")
    prof.totp_enabled, prof.totp_secret = False, None
    audit(db, ctx, "ADMIN_2FA_DISABLED", resource_type="admin", resource_id=ctx.id)
    db.commit()
    return {"two_factor_enabled": False}


# ─── Audit trail ──────────────────────────────────────────────────────────

def _event(r: AuditLog, actors: dict) -> dict:
    try:
        details = json.loads(r.details) if r.details else None
    except ValueError:
        details = {"note": r.details}
    actor = actors.get(r.user_id)
    return {"id": r.id, "action": r.action, "actor_id": r.user_id,
            "actor_name": actor.full_name if actor else (details or {}).get("actor", {}).get("name") if isinstance(details, dict) else None,
            "actor_email": actor.email if actor else None,
            "resource_type": r.resource_type, "resource_id": r.resource_id, "outcome": r.outcome or "success",
            "ip_address": r.ip_address, "created_at": r.created_at, "workspace_id": r.workspace_id,
            "before": details.get("before") if isinstance(details, dict) else None,
            "after": details.get("after") if isinstance(details, dict) else None,
            "note": details.get("note") if isinstance(details, dict) else None,
            "details": details}


def _event_query(actor_id, action, resource_type, outcome, q, start, end, scope):
    stmt = select(AuditLog)
    if scope != "all":
        stmt = stmt.where(AuditLog.workspace_id == rbac.PLATFORM)
    if actor_id:
        stmt = stmt.where(AuditLog.user_id == actor_id)
    if action:
        stmt = stmt.where(AuditLog.action == action)
    if resource_type:
        stmt = stmt.where(AuditLog.resource_type == resource_type)
    if outcome:
        stmt = stmt.where(AuditLog.outcome == outcome)
    if q:
        like = f"%{q.strip().lower()}%"
        stmt = stmt.where(or_(func.lower(AuditLog.action).like(like), func.lower(func.coalesce(AuditLog.details, "")).like(like),
                              func.lower(func.coalesce(AuditLog.resource_id, "")).like(like)))
    if start:
        stmt = stmt.where(AuditLog.created_at >= pa.parse_day(start, _now()))
    if end:
        stmt = stmt.where(AuditLog.created_at < pa.parse_day(end, _now()) + timedelta(days=1))
    return stmt


@audit_router.get("/events")
def audit_events(response: Response, actor_id: Optional[str] = None, action: Optional[str] = None,
                 resource_type: Optional[str] = None, outcome: Optional[str] = None, q: Optional[str] = Query(None, max_length=100),
                 start: Optional[str] = None, end: Optional[str] = None, scope: str = Query("platform", pattern="^(platform|all)$"),
                 limit: int = Query(50, ge=1, le=200), offset: int = Query(0, ge=0),
                 ctx: AdminContext = Depends(require("audit.read")), db: Session = Depends(get_db)):
    stmt = _event_query(actor_id, action, resource_type, outcome, q, start, end, scope)
    response.headers["X-Total-Count"] = str(db.scalar(select(func.count()).select_from(stmt.subquery())) or 0)
    rows = db.scalars(stmt.order_by(AuditLog.created_at.desc()).offset(offset).limit(limit)).all()
    actors = {u.id: u for u in db.scalars(select(User).where(User.id.in_({r.user_id for r in rows if r.user_id} or {"-"})))}
    return [_event(r, actors) for r in rows]


@audit_router.get("/actions")
def audit_actions(ctx: AdminContext = Depends(require("audit.read")), db: Session = Depends(get_db)):
    return sorted(a for (a,) in db.execute(select(AuditLog.action).where(AuditLog.workspace_id == rbac.PLATFORM).distinct()))


@audit_router.get("/events/export")
def audit_export(actor_id: Optional[str] = None, action: Optional[str] = None, resource_type: Optional[str] = None,
                 outcome: Optional[str] = None, q: Optional[str] = None, start: Optional[str] = None, end: Optional[str] = None,
                 ctx: AdminContext = Depends(require("audit.read", "analytics.export")), db: Session = Depends(get_db)):
    stmt = _event_query(actor_id, action, resource_type, outcome, q, start, end, "platform")
    rows = db.scalars(stmt.order_by(AuditLog.created_at.desc()).limit(10000)).all()
    actors = {u.id: u for u in db.scalars(select(User).where(User.id.in_({r.user_id for r in rows if r.user_id} or {"-"})))}
    table = [["Time (UTC)", "Admin", "Admin ID", "Action", "Target type", "Target ID", "Outcome", "IP", "Before", "After", "Note"]]
    for r in rows:
        e = _event(r, actors)
        table.append([r.created_at.isoformat(), e["actor_name"] or e["actor_email"] or "", r.user_id or "", r.action,
                      r.resource_type or "", r.resource_id or "", e["outcome"], r.ip_address or "",
                      json.dumps(e["before"]) if e["before"] is not None else "",
                      json.dumps(e["after"]) if e["after"] is not None else "", e["note"] or ""])
    audit(db, ctx, "AUDIT_EXPORTED", resource_type="audit", note=f"{len(rows)} rows")
    db.commit()
    return Response(pa.csv_text(table), media_type="text/csv",
                    headers={"Content-Disposition": 'attachment; filename="repsi-audit-log.csv"'})


@audit_router.get("/security/alerts")
def security_alerts(hours: int = Query(24, ge=1, le=168), ctx: AdminContext = Depends(require("audit.read")),
                    db: Session = Depends(get_db)):
    """Suspicious activity derived from the audit trail: failed sign-ins, new devices, denied access, rapid destructive actions."""
    since = _now() - timedelta(hours=hours)
    rows = db.scalars(select(AuditLog).where(AuditLog.workspace_id == rbac.PLATFORM, AuditLog.created_at >= since)
                      .order_by(AuditLog.created_at)).all()
    users = {u.id: u for u in db.scalars(select(User).where(User.is_superadmin.is_(True)))}
    alerts: list[dict] = []

    def name(uid):
        u = users.get(uid)
        return f"{u.full_name} ({u.email})" if u else (uid or "unknown")

    failed: dict[str, list[AuditLog]] = {}
    for r in rows:
        if r.action == "ADMIN_LOGIN_FAILED":
            failed.setdefault(r.user_id or "?", []).append(r)
    for uid, items in failed.items():
        for i, first in enumerate(items):
            burst = [x for x in items[i:] if x.created_at - first.created_at <= timedelta(minutes=rbac.FAILED_LOGIN_WINDOW_MINUTES)]
            if len(burst) >= rbac.FAILED_LOGIN_ALERT_THRESHOLD:
                alerts.append({"severity": "high", "type": "repeated_failed_logins", "admin_id": uid, "at": burst[-1].created_at,
                               "message": f"{len(burst)} failed sign-ins for {name(uid)} within {rbac.FAILED_LOGIN_WINDOW_MINUTES} minutes",
                               "ips": sorted({x.ip_address for x in burst if x.ip_address})})
                break
    for r in rows:
        if r.action == "ADMIN_LOGIN_NEW_DEVICE":
            alerts.append({"severity": "medium", "type": "new_device_login", "admin_id": r.user_id, "at": r.created_at,
                           "message": f"{name(r.user_id)} signed in from a new network ({r.ip_address})", "ips": [r.ip_address]})
    denied: dict[str, int] = {}
    for r in rows:
        if r.action == "ACCESS_DENIED":
            denied[r.user_id or "?"] = denied.get(r.user_id or "?", 0) + 1
    for uid, n in denied.items():
        if n >= 5:
            alerts.append({"severity": "medium", "type": "repeated_denied_access", "admin_id": uid, "at": rows[-1].created_at,
                           "message": f"{name(uid)} was refused {n} times (probing beyond their permissions?)", "ips": []})
    destructive = [r for r in rows if any(k in r.action for k in ("DELETE", "REMOVED", "SUSPEND", "BLOCK", "DEACTIVATED"))]
    by_admin: dict[str, list[AuditLog]] = {}
    for r in destructive:
        by_admin.setdefault(r.user_id or "?", []).append(r)
    for uid, items in by_admin.items():
        for i, first in enumerate(items):
            burst = [x for x in items[i:] if x.created_at - first.created_at <= timedelta(minutes=10)]
            if len(burst) >= 5:
                alerts.append({"severity": "high", "type": "rapid_destructive_actions", "admin_id": uid, "at": burst[-1].created_at,
                               "message": f"{name(uid)} performed {len(burst)} destructive actions within 10 minutes", "ips": []})
                break
    alerts.sort(key=lambda a: a["at"], reverse=True)
    return {"since": since, "count": len(alerts), "alerts": alerts}
