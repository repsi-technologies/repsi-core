import re
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, File, HTTPException, Request, Response, UploadFile, status
from pydantic import BaseModel
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.core.email import real_email
from app.core.config import settings
from app.services import superadmin_rbac as rbac
from app.core.database import get_db
from app.core.i18n import SUPPORTED_LANGUAGES, normalize_language
from app.core.images import ImageUploadFailed, delete_image, read_local_image, upload_image, validate_image
from app.core.phone import normalize_phone, require_phone
from app.core.rate_limit import client_ip, enforce_rate_limit
from app.middleware.tenant import TenantContext, get_current_tenant, get_current_user
from app.models.user import User, Workspace
from app.schemas.auth import (
    AccountDeleteRequest,
    EmailOtpRequest,
    EmailOtpRequestResponse,
    EmailOtpVerify,
    GoogleLoginRequest,
    IdentitySummary,
    LoginRequest,
    LogoutRequest,
    MemberRegisterRequest,
    PasswordChange,
    PasswordResetConfirm,
    PasswordResetRequest,
    PhoneOtpRequest,
    PhoneOtpRequestResponse,
    PhoneOtpVerify,
    PhoneVerifyResponse,
    ProfileUpdate,
    RegisterOtpRequest,
    RefreshRequest,
    RegisterRequest,
    ResendRegisterOtpRequest,
    SignupOtpsRequest,
    SignupOtpsResponse,
    SignupRequest,
    SwitchWorkspaceRequest,
    Token,
    UserResponse,
    VerifyRegisterOtpRequest,
)
from app.services.auth import RESERVED_SLUGS, AuthService, has_usable_password
from app.services.otp import PURPOSE_AUTH, PURPOSE_LINK, EmailOtpService, PhoneOtpService

router = APIRouter(prefix="/auth", tags=["Authentication"])

VALID_LANGUAGES = SUPPORTED_LANGUAGES


def _validated_language(value: str) -> str:
    lang = normalize_language(value)
    if not lang:
        raise HTTPException(status_code=422, detail=f"Unsupported language. Choose one of: {', '.join(SUPPORTED_LANGUAGES)}.")
    return lang


def _limit(request: Request, name: str, limit: int, window: int, extra: str = "") -> None:
    enforce_rate_limit(f"{name}:{client_ip(request)}:{extra}", limit, window)


# ─── Legacy owner/member registration (kept for mobile + email-OTP web flow) ──

@router.post("/register", response_model=Token, status_code=status.HTTP_201_CREATED)
def register(req: RegisterRequest, request: Request, db: Session = Depends(get_db)):
    _limit(request, "register", 10, 3600)
    auth_service = AuthService(db)
    user, workspace, _ = auth_service.register(req)
    return auth_service.issue_session(user, workspace.id)


@router.post("/register/request-otp")
def request_registration_otp(req: RegisterOtpRequest, request: Request, db: Session = Depends(get_db)):
    _limit(request, "register-otp", 10, 3600)
    AuthService(db).request_registration_otp(req)
    return {"message": "A verification code has been sent to your email."}


@router.post("/register/resend-otp")
def resend_registration_otp(req: ResendRegisterOtpRequest, request: Request, db: Session = Depends(get_db)):
    _limit(request, "register-otp", 10, 3600)
    AuthService(db).resend_registration_otp(str(req.email))
    return {"message": "A new verification code has been sent to your email."}


@router.post("/register/verify-otp", response_model=Token)
def verify_registration_otp(req: VerifyRegisterOtpRequest, request: Request, db: Session = Depends(get_db)):
    _limit(request, "register-verify", 20, 900)
    auth_service = AuthService(db)
    user, workspace, _ = auth_service.verify_registration_otp(req)
    return auth_service.issue_session(user, workspace.id)


@router.post("/register/member", response_model=Token, status_code=status.HTTP_201_CREATED)
def register_member(req: MemberRegisterRequest, request: Request, db: Session = Depends(get_db)):
    _limit(request, "register", 10, 3600)
    auth_service = AuthService(db)
    user, workspace, _ = auth_service.register_member(req)
    return auth_service.issue_session(user, workspace.id if workspace else "__personal__")


