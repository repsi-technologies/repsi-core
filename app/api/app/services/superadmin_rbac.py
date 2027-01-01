"""
Role-based access control for platform (super admin) accounts.

Every super admin is a `User` with `is_superadmin`. What they may do is decided here, on the server:

- The root admin (a `PlatformAdminProfile.is_root`, or the SUPERADMIN_EMAIL account, or, when no root
  is configured at all, the oldest active super admin so nobody is ever locked out) holds every
  permission and is the only one who can create, edit or remove other admins.
- Other admins hold the explicit permission list stored on their profile.
- A super admin without a profile (created before RBAC existed) keeps their previous access to
  everything except admin management, so upgrading never breaks a working account.
- Nobody can grant a permission they do not hold, change the root admin, or edit their own permissions.
"""
from __future__ import annotations

import base64
import hashlib
import hmac
import json
import secrets
import struct
import time
from dataclasses import dataclass, field
from typing import Iterable, Optional

from fastapi import Depends, HTTPException, Request, status
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.database import get_db
from app.core.audit import record_audit
from app.middleware.tenant import TenantContext, get_current_tenant
from app.models.platform_admin import PlatformAdminProfile
from app.models.user import User
from app.services import message_log

PLATFORM = "platform"

PERMISSIONS: dict[str, str] = {
    "overview.read": "View the platform overview and task center",
    "users.read": "View users and user profiles",
    "users.write": "Create, edit, suspend, block and verify users; reset passwords",
    "users.delete": "Delete users",
    "users.impersonate": "Open a read-only support view of a user's account",
    "gyms.read": "View gyms, owners, trainers and members",
    "gyms.write": "Create, edit, approve, reject and suspend gyms",
    "gyms.delete": "Permanently delete gyms",
    "billing.read": "View plans, subscriptions, payments, refunds and coupons",
    "billing.write": "Change plans, extend subscriptions, manage coupons",
    "shop.read": "View shop products and affiliate performance",
    "shop.write": "Create and edit shop products and affiliate partners",
    "shop.approve": "Approve or reject products submitted by other admins",
    "content.read": "View blog posts, drafts included",
    "content.write": "Write, publish and delete blog posts",
    "comms.read": "View email and notification history and templates",
    "comms.send": "Send emails and notifications, manage templates",
    "analytics.read": "View platform analytics",
    "analytics.export": "Export analytics and user data",
    "support.read": "View support tickets",
    "support.write": "Reply to, assign and resolve support tickets",
    "audit.read": "View audit logs and security alerts",
    "security.manage": "Manage admin sessions and security settings",
    "settings.read": "View system settings",
    "settings.write": "Change system settings and maintenance mode",
    "features.manage": "Manage feature flags and rollouts",
    "health.read": "View system health",
    "admins.manage": "Create, edit and remove other super admins (root only)",
}
ROOT_ONLY = frozenset({"admins.manage"})
ALL_PERMISSIONS = frozenset(PERMISSIONS)
LEGACY_PERMISSIONS = ALL_PERMISSIONS - ROOT_ONLY

_READ = ("overview.read", "users.read", "gyms.read", "billing.read", "shop.read", "comms.read", "analytics.read",
         "support.read", "content.read", "health.read")
PRESETS: dict[str, list[str]] = {
    "support_agent": ["overview.read", "users.read", "gyms.read", "support.read", "support.write",
                      "comms.read", "users.impersonate"],
    "finance": ["overview.read", "billing.read", "billing.write", "gyms.read", "analytics.read", "analytics.export"],
    "content_manager": ["overview.read", "shop.read", "shop.write", "content.read", "content.write", "comms.read", "comms.send"],
    "analyst": ["overview.read", "analytics.read", "analytics.export", "users.read", "gyms.read", "health.read"],
    "read_only": list(_READ),
}


# ─── Context ──────────────────────────────────────────────────────────────

@dataclass
class AdminContext:
    user: User
    profile: Optional[PlatformAdminProfile]
    is_root: bool
    permissions: frozenset
    ip: str = "unknown"
    agent: str = ""
    session_id: Optional[str] = None
    extra: dict = field(default_factory=dict)

    @property
    def id(self) -> str:
        return self.user.id

    def has(self, permission: str) -> bool:
        return permission in self.permissions


def _client_ip(request: Optional[Request]) -> str:
    from app.core.rate_limit import client_ip

    return client_ip(request) if request is not None else "unknown"


