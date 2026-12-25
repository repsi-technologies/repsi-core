from typing import Optional
from fastapi import Header, HTTPException, Request, status, Depends
from jose import JWTError, jwt
from app.core.config import settings
from app.core.demo import refuse_if_demo_restricted
from app.services import tool_access
from app.core.security import decode_access_token


from app.core.database import get_db
from sqlalchemy.orm import Session


# While a workspace is suspended its users can still sign in, read their own session/billing state
# and see why access is restricted; everything else is refused until a super admin reactivates it.
SUSPENDED_WORKSPACE_ALLOWED_PATHS = (
    "/auth/", "/billing/trial-status", "/billing/entitlements", "/billing/plans", "/notifications",
)


def _refuse_if_suspended(ws, request: Optional[Request]) -> None:
    if ws is None or ws.is_active is not False:
        return
    path = request.url.path if request is not None else ""
    if request is not None and request.method == "GET" and any(seg in path for seg in SUSPENDED_WORKSPACE_ALLOWED_PATHS):
        return
    raise HTTPException(
        status_code=status.HTTP_403_FORBIDDEN,
        detail={
            "error_code": "WORKSPACE_SUSPENDED",
            "workspace_id": ws.id,
            "message": "This gym workspace is suspended. Contact REPSI support to reactivate it.",
        },
    )


def _refuse_if_read_only(db: Session, workspace_id: str, request: Optional[Request], role: Optional[str]) -> None:
    """Central SaaS read-only guard: blocks disallowed writes, never reads, check-ins, payments or exports."""
    if request is None or role == "SUPER_ADMIN":
        return
    from app.services.saas_billing import read_only_refusal

    detail = read_only_refusal(db, workspace_id, request.method, request.url.path)
    if detail:
        raise HTTPException(status_code=status.HTTP_402_PAYMENT_REQUIRED, detail=detail)


class TenantContext:
    def __init__(
        self,
        workspace_id: str,
        user_id: str,
        role: Optional[str] = None,
        session_id: Optional[str] = None,
        personal_mode: bool = False,
    ):
        self.workspace_id = workspace_id
        self.user_id = user_id
        self.role = role
        self.session_id = session_id
        # True when the token was issued for personal (independent) fitness mode, even if the
        # user also belongs to a gym. Used to keep re-issued sessions and /auth/me in that mode.
        self.personal_mode = personal_mode

    @property
    def session_hint(self) -> Optional[str]:
        """Workspace hint that reproduces this token's context when re-describing or re-issuing it."""
        if self.workspace_id:
            return self.workspace_id
        return "__personal__" if self.personal_mode else None


