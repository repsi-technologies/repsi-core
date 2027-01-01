"""
Organization invitations.

- Only owners, admins and managers can invite, and only into their own organization.
  Managers may invite members, trainers and staff; admins up to managers; owners anyone.
- One pending invitation per (organization, email): re-inviting replaces the old token.
- Acceptance resolves to the canonical account for the invited email:
    * signed-in caller  -> must be that account (same email, or the invited phone verified);
    * no account yet    -> a new account is created (the emailed token proves the email);
    * account exists but caller is signed out -> 409, sign in first (passwords are never
      overwritten by an invitation).
- Granted branch access comes from the invitation and is validated against the org.
"""
import hashlib
import json
import re
import secrets
from datetime import date, datetime, timedelta, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, Header, HTTPException, Request, status
from pydantic import BaseModel, ConfigDict, EmailStr, Field
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.database import get_db
from app.core.email import send_direct_credentials_email, send_gym_invitation
from app.core.phone import mask_phone, normalize_phone, optional_phone
from app.core.rate_limit import client_ip, enforce_rate_limit
from app.core.security import decode_access_token, get_password_hash
from app.middleware.entitlements import assert_capacity
from app.middleware.tenant import TenantContext, get_current_tenant, require_roles
from app.models.attendance import GymLocation
from app.models.invitation import GymInvitation, InvitationRole, InvitationStatus
from app.models.member import Member, MemberStatus
from app.models.personal import GymJoinRequest
from app.models.trainer import Trainer, TrainerStatus
from app.models.user import User, UserRole, Workspace, WorkspaceMember
from app.schemas.auth import PASSWORD_MIN_LENGTH, Token
from app.services import message_log, tool_access
from app.services.auth import UNUSABLE_PASSWORD, AuthService, normalize_email
from app.services.billing import STAFF_LIMIT_ROLES
from app.services.organization import OrganizationService

router = APIRouter(prefix="/invitations", tags=["Invitations"])

INVITE_TTL_DAYS = 7
ROLE_MAP = {
    InvitationRole.MEMBER: UserRole.USER,
    InvitationRole.TRAINER: UserRole.TRAINER,
    InvitationRole.STAFF: UserRole.STAFF,
    InvitationRole.MANAGER: UserRole.MANAGER,
    InvitationRole.ADMIN: UserRole.ADMIN,
}
# Which invitation roles each inviter role may grant.
GRANTABLE = {
    "SUPER_ADMIN": set(InvitationRole),
    "OWNER": set(InvitationRole),
    "ADMIN": {InvitationRole.MEMBER, InvitationRole.TRAINER, InvitationRole.STAFF, InvitationRole.MANAGER},
    "MANAGER": {InvitationRole.MEMBER, InvitationRole.TRAINER, InvitationRole.STAFF},
}


class InvitationCreateRequest(BaseModel):
    name: str = Field(min_length=2, max_length=255)
    email: EmailStr
    phone: Optional[str] = Field(default=None, max_length=32)
    phone_country: Optional[str] = Field(default=None, max_length=2)
    role: InvitationRole
    specialization: Optional[str] = Field(default=None, max_length=150)
    branch_ids: list[str] = Field(default_factory=list, max_length=200)


class InvitationResponse(BaseModel):
    id: str
    workspace_id: str
    email: str
    name: str
    phone: Optional[str] = None
    role: InvitationRole
    specialization: Optional[str] = None
    status: InvitationStatus
    expires_at: datetime
    created_at: datetime
    accepted_at: Optional[datetime] = None
    branch_ids: list[str] = []
    invited_by_name: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class InvitationVerifyResponse(BaseModel):
    id: str
    email: str
    name: str
    role: InvitationRole
    gym_name: str
    gym_slug: str
    gym_logo_url: Optional[str] = None
    invited_by_name: Optional[str] = None
    status: InvitationStatus
    expires_at: datetime
    account_exists: bool
    branch_names: list[str] = []


class InvitationAcceptRequest(BaseModel):
    token: str = Field(min_length=16)
    password: Optional[str] = None
    full_name: Optional[str] = Field(default=None, max_length=255)