# ─── Sign-in ─────────────────────────────────────────────────────────────

@router.post("/login", response_model=Token)
def login(req: LoginRequest, request: Request, db: Session = Depends(get_db)):
    _limit(request, "login", 20, 300)
    _limit(request, "login-id", 8, 300, req.email.strip().lower())
    auth_service = AuthService(db)
    ip = client_ip(request)
    try:
        user = auth_service.authenticate(req)
    except HTTPException as exc:
        if exc.status_code == 401:
            rbac.record_failed_admin_login(db, req.email, ip)
        raise
    if user.is_superadmin:
        rbac.admin_login_precheck(db, user, req.totp_code, ip)
    token = auth_service.issue_session(
        user, req.workspace_slug, user_agent=request.headers.get("user-agent"), ip_address=ip
    )
    if user.is_superadmin:
        rbac.record_admin_login(db, user, ip, request.headers.get("user-agent", ""))
    return token


@router.post("/google", response_model=Token)
def google_login(req: GoogleLoginRequest, request: Request, db: Session = Depends(get_db)):
    _limit(request, "google", 30, 300)
    auth_service = AuthService(db)
    user = auth_service.google_authenticate(req)
    return auth_service.issue_session(user, req.workspace_slug)


# ─── WhatsApp OTP ────────────────────────────────────────────────────────

@router.post("/otp/request", response_model=PhoneOtpRequestResponse)
def request_phone_otp(
    req: PhoneOtpRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    phone = require_phone(req.phone, req.country, "mobile")
    _limit(request, "otp-request", 10, 3600)
    if req.purpose == PURPOSE_LINK:
        raise HTTPException(status_code=400, detail="Use /auth/me/phone/request-otp to add a phone to your account.")
    if req.purpose == "login":
        auth_service = AuthService(db)
        if not auth_service.phone_exists(phone):
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Phone number not found. Please check your number or sign up.",
            )
    result = PhoneOtpService(db).request(phone, PURPOSE_AUTH)
    return PhoneOtpRequestResponse(phone=phone, **result)


@router.post("/otp/verify", response_model=PhoneVerifyResponse)
def verify_phone_otp(req: PhoneOtpVerify, request: Request, db: Session = Depends(get_db)):
    phone = require_phone(req.phone, req.country, "mobile")
    _limit(request, "otp-verify", 30, 900)
    auth_service = AuthService(db)
    user, registration_token = auth_service.verify_phone_for_auth(phone, req.code)
    if user is not None:
        return PhoneVerifyResponse(status="authenticated", token=auth_service.issue_session(user), phone=phone)
    return PhoneVerifyResponse(status="registration_required", registration_token=registration_token, phone=phone)


@router.post("/signup/request-otps", response_model=SignupOtpsResponse)
def request_signup_otps(req: SignupOtpsRequest, request: Request, db: Session = Depends(get_db)):
    """Validates inputs and dispatches OTPs to both phone (WhatsApp) and email."""
    _limit(request, "signup-otps", 10, 3600)
    auth_service = AuthService(db)
    phone = require_phone(req.phone, req.country, "mobile")
    email = req.email.strip().lower()

    if auth_service.get_by_phone(phone):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This phone number already has an account. Please sign in.",
        )
    if auth_service.get_by_email(email):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="An account with this email address already exists. Please sign in.",
        )

    phone_res = PhoneOtpService(db).request(phone, PURPOSE_AUTH)
    email_res = EmailOtpService(db).request(email, PURPOSE_AUTH)

    return SignupOtpsResponse(
        phone=phone,
        email=email,
        phone_resend_in=phone_res["resend_in"],
        email_resend_in=email_res["resend_in"],
        phone_expires_in=phone_res["expires_in"],
        email_expires_in=email_res["expires_in"],
        test_mode=bool(phone_res.get("test_mode") or email_res.get("test_mode")),
    )