def root_user_id(db: Session) -> Optional[str]:
    """The id of the root admin: explicit profile, then SUPERADMIN_EMAIL, then the oldest active super admin."""
    prof = db.query(PlatformAdminProfile).filter(PlatformAdminProfile.is_root.is_(True)).first()
    if prof:
        return prof.user_id
    email = (settings.SUPERADMIN_EMAIL or "").strip().lower()
    if email:
        u = db.query(User).filter(func.lower(User.email) == email, User.is_superadmin.is_(True)).first()
        if u:
            return u.id
    oldest = (db.query(User).filter(User.is_superadmin.is_(True), User.is_active.is_(True))
              .order_by(User.created_at.asc(), User.id.asc()).first())
    return oldest.id if oldest else None


def build_context(db: Session, user: User, request: Optional[Request] = None, session_id: Optional[str] = None) -> AdminContext:
    profile = db.query(PlatformAdminProfile).filter(PlatformAdminProfile.user_id == user.id).first()
    if profile is not None and profile.deactivated_at is not None:
        raise HTTPException(status_code=403, detail="This administrator account has been deactivated.")
    is_root = root_user_id(db) == user.id
    if is_root:
        perms = ALL_PERMISSIONS
    elif profile is None:
        perms = LEGACY_PERMISSIONS
    else:
        perms = frozenset(p for p in (profile.permissions or []) if p in PERMISSIONS and p not in ROOT_ONLY)
    return AdminContext(user=user, profile=profile, is_root=is_root, permissions=perms,
                        ip=_client_ip(request), agent=(request.headers.get("user-agent", "")[:255] if request else ""),
                        session_id=session_id)


def resolve_admin(db: Session, tenant: TenantContext, request: Optional[Request] = None) -> AdminContext:
    if not tenant.user_id:
        raise HTTPException(status_code=401, detail="Authentication token required for Super Admin endpoints.",
                            headers={"WWW-Authenticate": "Bearer"})
    user = db.get(User, tenant.user_id)
    if user is None or not user.is_active:
        raise HTTPException(status_code=401, detail="User not found or session invalid.")
    if not user.is_superadmin or tenant.role != "SUPER_ADMIN":
        raise HTTPException(status_code=403, detail="Access denied. Super Admin privileges required.")
    return build_context(db, user, request, tenant.session_id)


def require(*permissions: str):
    """FastAPI dependency: the caller must be an active super admin holding every listed permission."""
    for p in permissions:
        assert p in PERMISSIONS, f"unknown permission {p}"

    def dependency(request: Request, tenant: TenantContext = Depends(get_current_tenant),
                   db: Session = Depends(get_db)) -> AdminContext:
        ctx = resolve_admin(db, tenant, request)
        missing = [p for p in permissions if not ctx.has(p)]
        if missing:
            audit(db, ctx, "ACCESS_DENIED", resource_type="permission", resource_id=",".join(missing),
                  outcome="denied", note=f"{request.method} {request.url.path}")
            db.commit()
            raise HTTPException(status_code=403, detail=f"Your administrator role does not allow this ({missing[0]}).")
        return ctx

    return dependency


# ─── Legacy route protection ──────────────────────────────────────────────

_LEGACY_MAP = {
    # first path segment after /superadmin/ -> (read permission, write permission)
    "overview": ("overview.read", "settings.write"),
    "revenue": ("billing.read", "billing.write"),
    "search": ("overview.read", "overview.read"),
    "workspaces": ("gyms.read", "gyms.write"),
    "members": ("users.read", "users.write"),
    "trainers": ("users.read", "users.write"),
    "users": ("users.read", "users.write"),
    "audit-logs": ("audit.read", "audit.read"),
    "system-health": ("health.read", "health.read"),
    "payments": ("billing.read", "billing.write"),
    "broadcast": ("comms.send", "comms.send"),
    "broadcasts": ("comms.read", "comms.send"),
    "subscriptions": ("billing.read", "billing.write"),
    "support": ("support.read", "support.write"),
    "ai": ("analytics.read", "settings.write"),
}


def legacy_permission(path: str, method: str) -> str:
    """Permission the pre-RBAC super admin routes (and shop/support admin routes) require."""
    write = method.upper() not in ("GET", "HEAD", "OPTIONS")
    parts = [p for p in path.split("/") if p]
    if "shop" in parts and "admin" in parts:
        return "shop.write" if write else "shop.read"
    if "superadmin" in parts:
        rest = parts[parts.index("superadmin") + 1:]
        seg = rest[0] if rest else ""
        if seg in ("workspaces", "members") and "delete-permanently" in rest:
            return "gyms.delete" if seg == "workspaces" else "users.delete"
        if seg == "users" and method.upper() == "DELETE":
            return "users.delete"
        read, wr = _LEGACY_MAP.get(seg, ("overview.read", "settings.write"))
        return wr if write else read
    return "settings.write" if write else "overview.read"