def _hash_token(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def _aware(dt: datetime) -> datetime:
    return dt if dt.tzinfo else dt.replace(tzinfo=timezone.utc)


def _branch_ids(inv: GymInvitation) -> list[str]:
    try:
        value = json.loads(inv.branch_ids or "[]")
        return [str(v) for v in value] if isinstance(value, list) else []
    except ValueError:
        return []


def _assert_join_capacity(db: Session, workspace_id: str, role: InvitationRole, user_id: Optional[str], email: str) -> None:
    """Rejects (409 PLAN_LIMIT_REACHED) a join that would add an active member, trainer or staff account over quota."""
    if role != InvitationRole.MEMBER:
        tool_access.require_gym(db.get(Workspace, workspace_id))
    if role == InvitationRole.MEMBER:
        already = db.query(Member.id).filter(
            Member.workspace_id == workspace_id, func.lower(Member.email) == email,
            Member.status == MemberStatus.ACTIVE,
        ).first()
        resource = "members"
    elif role == InvitationRole.TRAINER:
        already = db.query(Trainer.id).filter(
            Trainer.workspace_id == workspace_id, func.lower(Trainer.email) == email, Trainer.is_active == True,
        ).first()
        resource = "trainers"
    else:
        already = db.query(WorkspaceMember.id).filter(
            WorkspaceMember.workspace_id == workspace_id, WorkspaceMember.user_id == user_id,
            WorkspaceMember.is_active == True, WorkspaceMember.role.in_(STAFF_LIMIT_ROLES),
        ).first()
        resource = "staff"
    if not already:
        assert_capacity(db, workspace_id, resource)


def _to_response(inv: GymInvitation) -> InvitationResponse:
    return InvitationResponse(
        id=inv.id,
        workspace_id=inv.workspace_id,
        email=inv.email,
        name=inv.name,
        phone=inv.phone,
        role=inv.role,
        specialization=inv.specialization,
        status=inv.status,
        expires_at=inv.expires_at,
        created_at=inv.created_at,
        accepted_at=inv.accepted_at,
        branch_ids=_branch_ids(inv),
        invited_by_name=inv.invited_by.full_name if inv.invited_by else None,
    )


def _expire_if_needed(db: Session, inv: GymInvitation) -> None:
    if inv.status == InvitationStatus.PENDING and datetime.now(timezone.utc) > _aware(inv.expires_at):
        inv.status = InvitationStatus.EXPIRED
        db.commit()


def _load_by_token(db: Session, token: str) -> GymInvitation:
    inv = db.query(GymInvitation).filter(GymInvitation.token_hash == _hash_token(token.strip())).first()
    if not inv:
        raise HTTPException(status_code=404, detail="This invitation link is invalid.")
    _expire_if_needed(db, inv)
    messages = {
        InvitationStatus.EXPIRED: "This invitation has expired. Ask the organization to send a new one.",
        InvitationStatus.REVOKED: "This invitation was cancelled by the organization.",
        InvitationStatus.ACCEPTED: "This invitation has already been accepted. Sign in to continue.",
    }
    if inv.status in messages:
        raise HTTPException(status_code=410, detail=messages[inv.status])
    return inv


def _send(db: Session, inv: GymInvitation, workspace: Workspace, raw_token: str) -> None:
    invite_url = f"{settings.FRONTEND_URL.rstrip('/')}/invite/accept?token={raw_token}"
    message_log.record_email(db, "invitation", send_gym_invitation(
        email=inv.email, name=inv.name, role=inv.role.value, gym_name=workspace.name, invite_url=invite_url
    ))


@router.post("/", response_model=InvitationResponse, status_code=status.HTTP_201_CREATED)
@router.post("", response_model=InvitationResponse, status_code=status.HTTP_201_CREATED, include_in_schema=False)
def create_invitation(
    data: InvitationCreateRequest,
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    if data.role not in GRANTABLE.get(tenant.role, set()):
        raise HTTPException(status_code=403, detail="You can't invite people with this role.")
    workspace = db.query(Workspace).filter(Workspace.id == tenant.workspace_id, Workspace.is_active == True).first()
    if not workspace:
        raise HTTPException(status_code=404, detail="Organization not found.")

    email = normalize_email(data.email)
    phone = optional_phone(data.phone, data.phone_country or workspace.country_code or "IN", "phone")
    branch_ids = OrganizationService(db).validate_branch_ids(workspace.id, data.branch_ids)

    existing_user = db.query(User).filter(func.lower(User.email) == email).first()
    if existing_user:
        active = db.query(WorkspaceMember).filter(
            WorkspaceMember.workspace_id == workspace.id,
            WorkspaceMember.user_id == existing_user.id,
            WorkspaceMember.is_active == True,
        ).first()
        if active:
            raise HTTPException(status_code=409, detail="This person is already part of your organization.")

    # Replace any pending invitation for the same email in this organization.
    db.query(GymInvitation).filter(
        GymInvitation.workspace_id == workspace.id,
        func.lower(GymInvitation.email) == email,
        GymInvitation.status == InvitationStatus.PENDING,
    ).update({"status": InvitationStatus.REVOKED}, synchronize_session=False)

    raw_token = secrets.token_urlsafe(32)
    invitation = GymInvitation(
        workspace_id=workspace.id,
        email=email,
        name=" ".join(data.name.split()),
        phone=phone,
        role=data.role,
        specialization=(data.specialization or "").strip() or None,
        token_hash=_hash_token(raw_token),
        expires_at=datetime.now(timezone.utc) + timedelta(days=INVITE_TTL_DAYS),
        invited_by_id=tenant.user_id,
        status=InvitationStatus.PENDING,
        branch_ids=json.dumps(branch_ids),
    )
    db.add(invitation)
    db.commit()
    db.refresh(invitation)
    _send(db, invitation, workspace, raw_token)
    return _to_response(invitation)


@router.get("", response_model=list[InvitationResponse])
@router.get("/", response_model=list[InvitationResponse], include_in_schema=False)
def list_invitations(
    status_filter: Optional[InvitationStatus] = None,
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    q = db.query(GymInvitation).filter(GymInvitation.workspace_id == tenant.workspace_id)
    rows = q.order_by(GymInvitation.created_at.desc()).limit(500).all()
    now = datetime.now(timezone.utc)
    changed = False
    for inv in rows:
        if inv.status == InvitationStatus.PENDING and now > _aware(inv.expires_at):
            inv.status = InvitationStatus.EXPIRED
            changed = True
    if changed:
        db.commit()
    if status_filter:
        rows = [r for r in rows if r.status == status_filter]
    return [_to_response(r) for r in rows]


def _get_owned(db: Session, tenant: TenantContext, invitation_id: str) -> GymInvitation:
    inv = db.query(GymInvitation).filter(
        GymInvitation.id == invitation_id, GymInvitation.workspace_id == tenant.workspace_id
    ).first()
    if not inv:
        raise HTTPException(status_code=404, detail="Invitation not found.")
    return inv


@router.post("/{invitation_id}/revoke", response_model=InvitationResponse)
def revoke_invitation(
    invitation_id: str,
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    inv = _get_owned(db, tenant, invitation_id)
    if inv.status != InvitationStatus.PENDING:
        raise HTTPException(status_code=409, detail="Only pending invitations can be cancelled.")
    inv.status = InvitationStatus.REVOKED
    db.commit()
    db.refresh(inv)
    return _to_response(inv)


@router.post("/{invitation_id}/resend", response_model=InvitationResponse)
def resend_invitation(
    invitation_id: str,
    request: Request,
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    enforce_rate_limit(f"invite-resend:{client_ip(request)}:{invitation_id}", 3, 600)
    inv = _get_owned(db, tenant, invitation_id)
    _expire_if_needed(db, inv)
    if inv.status not in (InvitationStatus.PENDING, InvitationStatus.EXPIRED):
        raise HTTPException(status_code=409, detail="This invitation can't be resent.")
    if inv.role not in GRANTABLE.get(tenant.role, set()):
        raise HTTPException(status_code=403, detail="You can't invite people with this role.")
    raw_token = secrets.token_urlsafe(32)
    inv.token_hash = _hash_token(raw_token)
    inv.expires_at = datetime.now(timezone.utc) + timedelta(days=INVITE_TTL_DAYS)
    inv.status = InvitationStatus.PENDING
    db.commit()
    db.refresh(inv)
    workspace = db.query(Workspace).filter(Workspace.id == inv.workspace_id).first()
    _send(db, inv, workspace, raw_token)
    return _to_response(inv)


@router.get("/verify", response_model=InvitationVerifyResponse)
def verify_invitation(token: str, request: Request, db: Session = Depends(get_db)):
    enforce_rate_limit(f"invite-verify:{client_ip(request)}", 30, 300)
    inv = _load_by_token(db, token)
    workspace = db.query(Workspace).filter(Workspace.id == inv.workspace_id).first()
    if not workspace or not workspace.is_active:
        raise HTTPException(status_code=410, detail="This organization is no longer active.")
    branch_ids = _branch_ids(inv)
    branch_names = [
        b.name
        for b in db.query(GymLocation).filter(GymLocation.workspace_id == workspace.id, GymLocation.id.in_(branch_ids))
    ] if branch_ids else []
    account_exists = bool(db.query(User.id).filter(func.lower(User.email) == normalize_email(inv.email)).first())
    return InvitationVerifyResponse(
        id=inv.id,
        email=inv.email,
        name=inv.name,
        role=inv.role,
        gym_name=workspace.name,
        gym_slug=workspace.slug,
        gym_logo_url=workspace.logo_url,
        invited_by_name=inv.invited_by.full_name if inv.invited_by else None,
        status=inv.status,
        expires_at=inv.expires_at,
        account_exists=account_exists,
        branch_names=branch_names,
    )


def _optional_user(authorization: Optional[str], db: Session) -> Optional[User]:
    if not authorization or not authorization.startswith("Bearer "):
        return None
    payload = decode_access_token(authorization.split(" ", 1)[1])
    if not payload or not payload.get("sub"):
        raise HTTPException(status_code=401, detail="Your session has expired. Please sign in again.")
    user = db.query(User).filter(User.id == payload["sub"]).first()
    if not user or not user.is_active:
        raise HTTPException(status_code=401, detail="Your session has expired. Please sign in again.")
    return user


@router.post("/accept", response_model=Token)
def accept_invitation(
    data: InvitationAcceptRequest,
    request: Request,
    authorization: Optional[str] = Header(None),
    db: Session = Depends(get_db),
):
    enforce_rate_limit(f"invite-accept:{client_ip(request)}", 20, 900)
    inv = _load_by_token(db, data.token)
    workspace = db.query(Workspace).filter(Workspace.id == inv.workspace_id).first()
    if not workspace or not workspace.is_active:
        raise HTTPException(status_code=410, detail="This organization is no longer active.")

    email = normalize_email(inv.email)
    caller = _optional_user(authorization, db)
    auth = AuthService(db)
    if caller is not None:
        invited_phone = normalize_phone(inv.phone, workspace.country_code or "IN") if inv.phone else None
        same_email = normalize_email(caller.email) == email
        same_phone = bool(invited_phone and caller.phone_verified and caller.phone_e164 == invited_phone)
        if not (same_email or same_phone):
            raise HTTPException(
                status_code=403,
                detail=f"This invitation was sent to {inv.email}. Sign in with that account to accept it.",
            )
        _assert_join_capacity(db, workspace.id, inv.role, caller.id, email)
        user = caller
        if same_email and not user.email_verified:
            user.email_verified = True  # the emailed token proves this inbox
    else:
        user = auth.get_by_email(email)
        if user is not None:
            raise HTTPException(
                status_code=409,
                detail="You already have a REPSI account. Sign in to accept this invitation.",
            )
        if not data.password or len(data.password) < PASSWORD_MIN_LENGTH:
            raise HTTPException(
                status_code=422, detail=f"Choose a password with at least {PASSWORD_MIN_LENGTH} characters."
            )
        # Quota check before the account row is written, so a rejected join leaves nothing behind.
        _assert_join_capacity(db, workspace.id, inv.role, None, email)
        user = User(
            email=email,
            full_name=" ".join((data.full_name or inv.name).split()) or inv.name,
            hashed_password=get_password_hash(data.password),
            phone=inv.phone,
            email_verified=True,
            is_active=True,
        )
        db.add(user)
        db.flush()

    role = ROLE_MAP[inv.role]
    membership = db.query(WorkspaceMember).filter(
        WorkspaceMember.workspace_id == workspace.id, WorkspaceMember.user_id == user.id
    ).first()
    if membership is None:
        membership = WorkspaceMember(workspace_id=workspace.id, user_id=user.id, role=role, is_active=True)
        db.add(membership)
        db.flush()
    else:
        if not membership.is_active:
            membership.role = role
            membership.is_active = True
        elif membership.role == UserRole.USER and role != UserRole.USER:
            membership.role = role  # upgrade only; never demote an existing role

    granted = [
        b.id
        for b in db.query(GymLocation).filter(
            GymLocation.workspace_id == workspace.id,
            GymLocation.is_active == True,
            GymLocation.id.in_(_branch_ids(inv) or ["-"]),
        )
    ]
    if granted:
        OrganizationService(db).set_assignments(membership, granted)

    if inv.role == InvitationRole.MEMBER:
        member = db.query(Member).filter(
            Member.workspace_id == workspace.id, func.lower(Member.email) == email
        ).first()
        if member is None:
            first, _, last = inv.name.partition(" ")
            db.add(Member(
                workspace_id=workspace.id, user_id=user.id, first_name=first, last_name=last,
                email=email, phone=inv.phone or "", status=MemberStatus.ACTIVE, joined_date=date.today(),
            ))
        elif member.user_id in (None, user.id):
            member.user_id = user.id
    elif inv.role == InvitationRole.TRAINER:
        trainer = db.query(Trainer).filter(
            Trainer.workspace_id == workspace.id, func.lower(Trainer.email) == email
        ).first()
        if trainer is None:
            db.add(Trainer(
                workspace_id=workspace.id, user_id=user.id, name=inv.name, email=email,
                phone=inv.phone or "", specialization=inv.specialization or "General Fitness",
                status=TrainerStatus.ACTIVE, is_active=True,
            ))
        elif trainer.user_id in (None, user.id):
            trainer.user_id = user.id
            if inv.specialization:
                trainer.specialization = inv.specialization

    inv.status = InvitationStatus.ACCEPTED
    inv.accepted_at = datetime.now(timezone.utc)
    inv.accepted_user_id = user.id
    db.commit()
    db.refresh(user)
    return auth.issue_session(user, workspace.id)


class DirectAddRequest(BaseModel):
    name: str = Field(min_length=2, max_length=255)
    email: EmailStr
    phone: Optional[str] = None
    role: InvitationRole
    password: Optional[str] = None
    specialization: Optional[str] = None


@router.post("/direct-add", status_code=status.HTTP_201_CREATED)
def direct_add_user(
    data: DirectAddRequest,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    if tenant.role not in ["OWNER", "SUPER_ADMIN", "ADMIN", "MANAGER"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only gym owners and managers can provision user accounts directly.",
        )
    tool_access.require_gym(db.get(Workspace, tenant.workspace_id))  # a trainer's clients accept an invitation first
    if data.role not in (InvitationRole.MEMBER, InvitationRole.TRAINER):
        raise HTTPException(status_code=422, detail="Direct add supports members and trainers. Invite staff instead.")

    workspace = db.query(Workspace).filter(Workspace.id == tenant.workspace_id).first()
    if not workspace:
        raise HTTPException(status_code=404, detail="Workspace not found.")

    normalized_email = normalize_email(data.email)

    # Existing accounts keep their password; new accounts get the provided password or
    # none (they sign in via WhatsApp OTP or "Forgot password").
    user = db.query(User).filter(func.lower(User.email) == normalized_email).first()
    _assert_join_capacity(db, workspace.id, data.role, user.id if user else None, normalized_email)
    if not user:
        password = data.password.strip() if data.password and len(data.password.strip()) >= PASSWORD_MIN_LENGTH else None
        user = User(
            email=normalized_email,
            full_name=data.name.strip(),
            hashed_password=get_password_hash(password) if password else UNUSABLE_PASSWORD,
            # The phone goes on the member/trainer record below, not here: sign-in looks people up by it.
            email_verified=False,
            is_active=True,
        )
        db.add(user)
        db.flush()

    assigned_role = ROLE_MAP[data.role]
    ws_member = db.query(WorkspaceMember).filter(
        WorkspaceMember.workspace_id == workspace.id,
        WorkspaceMember.user_id == user.id,
    ).first()
    if not ws_member:
        db.add(WorkspaceMember(workspace_id=workspace.id, user_id=user.id, role=assigned_role, is_active=True))
    elif not ws_member.is_active or ws_member.role == UserRole.USER:
        ws_member.role = assigned_role if ws_member.role == UserRole.USER or not ws_member.is_active else ws_member.role
        ws_member.is_active = True

    if data.role == InvitationRole.MEMBER:
        existing_member = db.query(Member).filter(
            Member.workspace_id == workspace.id,
            func.lower(Member.email) == normalized_email,
        ).first()
        if not existing_member:
            first_name, _, last_name = data.name.strip().partition(" ")
            db.add(Member(
                workspace_id=workspace.id, user_id=user.id, first_name=first_name, last_name=last_name,
                email=normalized_email, phone=data.phone or "", status=MemberStatus.ACTIVE, joined_date=date.today(),
            ))
        else:
            existing_member.user_id = user.id
            existing_member.status = MemberStatus.ACTIVE
    else:
        existing_trainer = db.query(Trainer).filter(
            Trainer.workspace_id == workspace.id,
            func.lower(Trainer.email) == normalized_email,
        ).first()
        if not existing_trainer:
            db.add(Trainer(
                workspace_id=workspace.id, user_id=user.id, name=data.name.strip(), email=normalized_email,
                phone=data.phone or "", specialization=data.specialization or "General Fitness",
                status=TrainerStatus.ACTIVE, is_active=True,
            ))
        else:
            existing_trainer.user_id = user.id
            existing_trainer.status = TrainerStatus.ACTIVE
            existing_trainer.is_active = True
            if data.specialization:
                existing_trainer.specialization = data.specialization

    db.commit()

    message_log.record_email(db, "welcome", send_direct_credentials_email(
        email=normalized_email,
        name=data.name.strip(),
        role=data.role.value,
        gym_name=workspace.name,
        password="",
        login_url=f"{settings.FRONTEND_URL.rstrip('/')}/login",
    ))

    return {
        "status": "success",
        "message": f"Account for {data.name} created and welcome notification emailed to {normalized_email}.",
        "user_id": user.id,
        "email": normalized_email,
        "role": assigned_role.value,
    }


class JoinByCodeRequest(BaseModel):
    code: str = Field(min_length=2, max_length=512)
    message: Optional[str] = Field(default=None, max_length=300)
    # Trainers use the same gym code to ask to coach there; the owner still approves.
    as_role: Literal["member", "trainer"] = "member"


def _extract_invite_or_gym_code(raw_code: str) -> tuple[Optional[str], str]:
    """Extracts either an explicit invitation token or normalized gym slug/code from QR or text input."""
    cleaned = raw_code.strip()
    if cleaned.lower().startswith("repsi://gym/checkin"):
        # The gym's entrance (attendance) QR: join the gym it belongs to, never use its token here.
        from urllib.parse import parse_qs, urlparse

        gym_ids = parse_qs(urlparse(cleaned).query).get("gym_id")
        return None, (gym_ids[0].strip() if gym_ids else "")
    if "token=" in cleaned:
        from urllib.parse import parse_qs, urlparse

        parsed = urlparse(cleaned)
        token_vals = parse_qs(parsed.query).get("token")
        if token_vals and token_vals[0].strip():
            return token_vals[0].strip(), ""
    for prefix in ("repsi://gym/", "repsi://join/", "gym:", "GYM:"):
        if cleaned.lower().startswith(prefix.lower()):
            cleaned = cleaned[len(prefix):].strip().strip("/")
            break
    if cleaned.startswith("http://") or cleaned.startswith("https://"):
        from urllib.parse import urlparse

        path_parts = [p for p in urlparse(cleaned).path.split("/") if p]
        if path_parts:
            cleaned = path_parts[-1]
    return None, cleaned


@router.post("/join-by-code")
def join_by_code(
    data: JoinByCodeRequest,
    request: Request,
    authorization: Optional[str] = Header(None),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Join a gym using an invitation token/URL or submit a join request via gym code / QR slug."""
    enforce_rate_limit(f"join-code:{tenant.user_id}", 20, 600)
    user = db.query(User).filter(User.id == tenant.user_id, User.is_active == True).first()
    if not user:
        raise HTTPException(status_code=404, detail="User account not found.")

    explicit_token, candidate = _extract_invite_or_gym_code(data.code)
    token_candidate = explicit_token or candidate
    inv = db.query(GymInvitation).filter(GymInvitation.token_hash == _hash_token(token_candidate)).first()
    if inv is not None:
        token_res = accept_invitation(
            data=InvitationAcceptRequest(token=token_candidate),
            request=request,
            authorization=authorization,
            db=db,
        )
        ws = db.query(Workspace).filter(Workspace.id == inv.workspace_id).first()
        return {
            "status": "joined",
            "workspace_id": inv.workspace_id,
            "gym_name": ws.name if ws else "",
            "gym_slug": ws.slug if ws else "",
            "request_id": None,
            "session": token_res.model_dump(),
        }

    slug_key = candidate.lower()
    as_role = data.as_role
    # Trainers get their own code: "TR-<gym code>". Members use the plain gym code.
    if slug_key.startswith("tr-") and not db.query(Workspace.id).filter(func.lower(Workspace.slug) == slug_key).first():
        slug_key, candidate, as_role = slug_key[3:], candidate[3:], "trainer"
    workspace = (
        db.query(Workspace)
        .filter(
            Workspace.is_active == True,
            (func.lower(Workspace.slug) == slug_key) | (Workspace.id == candidate),
        )
        .first()
    )
    if not workspace:
        raise HTTPException(status_code=404, detail="No gym or invitation matched that code.")

    existing_member = (
        db.query(WorkspaceMember)
        .filter(
            WorkspaceMember.workspace_id == workspace.id,
            WorkspaceMember.user_id == user.id,
            WorkspaceMember.is_active == True,
        )
        .first()
    )
    if existing_member and as_role == "trainer" and existing_member.role == UserRole.USER:
        existing_member = None  # a member asking to coach here still needs the owner's approval
    if existing_member:
        token_res = AuthService(db).issue_session(user, workspace.id)
        return {
            "status": "already_member",
            "workspace_id": workspace.id,
            "gym_name": workspace.name,
            "gym_slug": workspace.slug,
            "request_id": None,
            "session": token_res.model_dump(),
        }

    pending = (
        db.query(GymJoinRequest)
        .filter(
            GymJoinRequest.workspace_id == workspace.id,
            GymJoinRequest.user_id == user.id,
            GymJoinRequest.status == "pending",
            GymJoinRequest.requested_role == as_role,
        )
        .first()
    )
    if not pending:
        pending = GymJoinRequest(
            workspace_id=workspace.id,
            user_id=user.id,
            status="pending",
            invite_code=candidate[:120],
            message=(data.message or "").strip() or None,
            requested_role=as_role,
        )
        db.add(pending)
        db.commit()
        db.refresh(pending)

    return {
        "status": "pending",
        "workspace_id": workspace.id,
        "gym_name": workspace.name,
        "gym_slug": workspace.slug,
        "request_id": pending.id,
        "requested_role": pending.requested_role,
        "session": None,
    }


@router.get("/my-join-requests")
def list_my_join_requests(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(GymJoinRequest, Workspace)
        .join(Workspace, Workspace.id == GymJoinRequest.workspace_id)
        .filter(GymJoinRequest.user_id == tenant.user_id)
        .order_by(GymJoinRequest.created_at.desc())
        .limit(50)
        .all()
    )
    return {
        "items": [
            {
                "id": req.id,
                "workspace_id": req.workspace_id,
                "gym_name": ws.name,
                "gym_slug": ws.slug,
                "status": req.status,
                "requested_role": req.requested_role or "member",
                "message": req.message,
                "created_at": req.created_at,
                "reviewed_at": req.reviewed_at,
            }
            for req, ws in rows
        ]
    }


@router.get("/join-requests")
def list_workspace_join_requests(
    status_filter: Optional[str] = "pending",
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    q = (
        db.query(GymJoinRequest, User)
        .join(User, User.id == GymJoinRequest.user_id)
        .filter(GymJoinRequest.workspace_id == tenant.workspace_id, GymJoinRequest.direction == "request")
    )
    if status_filter:
        q = q.filter(GymJoinRequest.status == status_filter)
    rows = q.order_by(GymJoinRequest.created_at.desc()).limit(100).all()
    return {
        "items": [
            {
                "id": req.id,
                "workspace_id": req.workspace_id,
                "user_id": req.user_id,
                "user_name": u.full_name,
                "user_email": u.email,
                "user_phone": u.phone_e164 or u.phone,
                "status": req.status,
                "requested_role": req.requested_role or "member",
                "message": req.message,
                "created_at": req.created_at,
                "reviewed_at": req.reviewed_at,
            }
            for req, u in rows
        ]
    }


class JoinApproval(BaseModel):
    """Optional set-up done while approving a member: what the gym would otherwise do on the
    member's page right after approval."""
    model_config = ConfigDict(extra="forbid")

    plan_id: Optional[str] = None
    # Joining date: the member's join date and the start of the first membership period.
    start_date: Optional[date] = None
    # First due date (end of the first period). Defaults to the plan's length from the start date.
    end_date: Optional[date] = None
    # What this first period costs (the dues). Defaults to the section's monthly fee times the plan's
    # months when the section has one, else the plan price; 0 for fee-exempt members.
    amount_due: Optional[float] = Field(None, ge=0, le=10_000_000)
    trainer_id: Optional[str] = None
    member_category: Optional[str] = Field(None, pattern=r"^[a-z0-9_]{2,30}$")
    fee_exempt: Optional[bool] = None
    roll_number: Optional[str] = Field(None, max_length=50)
    department: Optional[str] = Field(None, max_length=100)
    academic_year: Optional[str] = Field(None, max_length=20)
    hostel_name: Optional[str] = Field(None, max_length=100)
    notes: Optional[str] = Field(None, max_length=2000)


def section_price(db: Session, workspace_id: str, member: Member, plan) -> float:
    """First-period dues for a member: their section's monthly fee x the plan's months, else the plan price."""
    from app.services import member_sections

    fee = member_sections.section_fee(db, workspace_id, member.member_category)
    if fee is None:
        return float(plan.price)
    return round(fee * max(1, int(plan.duration_months or 1)), 2)


def _apply_join_setup(db: Session, tenant: TenantContext, member: Member, setup: JoinApproval) -> Optional[dict]:
    """Applies the approver's choices to the new member. Returns the created membership, if any."""
    from app.api.v1.members import _institution_fields
    from app.models.member import MembershipPlan
    from app.services import membership_lifecycle

    values = setup.model_dump(exclude_unset=True)
    if setup.end_date and not setup.plan_id:
        raise HTTPException(status_code=422, detail="Choose a plan to set a due date.")
    db.flush()  # the membership needs the member's id
    if setup.start_date:
        member.joined_date = setup.start_date
    if setup.notes and setup.notes.strip():
        member.notes = setup.notes.strip()
    if setup.trainer_id and not db.query(Trainer.id).filter(
            Trainer.id == setup.trainer_id, Trainer.workspace_id == tenant.workspace_id).first():
        raise HTTPException(status_code=404, detail="Trainer not found in this gym.")
    if {"member_category", "fee_exempt", "roll_number", "department", "academic_year", "hostel_name"} & values.keys():
        for key, value in _institution_fields(values, db, tenant.workspace_id, member).items():
            setattr(member, key, value)
    result = None
    if setup.plan_id:
        plan = db.query(MembershipPlan).filter(
            MembershipPlan.id == setup.plan_id, MembershipPlan.workspace_id == tenant.workspace_id).first()
        if plan is None:
            raise HTTPException(status_code=404, detail="Membership plan not found.")
        price = setup.amount_due if setup.amount_due is not None else section_price(db, tenant.workspace_id, member, plan)
        membership = membership_lifecycle.assign_membership(
            db, member, plan, setup.start_date or date.today(), 0.0 if member.fee_exempt else float(price),
            tenant.user_id, end=setup.end_date, details={"source": "join_request"},
        )
        result = {"id": membership.id, "plan_name": plan.name, "start_date": membership.start_date.isoformat(),
                  "end_date": membership.end_date.isoformat(), "amount_due": membership.price_paid}
    if setup.trainer_id:
        # Same path as assigning from the member page (trainer sees the client, history row, notification).
        # Last, because it commits.
        from app.services.trainer import TrainerService

        TrainerService(db, tenant).assign_client_to_trainer(setup.trainer_id, member.id)
    return result


@router.post("/join-requests/{request_id}/approve")
def approve_join_request(
    request_id: str,
    setup: Optional[JoinApproval] = None,
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    req = (
        db.query(GymJoinRequest)
        .filter(GymJoinRequest.id == request_id, GymJoinRequest.workspace_id == tenant.workspace_id)
        .first()
    )
    if not req:
        raise HTTPException(status_code=404, detail="Join request not found.")
    if req.status != "pending":
        raise HTTPException(status_code=409, detail=f"This join request is already {req.status}.")
    if (req.direction or "request") == "invite":
        raise HTTPException(status_code=409, detail="This is your invitation; the person has to accept it.")

    user = db.query(User).filter(User.id == req.user_id, User.is_active == True).first()
    if not user:
        raise HTTPException(status_code=404, detail="User account not found.")

    if (req.requested_role or "member") == "trainer":
        _assert_join_capacity(db, tenant.workspace_id, InvitationRole.TRAINER, user.id, user.email)
        _grant_trainer(db, tenant.workspace_id, user)
        req.status = "approved"
        req.reviewed_by_user_id = tenant.user_id
        req.reviewed_at = datetime.now(timezone.utc).replace(tzinfo=None)
        db.commit()
        return {"status": "approved", "request_id": req.id, "user_id": user.id, "workspace_id": tenant.workspace_id,
                "requested_role": "trainer"}

    _assert_join_capacity(db, tenant.workspace_id, InvitationRole.MEMBER, user.id, user.email)

    member = _grant_member(db, tenant.workspace_id, user)
    membership = _apply_join_setup(db, tenant, member, setup) if setup else None

    req.status = "approved"
    req.reviewed_by_user_id = tenant.user_id
    req.reviewed_at = datetime.now(timezone.utc).replace(tzinfo=None)
    db.commit()
    return {"status": "approved", "request_id": req.id, "user_id": user.id, "workspace_id": tenant.workspace_id,
            "member_id": member.id, "membership": membership}


@router.post("/join-requests/{request_id}/decline")
def decline_join_request(
    request_id: str,
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    req = (
        db.query(GymJoinRequest)
        .filter(GymJoinRequest.id == request_id, GymJoinRequest.workspace_id == tenant.workspace_id)
        .first()
    )
    if not req:
        raise HTTPException(status_code=404, detail="Join request not found.")
    if req.status != "pending":
        raise HTTPException(status_code=409, detail=f"This join request is already {req.status}.")

    req.status = "declined"
    req.reviewed_by_user_id = tenant.user_id
    req.reviewed_at = datetime.now(timezone.utc).replace(tzinfo=None)
    db.commit()
    return {"status": "declined", "request_id": req.id}


def _grant_trainer(db: Session, workspace_id: str, user: User, specialization: Optional[str] = None) -> None:
    """Make an existing REPSI user a trainer of this gym: TRAINER membership (upgrade only) + trainer profile."""
    membership = db.query(WorkspaceMember).filter(
        WorkspaceMember.workspace_id == workspace_id, WorkspaceMember.user_id == user.id
    ).first()
    if membership is None:
        db.add(WorkspaceMember(workspace_id=workspace_id, user_id=user.id, role=UserRole.TRAINER, is_active=True))
    elif not membership.is_active or membership.role == UserRole.USER:
        membership.role = UserRole.TRAINER
        membership.is_active = True
    email = normalize_email(user.email)
    trainer = db.query(Trainer).filter(
        Trainer.workspace_id == workspace_id,
        (Trainer.user_id == user.id) | (func.lower(Trainer.email) == email),
    ).first()
    if trainer is None:
        db.add(Trainer(
            workspace_id=workspace_id, user_id=user.id, name=(user.full_name or "Trainer").strip(), email=email,
            phone=user.phone_e164 or user.phone or "", specialization=specialization or "General Fitness",
            status=TrainerStatus.ACTIVE, is_active=True,
        ))
    else:
        trainer.user_id = user.id
        trainer.status = TrainerStatus.ACTIVE
        trainer.is_active = True
        if specialization:
            trainer.specialization = specialization


class InviteByRepIdRequest(BaseModel):
    # The person's REP ID (Profile → REP ID); their account email or verified phone number also works.
    rep_id: str = Field(min_length=3, max_length=255)
    role: Literal["member", "trainer"] = "member"
    message: Optional[str] = Field(default=None, max_length=300)


class AddTrainerByIdRequest(BaseModel):  # v0.2.1 apps
    user_ref: str = Field(min_length=3, max_length=255)
    specialization: Optional[str] = Field(default=None, max_length=120)


def _phone_ref(ref: str, country: Optional[str]) -> Optional[str]:
    """The E.164 number when `ref` is a phone number, else None."""
    if not re.fullmatch(r"\+?[\d\s()-]{8,20}", ref.strip()):
        return None
    return normalize_phone(ref, country or "IN")


def _find_user_by_ref(db: Session, ref: str, country: Optional[str] = None) -> Optional[User]:
    ref = ref.strip()
    phone = _phone_ref(ref, country)
    if phone:  # only numbers their owner has verified live in this column
        return db.query(User).filter(User.is_active == True, User.phone_e164 == phone).first()
    return db.query(User).filter(
        User.is_active == True,
        (func.upper(User.rep_id) == ref.upper()) | (User.id == ref) | (func.lower(User.email) == ref.lower()),
    ).first()


def _notify(db: Session, workspace_id: str, user_id: str, title: str, message: str, action_url: str) -> None:
    from app.models.system import Notification
    db.add(Notification(workspace_id=workspace_id, user_id=user_id, title=title[:255], message=message,
                        action_url=action_url, is_read=False))


@router.post("/invite-by-rep-id", status_code=status.HTTP_201_CREATED)
def invite_by_rep_id(
    data: InviteByRepIdRequest,
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    """Invite an existing REPSI user to join this gym as a member or trainer. They get an in-app
    notification and join only after accepting."""
    enforce_rate_limit(f"invite-rep:{tenant.workspace_id}", 60, 3600)
    workspace = db.query(Workspace).filter(Workspace.id == tenant.workspace_id).first()
    coaching = workspace is not None and workspace.kind == tool_access.COACHING
    if data.role == "trainer":
        tool_access.require_gym(workspace)
    country = workspace.country_code if workspace else None
    phone = _phone_ref(data.rep_id, country)
    user = _find_user_by_ref(db, data.rep_id, country)
    if not user:
        raise HTTPException(status_code=404, detail="No REPSI account uses that phone number yet." if phone
                            else "No REPSI account matches that REP ID.")
    existing = db.query(WorkspaceMember).filter(
        WorkspaceMember.workspace_id == tenant.workspace_id, WorkspaceMember.user_id == user.id,
        WorkspaceMember.is_active == True,
    ).first()
    want = UserRole.TRAINER if data.role == "trainer" else UserRole.USER
    if existing and (existing.role == want or existing.role in (UserRole.OWNER, UserRole.ADMIN, UserRole.MANAGER)
                     or (want == UserRole.USER and existing.role == UserRole.TRAINER)):
        raise HTTPException(status_code=409, detail="This person is already your client." if coaching
                            else "This person is already part of your gym.")
    pending = db.query(GymJoinRequest).filter(
        GymJoinRequest.workspace_id == tenant.workspace_id, GymJoinRequest.user_id == user.id,
        GymJoinRequest.status == "pending", GymJoinRequest.direction == "invite",
        GymJoinRequest.requested_role == data.role,
    ).first()
    if pending is None:
        pending = GymJoinRequest(workspace_id=tenant.workspace_id, user_id=user.id, status="pending",
                                 requested_role=data.role, direction="invite",
                                 # Found by number: the sender sees the number they typed, not whose it is.
                                 invite_code=mask_phone(phone) if phone else None,
                                 message=(data.message or "").strip() or None, reviewed_by_user_id=tenant.user_id)
        db.add(pending)
        db.flush()
        _notify(db, tenant.workspace_id, user.id,
                f"{workspace.name} would like to coach you" if coaching else
                f"{workspace.name if workspace else 'A gym'} invited you to join as {'a trainer' if data.role == 'trainer' else 'a member'}",
                "Open your invitations to accept or decline.", f"/invites/{pending.id}")
    db.commit()
    return {"status": "invited", "invite_id": pending.id, "user_name": None if phone else user.full_name,
            "rep_id": None if phone else user.rep_id, "role": data.role}


@router.get("/sent-invites")
def list_sent_invites(
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    """In-app invitations this workspace sent that nobody has answered yet."""
    rows = (
        db.query(GymJoinRequest, User).join(User, User.id == GymJoinRequest.user_id)
        .filter(GymJoinRequest.workspace_id == tenant.workspace_id, GymJoinRequest.direction == "invite",
                GymJoinRequest.status == "pending")
        .order_by(GymJoinRequest.created_at.desc()).limit(100).all()
    )
    return {"items": [{"id": r.id, "name": r.invite_code or u.full_name, "role": r.requested_role,
                       "created_at": r.created_at} for r, u in rows]}


@router.post("/sent-invites/{invite_id}/cancel")
def cancel_sent_invite(
    invite_id: str,
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    inv = db.query(GymJoinRequest).filter(
        GymJoinRequest.id == invite_id, GymJoinRequest.workspace_id == tenant.workspace_id,
        GymJoinRequest.direction == "invite").first()
    if inv is None:
        raise HTTPException(status_code=404, detail="Invitation not found.")
    if inv.status != "pending":
        raise HTTPException(status_code=409, detail=f"This invitation is already {inv.status}.")
    inv.status, inv.reviewed_at = "cancelled", datetime.now(timezone.utc).replace(tzinfo=None)
    db.commit()
    return {"status": "cancelled"}


@router.post("/add-trainer-by-id", status_code=status.HTTP_201_CREATED)
def add_trainer_by_id(
    data: AddTrainerByIdRequest,
    tenant: TenantContext = Depends(require_roles("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")),
    db: Session = Depends(get_db),
):
    """Kept for v0.2.1 apps: now sends a trainer invitation the person must accept."""
    return invite_by_rep_id(InviteByRepIdRequest(rep_id=data.user_ref, role="trainer"), tenant, db)


@router.get("/my-invites")
def list_my_invites(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    rows = (
        db.query(GymJoinRequest, Workspace)
        .join(Workspace, Workspace.id == GymJoinRequest.workspace_id)
        .filter(GymJoinRequest.user_id == tenant.user_id, GymJoinRequest.direction == "invite",
                GymJoinRequest.status == "pending", Workspace.is_active == True)
        .order_by(GymJoinRequest.created_at.desc()).limit(50).all()
    )
    return {"items": [{"id": r.id, "workspace_id": r.workspace_id, "gym_name": ws.name, "gym_slug": ws.slug,
                       "gym_logo_url": ws.logo_url, "kind": ws.kind or "gym", "role": r.requested_role, "message": r.message,
                       "created_at": r.created_at} for r, ws in rows]}


def _my_invite(db: Session, tenant: TenantContext, invite_id: str) -> GymJoinRequest:
    inv = db.query(GymJoinRequest).filter(
        GymJoinRequest.id == invite_id, GymJoinRequest.user_id == tenant.user_id,
        GymJoinRequest.direction == "invite",
    ).first()
    if not inv:
        raise HTTPException(status_code=404, detail="Invitation not found.")
    if inv.status != "pending":
        raise HTTPException(status_code=409, detail=f"This invitation is already {inv.status}.")
    return inv


@router.post("/my-invites/{invite_id}/accept")
def accept_my_invite(invite_id: str, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    inv = _my_invite(db, tenant, invite_id)
    user = db.query(User).filter(User.id == tenant.user_id, User.is_active == True).first()
    if not user:
        raise HTTPException(status_code=404, detail="User account not found.")
    role = InvitationRole.TRAINER if inv.requested_role == "trainer" else InvitationRole.MEMBER
    _assert_join_capacity(db, inv.workspace_id, role, user.id, user.email)
    if role == InvitationRole.TRAINER:
        _grant_trainer(db, inv.workspace_id, user)
    else:
        _grant_member(db, inv.workspace_id, user)
    inv.status, inv.reviewed_at = "approved", datetime.now(timezone.utc).replace(tzinfo=None)
    if inv.reviewed_by_user_id:
        _notify(db, inv.workspace_id, inv.reviewed_by_user_id, f"{user.full_name} accepted your invitation",
                f"They joined as {'a trainer' if role == InvitationRole.TRAINER else 'a member'}.", "/members")
    db.commit()
    ws = db.query(Workspace).filter(Workspace.id == inv.workspace_id).first()
    return {"status": "joined", "workspace_id": inv.workspace_id, "gym_name": ws.name if ws else "",
            "role": inv.requested_role}


@router.post("/my-invites/{invite_id}/decline")
def decline_my_invite(invite_id: str, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    inv = _my_invite(db, tenant, invite_id)
    inv.status, inv.reviewed_at = "declined", datetime.now(timezone.utc).replace(tzinfo=None)
    db.commit()
    return {"status": "declined"}


def _grant_member(db: Session, workspace_id: str, user: User) -> Member:
    """Active USER membership + a Member row linked to the account (reused, never duplicated)."""
    membership = (
        db.query(WorkspaceMember)
        .filter(WorkspaceMember.workspace_id == workspace_id, WorkspaceMember.user_id == user.id)
        .first()
    )
    if membership is None:
        db.add(WorkspaceMember(workspace_id=workspace_id, user_id=user.id, role=UserRole.USER, is_active=True))
    elif not membership.is_active:
        membership.is_active = True
        membership.role = UserRole.USER

    normalized_email = normalize_email(user.email)
    member = (
        db.query(Member)
        .filter(
            Member.workspace_id == workspace_id,
            (Member.user_id == user.id) | (func.lower(Member.email) == normalized_email),
        )
        .first()
    )
    if member is None:
        first, _, last = (user.full_name or "Member").strip().partition(" ")
        member = Member(
            workspace_id=workspace_id,
            user_id=user.id,
            first_name=first or "Member",
            last_name=last,
            email=normalized_email,
            phone=user.phone_e164 or user.phone or "",
            status=MemberStatus.ACTIVE,
            joined_date=date.today(),
        )
        db.add(member)
    elif member.user_id in (None, user.id):
        member.user_id = user.id
    return member