def _require_live_session(db: Session, payload: dict) -> Optional[str]:
    """Tokens bound to a server-side session stop working once it is revoked (logout, password change)."""
    sid = payload.get("sid")
    if not sid:
        return None  # issued before server-side sessions existed; valid until it expires
    from datetime import datetime, timezone
    from app.models.auth import AuthSession

    session = db.get(AuthSession, sid)
    expires = None
    if session is not None and session.expires_at is not None:
        expires = session.expires_at if session.expires_at.tzinfo else session.expires_at.replace(tzinfo=timezone.utc)
    if (
        session is None
        or session.user_id != payload.get("sub")
        or session.revoked_at is not None
        or (expires is not None and expires < datetime.now(timezone.utc))
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Your session has ended. Please sign in again.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return sid


def get_current_tenant(
    request: Request = None,
    authorization: Optional[str] = Header(None),
    x_workspace_id: Optional[str] = Header(None),
    db: Session = Depends(get_db)
) -> TenantContext:
    """
    Extracts authenticated tenant context securely from JWT claims.
    Header override (X-Workspace-ID) is strictly restricted to SUPER_ADMIN.
    """
    token = None
    if authorization and authorization.startswith("Bearer "):
        token = authorization.split(" ")[1]

    payload = decode_access_token(token) if token else None

    if payload and payload.get("sub"):
        user_id = payload.get("sub")
        jwt_workspace_id = payload.get("workspace_id")
        role = payload.get("role")

        session_id = _require_live_session(db, payload)
        if payload.get("imp") and request is not None and request.method not in ("GET", "HEAD", "OPTIONS"):
            # Support mode (a super admin viewing this account) never writes, whatever the endpoint.
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN,
                                detail="Support view is read-only. Exit support mode to make changes.")
        from app.models.user import User, Workspace, WorkspaceMember

        if role != "SUPER_ADMIN" and request is not None and "/auth/" not in request.url.path:
            from app.api.v1.superadmin_platform import maintenance_state

            maintenance = maintenance_state(db)
            if maintenance:
                raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                                    detail={"error_code": "MAINTENANCE", "message": maintenance["message"]})

        if role == "SUPER_ADMIN":
            # The role claim alone is not trusted: the account must still be an active super admin.
            account = db.get(User, user_id)
            if account is None or not account.is_active or not account.is_superadmin:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="Your session is no longer valid.",
                    headers={"WWW-Authenticate": "Bearer"},
                )
            workspace_id = x_workspace_id or jwt_workspace_id
            return TenantContext(
                workspace_id=workspace_id or "platform", user_id=user_id, role="SUPER_ADMIN", session_id=session_id
            )

        # A header may switch workspace, but membership in that workspace is verified below.
        workspace_id = x_workspace_id or jwt_workspace_id

        if workspace_id:
            # Strictly verify tenant isolation and active membership in the workspace
            ws = db.query(Workspace).filter(
                (Workspace.id == workspace_id) | (Workspace.slug == workspace_id)
            ).first()
            actual_ws_id = ws.id if ws else workspace_id

            member = db.query(WorkspaceMember).filter(
                WorkspaceMember.workspace_id == actual_ws_id,
                WorkspaceMember.user_id == user_id,
            ).first()
            if not member or not member.is_active:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Access denied. You do not have an active account in this gym workspace.",
                )
            _refuse_if_suspended(ws, request)
            refuse_if_demo_restricted(ws, request)
            role = member.role.value if hasattr(member.role, "value") else str(member.role)
            _refuse_if_read_only(db, actual_ws_id, request, role)
            tool_access.enforce(db, ws, request, role)
            return TenantContext(workspace_id=actual_ws_id, user_id=user_id, role=role, session_id=session_id)

        # Respect explicit personal fitness context switch when no workspace header is set
        if not workspace_id and payload.get("mode") == "personal":
            return TenantContext(workspace_id="", user_id=user_id, role="USER", session_id=session_id, personal_mode=True)

        # Fallback to user's first active workspace membership if no workspace_id was passed
        first_member = db.query(WorkspaceMember).filter(
            WorkspaceMember.user_id == user_id,
            WorkspaceMember.is_active == True,
        ).first()
        if first_member:
            first_ws = db.get(Workspace, first_member.workspace_id)
            _refuse_if_suspended(first_ws, request)
            refuse_if_demo_restricted(first_ws, request)
            resolved_role = first_member.role.value if hasattr(first_member.role, "value") else str(first_member.role)
            _refuse_if_read_only(db, first_member.workspace_id, request, resolved_role)
            tool_access.enforce(db, first_ws, request, resolved_role)
            return TenantContext(
                workspace_id=first_member.workspace_id, user_id=user_id, role=resolved_role, session_id=session_id
            )

        # User has no active workspaces (e.g. freshly created user before workspace assignment)
        return TenantContext(workspace_id="", user_id=user_id, role=role or "USER", session_id=session_id)

    raise HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Authentication token required" if not authorization else "Invalid or expired authentication token",
        headers={"WWW-Authenticate": "Bearer"},
    )


ORG_ADMIN_ROLES = ("OWNER", "ADMIN", "SUPER_ADMIN")
BRANCH_MANAGER_ROLES = ("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")


def get_current_user(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Resolves the signed-in User row (works before the user belongs to any workspace)."""
    from app.models.user import User

    user = db.query(User).filter(User.id == tenant.user_id).first()
    if not user or not user.is_active:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Your session is no longer valid.")
    return user


def require_roles(*roles: str):
    """Dependency factory: the caller must hold one of `roles` in the active workspace."""

    def checker(tenant: TenantContext = Depends(get_current_tenant)) -> TenantContext:
        if not tenant.workspace_id or tenant.role not in roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You don't have permission to perform this action.",
            )
        return tenant

    return checker