def enforce_legacy(request: Request, tenant: TenantContext, db: Session) -> AdminContext:
    ctx = resolve_admin(db, tenant, request)
    needed = legacy_permission(request.url.path, request.method)
    if not ctx.has(needed):
        audit(db, ctx, "ACCESS_DENIED", resource_type="permission", resource_id=needed, outcome="denied",
              note=f"{request.method} {request.url.path}")
        db.commit()
        raise HTTPException(status_code=403, detail=f"Your administrator role does not allow this ({needed}).")
    return ctx


def legacy_guard(request: Request, tenant: TenantContext = Depends(get_current_tenant),
                 db: Session = Depends(get_db)) -> None:
    """Router-level dependency for the original super admin routers: adds RBAC without touching handlers."""
    enforce_legacy(request, tenant, db)


# ─── Audit ────────────────────────────────────────────────────────────────

def audit(db: Session, ctx: Optional[AdminContext], action: str, *, resource_type: Optional[str] = None,
          resource_id: Optional[str] = None, before=None, after=None, note: Optional[str] = None,
          outcome: str = "success", actor_id: Optional[str] = None, ip: Optional[str] = None) -> None:
    """Adds a platform audit row (caller commits): who, what, target, when (created_at), where, before/after."""
    details: dict = {}
    if ctx is not None:
        details["actor"] = {"id": ctx.user.id, "name": ctx.user.full_name, "email": ctx.user.email}
    if before is not None:
        details["before"] = before
    if after is not None:
        details["after"] = after
    if note:
        details["note"] = note
    record_audit(db, PLATFORM, (ctx.user.id if ctx else actor_id), action, resource_type=resource_type,
                 resource_id=resource_id, outcome=outcome, details=details or None,
                 ip_address=(ctx.ip if ctx else ip))


def verify_admin_password(db: Session, ctx: AdminContext, password: str) -> None:
    """Destructive operations re-check the acting admin's password."""
    from app.core.security import verify_password

    if not password or not verify_password(password, ctx.user.hashed_password):
        audit(db, ctx, "REAUTH_FAILED", outcome="denied")
        db.commit()
        raise HTTPException(status_code=401, detail="Your password was not accepted.")


def grantable(ctx: AdminContext, requested: Iterable[str]) -> list[str]:
    """Validates a permission list: known keys only, never root-only, never more than the grantor holds."""
    out: list[str] = []
    for p in requested:
        if p not in PERMISSIONS:
            raise HTTPException(status_code=422, detail=f"Unknown permission '{p}'.")
        if p in ROOT_ONLY:
            raise HTTPException(status_code=403, detail=f"'{p}' cannot be delegated.")
        if not ctx.has(p):
            raise HTTPException(status_code=403, detail=f"You cannot grant '{p}' because you do not hold it.")
        if p not in out:
            out.append(p)
    return out


# ─── TOTP (RFC 6238, SHA-1, 6 digits, 30 s) ───────────────────────────────

def new_totp_secret() -> str:
    return base64.b32encode(secrets.token_bytes(20)).decode().rstrip("=")


def _hotp(secret: str, counter: int) -> str:
    key = base64.b32decode(secret + "=" * (-len(secret) % 8), casefold=True)
    digest = hmac.new(key, struct.pack(">Q", counter), hashlib.sha1).digest()
    offset = digest[-1] & 0x0F
    code = (struct.unpack(">I", digest[offset:offset + 4])[0] & 0x7FFFFFFF) % 1_000_000
    return f"{code:06d}"