@router.post("/email-otp/request", response_model=EmailOtpRequestResponse)
def request_email_otp(req: EmailOtpRequest, request: Request, db: Session = Depends(get_db)):
    _limit(request, "email-otp-request", 10, 3600)
    result = EmailOtpService(db).request(req.email, req.purpose)
    return EmailOtpRequestResponse(email=req.email, **result)


@router.post("/email-otp/verify")
def verify_email_otp(req: EmailOtpVerify, request: Request, db: Session = Depends(get_db)):
    _limit(request, "email-otp-verify", 30, 900)
    EmailOtpService(db).verify(req.email, "auth", req.code)
    return {"status": "verified", "email": req.email}


@router.post("/signup", response_model=Token, status_code=status.HTTP_201_CREATED)
def signup(req: SignupRequest, request: Request, db: Session = Depends(get_db)):
    """Creates an account with dual phone+email verification or legacy verified phone token."""
    _limit(request, "signup", 10, 3600)
    auth_service = AuthService(db)
    user = auth_service.signup_user(req)
    return auth_service.issue_session(user)


@router.post("/independent/activate", response_model=Token)
def activate_independent_mode(
    tenant: TenantContext = Depends(get_current_tenant),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Marks the signed-in user as an independent fitness user (no gym workspace required)."""
    from app.models.auth import AuthSession

    user.fitness_mode = "independent"
    db.add(user)
    db.commit()
    db.refresh(user)
    current = db.get(AuthSession, tenant.session_id) if tenant.session_id else None
    return AuthService(db).issue_session(user, "__personal__" if not tenant.workspace_id else None, session=current)


@router.post("/switch-workspace", response_model=Token)
def switch_workspace(
    req: SwitchWorkspaceRequest,
    tenant: TenantContext = Depends(get_current_tenant),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Switches the active context between a linked gym workspace and personal fitness mode."""
    from app.models.auth import AuthSession

    current = db.get(AuthSession, tenant.session_id) if tenant.session_id else None
    return AuthService(db).switch_workspace(user, req.workspace_id, session=current)


@router.get("/me/workspaces")
def my_workspaces(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Lists all active gym workspaces the signed-in user belongs to."""
    return AuthService(db).list_user_workspaces(user)


# ─── Current user ────────────────────────────────────────────────────────

@router.get("/me", response_model=UserResponse)
def get_current_user_profile(
    tenant: TenantContext = Depends(get_current_tenant),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    response, _, _ = AuthService(db).describe_user(user, tenant.session_hint)
    return response


@router.get("/session", response_model=Token)
def refresh_session(
    workspace: str | None = None,
    tenant: TenantContext = Depends(get_current_tenant),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Re-issues a token scoped to `workspace` (id or slug) or to the user's default workspace."""
    from app.models.auth import AuthSession

    current = db.get(AuthSession, tenant.session_id) if tenant.session_id else None
    hint = workspace or ("__personal__" if tenant.personal_mode else None)
    return AuthService(db).issue_session(user, hint, session=current)


@router.put("/me", response_model=UserResponse)
def update_profile(
    req: ProfileUpdate,
    tenant: TenantContext = Depends(get_current_tenant),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if req.full_name is not None:
        user.full_name = " ".join(req.full_name.split())
    if req.preferred_language is not None:
        user.preferred_language = _validated_language(req.preferred_language)
    db.commit()
    response, _, _ = AuthService(db).describe_user(user, tenant.session_hint)
    return response


@router.post("/me/goal-prompted")
def mark_goal_prompted(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    """Records that the app asked for the fitness goal, so it isn't asked again on another device."""
    if user.goal_prompted_at is None:
        user.goal_prompted_at = datetime.now(timezone.utc).replace(tzinfo=None)
        db.commit()
    return {"goal_prompted": True}


class LanguageUpdateRequest(BaseModel):
    language: str


@router.put("/me/language")
def update_user_language(
    req: LanguageUpdateRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    lang = _validated_language(req.language)
    user.preferred_language = lang
    db.commit()
    return {"status": "success", "language": lang}


# ─── Profile photo ───────────────────────────────────────────────────────

def _avatar_url_prefix(user_id: str) -> str:
    """Where photos kept on the storage backend are served from (Cloudinary URLs are stored as-is)."""
    return f"/api/v1/auth/avatars/{user_id}"


@router.post("/me/avatar", response_model=UserResponse)
async def upload_avatar(
    request: Request,
    file: UploadFile = File(...),
    tenant: TenantContext = Depends(get_current_tenant),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Sets the signed-in user's profile photo (Cloudinary when configured)."""
    _limit(request, "avatar", 20, 3600, user.id)
    data = await file.read(settings.AVATAR_MAX_BYTES + 1)
    mime = validate_image(data, settings.AVATAR_MAX_BYTES, "Profile photo")
    previous = user.avatar_url
    try:
        user.avatar_url = upload_image(f"avatars/{user.id}", data, mime, _avatar_url_prefix(user.id))
    except ImageUploadFailed:
        raise HTTPException(status_code=502, detail="We couldn't upload your photo. Please try again.")
    db.commit()
    delete_image(previous, f"avatars/{user.id}", _avatar_url_prefix(user.id))
    response, _, _ = AuthService(db).describe_user(user, tenant.session_hint)
    return response


@router.delete("/me/avatar", response_model=UserResponse)
def delete_avatar(
    tenant: TenantContext = Depends(get_current_tenant),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    previous = user.avatar_url
    user.avatar_url = None
    db.commit()
    delete_image(previous, f"avatars/{user.id}", _avatar_url_prefix(user.id))
    response, _, _ = AuthService(db).describe_user(user, tenant.session_hint)
    return response


@router.get("/avatars/{user_id}/{filename}", include_in_schema=False)
def get_avatar(user_id: str, filename: str):
    """Photos on the storage backend, under unguessable names (same model as gym logos)."""
    found = read_local_image(f"avatars/{user_id}", filename) if re.fullmatch(r"[0-9a-zA-Z-]{1,64}", user_id) else None
    if not found:
        raise HTTPException(status_code=404, detail="Photo not found.")
    data, mime = found
    return Response(content=data, media_type=mime, headers={"Cache-Control": "public, max-age=31536000, immutable"})


@router.get("/me/identities", response_model=IdentitySummary)
def get_identities(user: User = Depends(get_current_user)):
    google = next((i for i in user.identities if i.provider == "google"), None)
    return IdentitySummary(
        email=real_email(user.email) or "",
        email_verified=bool(user.email_verified),
        has_password=has_usable_password(user),
        phone=user.phone_e164,
        phone_verified=bool(user.phone_verified),
        google_linked=google is not None,
        google_email=google.email if google else None,
    )


@router.post("/me/identities/google", response_model=IdentitySummary)
def link_google(req: GoogleLoginRequest, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    AuthService(db).link_google(user, req.token)
    db.refresh(user)
    return get_identities(user)


@router.delete("/me/identities/google", response_model=IdentitySummary)
def unlink_google(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    AuthService(db).unlink_google(user)
    db.refresh(user)
    return get_identities(user)


@router.post("/me/phone/request-otp", response_model=PhoneOtpRequestResponse)
def request_link_phone_otp(
    req: PhoneOtpRequest,
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    phone = require_phone(req.phone, req.country, "mobile")
    _limit(request, "otp-request", 10, 3600)
    existing = db.query(User).filter(User.phone_e164 == phone, User.id != user.id).first()
    if existing:
        raise HTTPException(status_code=409, detail="This phone number is already used by another account.")
    result = PhoneOtpService(db).request(phone, PURPOSE_LINK)
    return PhoneOtpRequestResponse(phone=phone, **result)


@router.post("/me/phone/verify", response_model=IdentitySummary)
def verify_link_phone(
    req: PhoneOtpVerify,
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    phone = require_phone(req.phone, req.country, "mobile")
    _limit(request, "otp-verify", 30, 900)
    AuthService(db).link_phone(user, phone, req.code)
    db.refresh(user)
    return get_identities(user)


@router.post("/me/email/request-otp", response_model=EmailOtpRequestResponse)
def request_verify_my_email_otp(
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _limit(request, "email-otp-request", 10, 3600, user.id)
    result = EmailOtpService(db).request(user.email, PURPOSE_LINK)
    return EmailOtpRequestResponse(email=user.email, **result)


class VerifyMyEmailIn(BaseModel):
    code: str


@router.post("/me/email/verify", response_model=IdentitySummary)
def verify_my_email_otp(
    req: VerifyMyEmailIn,
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _limit(request, "email-otp-verify", 30, 900, user.id)
    EmailOtpService(db).verify(user.email, PURPOSE_LINK, req.code, consume=True)
    user.email_verified = True
    AuthService(db).attach_verified_records(user)
    db.commit()
    db.refresh(user)
    return get_identities(user)


@router.put("/me/password")
def change_password(
    req: PasswordChange,
    tenant: TenantContext = Depends(get_current_tenant),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    AuthService(db).change_password(user, req.current_password, req.new_password, keep_session_id=tenant.session_id)
    return {"status": "success", "message": "Your password has been updated. Other devices have been signed out."}


@router.delete("/me")
def delete_my_account(
    req: AccountDeleteRequest,
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Permanently deletes the signed-in user's login and personal data (see AuthService.delete_account)."""
    _limit(request, "delete-account", 5, 3600, user.id)
    AuthService(db).delete_account(user, req.password, req.confirm)
    return {"status": "success", "message": "Your account has been deleted."}


# ─── Password recovery ───────────────────────────────────────────────────

@router.post("/forgot-password")
def forgot_password(req: PasswordResetRequest, request: Request, db: Session = Depends(get_db)):
    _limit(request, "forgot", 5, 900)
    AuthService(db).request_password_reset(str(req.email))
    return {"message": "If an account exists for that email, a reset link has been sent."}


@router.post("/reset-password", response_model=Token)
def reset_password(req: PasswordResetConfirm, request: Request, db: Session = Depends(get_db)):
    _limit(request, "reset", 10, 900)
    auth_service = AuthService(db)
    user = auth_service.reset_password(req.token, req.new_password)
    return auth_service.issue_session(user)


# ─── Sessions ────────────────────────────────────────────────────────────

@router.post("/refresh", response_model=Token)
def refresh_tokens(req: RefreshRequest, request: Request, db: Session = Depends(get_db)):
    """Exchanges a refresh token for a new access token and a new refresh token (rotation)."""
    _limit(request, "refresh", 60, 300)
    return AuthService(db).refresh_session(req.refresh_token, req.workspace)


# ─── App → website sign-in handoff ───────────────────────────────────────

HANDOFF_TTL_SECONDS = 120


class HandoffConsumeRequest(BaseModel):
    code: str


@router.post("/handoff")
def create_login_handoff(
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """A single-use code, valid for 2 minutes, that signs this super admin into the web control
    center opened from the app (repsi.app/superadmin/enter#handoff=CODE), so they don't sign in twice."""
    import hashlib
    import secrets
    from datetime import timedelta

    from app.models.auth import LoginHandoffToken

    if not user.is_superadmin:
        raise HTTPException(status_code=403, detail="Only platform administrators can open the control center.")
    enforce_rate_limit(f"login-handoff:{user.id}", 10, 600)
    code = secrets.token_urlsafe(32)
    expires = datetime.now(timezone.utc) + timedelta(seconds=HANDOFF_TTL_SECONDS)
    db.add(LoginHandoffToken(user_id=user.id, token_hash=hashlib.sha256(code.encode()).hexdigest(),
                             purpose="superadmin", expires_at=expires))
    db.commit()
    return {"code": code, "expires_at": expires.isoformat()}


@router.post("/handoff/consume", response_model=Token)
def consume_login_handoff(req: HandoffConsumeRequest, request: Request, db: Session = Depends(get_db)):
    """Exchanges a handoff code for a web session. Each code works once; expired or reused codes fail."""
    import hashlib

    from sqlalchemy import update

    from app.models.auth import LoginHandoffToken

    _limit(request, "login-handoff-consume", 20, 300)
    invalid = HTTPException(status_code=401, detail="This sign-in link has expired or was already used. Please sign in.")
    if not req.code or len(req.code) > 200:
        raise invalid
    now = datetime.now(timezone.utc)
    token_hash = hashlib.sha256(req.code.encode()).hexdigest()
    res = db.execute(
        update(LoginHandoffToken)
        .where(LoginHandoffToken.token_hash == token_hash, LoginHandoffToken.used_at.is_(None),
               LoginHandoffToken.expires_at > now, LoginHandoffToken.purpose == "superadmin")
        .values(used_at=now)
    )
    db.commit()
    if res.rowcount != 1:
        raise invalid
    row = db.query(LoginHandoffToken).filter(LoginHandoffToken.token_hash == token_hash).one()
    user = db.query(User).filter(User.id == row.user_id, User.is_active == True).first()  # noqa: E712
    if user is None or not user.is_superadmin:
        raise invalid
    return AuthService(db).issue_session(user, user_agent=request.headers.get("user-agent"),
                                         ip_address=client_ip(request))


@router.post("/logout")
def logout(
    req: LogoutRequest | None = None,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Revokes this device's session (or every session with `all_devices`); its tokens stop working."""
    service = AuthService(db)
    if tenant.role == "SUPER_ADMIN" and tenant.user_id:
        rbac.record_admin_logout(db, tenant.user_id)
    if req is not None and req.all_devices:
        service.revoke_all_sessions(tenant.user_id, "logout_all")
    else:
        service.revoke_session(tenant.session_id, tenant.user_id)
    return {"status": "success", "message": "Successfully logged out"}


@router.get("/sessions")
def list_sessions(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    from app.models.auth import AuthSession

    rows = (
        db.query(AuthSession)
        .filter(AuthSession.user_id == tenant.user_id, AuthSession.revoked_at.is_(None))
        .order_by(AuthSession.last_used_at.desc())
        .limit(50)
        .all()
    )
    return [
        {
            "id": r.id,
            "current": r.id == tenant.session_id,
            "user_agent": r.user_agent,
            "created_at": r.created_at,
            "last_used_at": r.last_used_at,
            "expires_at": r.expires_at,
        }
        for r in rows
    ]


@router.delete("/sessions/{session_id}")
def revoke_device_session(
    session_id: str, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)
):
    AuthService(db).revoke_session(session_id, tenant.user_id, reason="revoked_by_user")
    return {"status": "success"}


@router.get("/check-availability")
def check_availability(
    request: Request,
    email: str = None,
    phone: str = None,
    slug: str = None,
    country: str = None,
    db: Session = Depends(get_db),
):
    """Read-only availability checks for sign-up forms."""
    _limit(request, "availability", 60, 300)
    email_exists = phone_exists = slug_exists = False

    if slug and slug.strip():
        clean_slug = slug.strip().lower()
        slug_exists = clean_slug in RESERVED_SLUGS or bool(
            db.query(Workspace.id).filter(func.lower(Workspace.slug) == clean_slug).first()
        )

    if email and email.strip():
        email_exists = bool(
            db.query(User.id).filter(func.lower(User.email) == email.strip().lower()).first()
        )

    if phone and phone.strip():
        normalized = normalize_phone(phone, country or "IN")
        if normalized:
            phone_exists = bool(db.query(User.id).filter(User.phone_e164 == normalized).first())

    return {
        "email_exists": email_exists,
        "phone_exists": phone_exists,
        "slug_exists": slug_exists,
        "email_message": "Email is already registered" if email_exists else None,
        "phone_message": "Mobile number is already registered" if phone_exists else None,
        "slug_message": "Workspace URL is already taken" if slug_exists else None,
    }