def totp_now(secret: str, at: Optional[float] = None) -> str:
    return _hotp(secret, int((at or time.time()) // 30))


def verify_totp(secret: str, code: str, window: int = 1) -> bool:
    code = (code or "").strip().replace(" ", "")
    if not (code.isdigit() and len(code) == 6):
        return False
    step = int(time.time() // 30)
    return any(hmac.compare_digest(_hotp(secret, step + d), code) for d in range(-window, window + 1))


def totp_uri(secret: str, email: str) -> str:
    return f"otpauth://totp/REPSI%20Admin:{email}?secret={secret}&issuer=REPSI%20Admin"


# ─── Login hooks (called from /auth/login) ────────────────────────────────

FAILED_LOGIN_WINDOW_MINUTES = 15
FAILED_LOGIN_ALERT_THRESHOLD = 5


def admin_login_precheck(db: Session, user: User, totp_code: Optional[str], ip: str) -> None:
    """Raises 401 when the admin has 2FA on and the code is missing or wrong. Records the failure."""
    profile = db.query(PlatformAdminProfile).filter(PlatformAdminProfile.user_id == user.id).first()
    if profile is None:
        return
    if profile.deactivated_at is not None:
        raise HTTPException(status_code=403, detail="This administrator account has been deactivated.")
    if profile.totp_enabled and profile.totp_secret:
        if not totp_code:
            raise HTTPException(status_code=401, detail="Two-factor code required.",
                                headers={"X-2FA-Required": "true"})
        if not verify_totp(profile.totp_secret, totp_code):
            record_audit(db, PLATFORM, user.id, "ADMIN_LOGIN_FAILED", resource_type="admin", resource_id=user.id,
                         outcome="failed", details={"reason": "bad_2fa_code"}, ip_address=ip)
            db.commit()
            raise HTTPException(status_code=401, detail="Two-factor code is incorrect.",
                                headers={"X-2FA-Required": "true"})


def record_admin_login(db: Session, user: User, ip: str, agent: str) -> None:
    """Audit row for a successful admin sign-in, plus a new-device alert (audit + email, best effort)."""
    from app.models.auth import AuthSession
    from app.models.system import Notification

    profile = db.query(PlatformAdminProfile).filter(PlatformAdminProfile.user_id == user.id).first()
    known = db.query(AuthSession.id).filter(AuthSession.user_id == user.id, AuthSession.ip_address == ip).count() > 1
    record_audit(db, PLATFORM, user.id, "ADMIN_LOGIN", resource_type="admin", resource_id=user.id,
                 details={"actor": {"id": user.id, "email": user.email}, "agent": agent[:120]}, ip_address=ip)
    mailed = None
    new_device = profile is not None and profile.last_login_ip not in (None, ip)
    if profile is not None:
        profile.last_login_ip, profile.last_login_agent = ip, agent[:255]
    if new_device or (profile is None and not known and db.query(AuthSession).filter(AuthSession.user_id == user.id).count() > 1):
        record_audit(db, PLATFORM, user.id, "ADMIN_LOGIN_NEW_DEVICE", resource_type="admin", resource_id=user.id,
                     outcome="alert", details={"ip": ip, "agent": agent[:120]}, ip_address=ip)
        db.add(Notification(workspace_id=PLATFORM, user_id=user.id, title="New admin sign-in",
                            message=f"Your admin account signed in from a new network ({ip}). "
                                    "If this was not you, revoke your sessions."))
        try:
            from app.core.email import send_notification_email

            mailed = send_notification_email(user.email, "New REPSI admin sign-in",
                                             f"Your REPSI admin account signed in from {ip}.\nIf this was not you, "
                                             "revoke your sessions in Super Admins > Sessions and change your password.")[0]
        except Exception:
            pass
    db.commit()
    message_log.record_email(db, "alert", {"sent": True, "failed": False}.get(mailed))


def record_admin_logout(db: Session, user_id: str) -> None:
    record_audit(db, PLATFORM, user_id, "ADMIN_LOGOUT", resource_type="admin", resource_id=user_id)
    db.commit()


def record_failed_admin_login(db: Session, identifier: str, ip: str) -> None:
    """Failed password attempts against an admin account (silent for non-admins)."""
    from app.models.user import User as U

    ident = (identifier or "").strip().lower()
    user = db.query(U).filter(func.lower(U.email) == ident).first() if "@" in ident else None
    if user is None or not user.is_superadmin:
        return
    record_audit(db, PLATFORM, user.id, "ADMIN_LOGIN_FAILED", resource_type="admin", resource_id=user.id,
                 outcome="failed", details={"reason": "bad_password"}, ip_address=ip)
    db.commit()


def json_safe(value):
    return json.loads(json.dumps(value, default=str))


def revoke_user_sessions(db: Session, user_id: str, reason: str, keep: Optional[str] = None) -> int:
    """Revokes every live session of a user (caller commits). Their access tokens stop working at once."""
    from datetime import datetime, timezone

    from app.models.auth import AuthSession

    q = db.query(AuthSession).filter(AuthSession.user_id == user_id, AuthSession.revoked_at.is_(None))
    if keep:
        q = q.filter(AuthSession.id != keep)
    now = datetime.now(timezone.utc)
    n = 0
    for s in q.all():
        s.revoked_at, s.revoked_reason = now, reason
        n += 1
    return n
