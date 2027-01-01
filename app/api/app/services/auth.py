"""
Authentication and canonical identity resolution.

Every sign-in method (password, Google, WhatsApp OTP, invitation acceptance) ends in
`AuthService.issue_session(user)`, so the same person always gets the same user id,
memberships, role and next page regardless of how they signed in.

Identity rules:
- Emails are normalized (trimmed, lower-cased) before every lookup and insert.
- A Google identity is keyed by Google's stable `sub`. On first Google sign-in it is linked
  to an existing account only when both sides have a verified email; otherwise the user
  must sign in with their existing method and link Google from their profile.
- A phone number becomes a sign-in identity (`phone_e164`) only after OTP verification.
- Owner-created Member/Trainer records are attached to an account only through a verified
  email or verified phone.
- Linking never overwrites an existing password, provider, or profile data.
"""
import hashlib
import logging
import re
import secrets
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone

import httpx
from fastapi import HTTPException, status
from jose import JWTError, jwt
from sqlalchemy import and_, func, or_
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.email import PLACEHOLDER_EMAIL_DOMAIN, real_email, send_password_reset_email, send_registration_otp
from app.core.phone import normalize_phone, workspace_country
from app.core.security import create_access_token, get_password_hash, verify_password
from app.models.auth import AuthIdentity, AuthSession, PasswordResetToken, PendingRegistration
from app.models.member import Member
from app.models.trainer import Trainer
from app.models.user import User, UserRole, Workspace, WorkspaceMember
from app.schemas.auth import (
    GoogleLoginRequest,
    LoginRequest,
    MemberRegisterRequest,
    RegisterRequest,
    SignupRequest,
    Token,
    UserResponse,
    VerifyRegisterOtpRequest,
)
from app.services import message_log, tool_access
from app.services.otp import PURPOSE_AUTH, PURPOSE_LINK, PhoneOtpService

logger = logging.getLogger(__name__)

# Stored in users.hashed_password for accounts that have no password yet (e.g. Google-only).
# It is not a bcrypt hash, so verify_password() always rejects it.
UNUSABLE_PASSWORD = "!unusable"
GOOGLE = "google"
SIGNUP_TOKEN_PURPOSE = "phone_signup"
SIGNUP_TOKEN_MINUTES = 20

ROLE_PRIORITY = {
    UserRole.OWNER: 0,
    UserRole.ADMIN: 1,
    UserRole.MANAGER: 2,
    UserRole.STAFF: 3,
    UserRole.TRAINER: 4,
    UserRole.USER: 5,
}


def normalize_email(email: str) -> str:
    return str(email).strip().lower()


def has_usable_password(user: User) -> bool:
    return bool(user.hashed_password) and user.hashed_password.startswith("$2")


def role_home_path(slug: str, role: str) -> str:
    role = (role or "").upper()
    if role == "TRAINER":
        return f"/{slug}/trainer/dashboard"
    if role in ("USER", "MEMBER"):
        return f"/{slug}/member/dashboard"
    return f"/{slug}/dashboard"


@dataclass
class GoogleProfile:
    subject: str
    email: str
    email_verified: bool
    name: str | None


def verify_google_access_token(access_token: str) -> GoogleProfile:
    """
    Validates a Google OAuth access token server-side and checks it was issued to
    one of our clients (aud/azp in GOOGLE_CLIENT_ID / GOOGLE_MOBILE_CLIENT_IDS). Tokens minted for other apps are rejected.
    """
    invalid = HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Google sign-in could not be verified.")
    try:
        resp = httpx.get(
            "https://oauth2.googleapis.com/tokeninfo",
            params={"access_token": access_token},
            timeout=10,
        )
    except httpx.HTTPError:
        raise HTTPException(status_code=503, detail="Google sign-in is temporarily unavailable.")
    if resp.status_code != 200:
        raise invalid
    info = resp.json()

    audience = info.get("aud") or info.get("azp")
    allowed_clients = settings.google_allowed_client_ids
    if allowed_clients:
        if audience not in allowed_clients:
            raise invalid
    elif settings.is_production:
        raise HTTPException(status_code=503, detail="Google sign-in is not configured.")
    else:
        logger.warning("GOOGLE_CLIENT_ID is not set; Google token audience is not being checked (development only).")

    subject = info.get("sub")
    email = info.get("email")
    if not subject or not email:
        raise invalid
    email_verified = str(info.get("email_verified", "")).lower() == "true"

    name = None
    try:
        profile = httpx.get(
            "https://www.googleapis.com/oauth2/v3/userinfo",
            headers={"Authorization": f"Bearer {access_token}"},
            timeout=10,
        )
        if profile.status_code == 200:
            name = profile.json().get("name")
    except httpx.HTTPError:
        pass
    return GoogleProfile(subject=subject, email=normalize_email(email), email_verified=email_verified, name=name)


class AuthService:
    def __init__(self, db: Session):
        self.db = db

    # ─── Session issuance (single exit point for every sign-in method) ─────

    def _active_memberships(self, user: User) -> list[WorkspaceMember]:
        return (
            self.db.query(WorkspaceMember)
            .join(Workspace, Workspace.id == WorkspaceMember.workspace_id)
            .filter(
                WorkspaceMember.user_id == user.id,
                WorkspaceMember.is_active == True,
                Workspace.is_active == True,
            )
            .all()
        )

    def select_membership(self, user: User, workspace_hint: str | None = None) -> WorkspaceMember | None:
        if workspace_hint == "__personal__":
            return None
        memberships = self._active_memberships(user)
        if not memberships:
            return None
        if workspace_hint:
            for m in memberships:
                if workspace_hint in (m.workspace_id, m.workspace.slug):
                    return m
        return sorted(
            memberships,
            key=lambda m: (ROLE_PRIORITY.get(m.role, 9), m.created_at or datetime.min),
        )[0]

    def describe_user(self, user: User, workspace_hint: str | None = None) -> tuple[UserResponse, str, bool]:
        membership = self.select_membership(user, workspace_hint)
        workspace = membership.workspace if membership else None
        if user.is_superadmin and workspace_hint != "__personal__":
            role = "SUPER_ADMIN"
        elif membership:
            role = membership.role.value if hasattr(membership.role, "value") else str(membership.role)
        else:
            role = "USER"

        onboarding_required = False
        if user.is_superadmin and workspace_hint != "__personal__":
            next_path = "/superadmin/dashboard"
        elif not workspace:
            if getattr(user, "fitness_mode", None) == "independent" or workspace_hint == "__personal__":
                onboarding_required = False
                next_path = "/independent"
            else:
                onboarding_required = True
                next_path = "/onboarding"
        elif role == UserRole.OWNER.value and not workspace.onboarding_completed:
            onboarding_required = True
            next_path = "/onboarding"
        else:
            next_path = role_home_path(workspace.slug, role)

        phone_val = str(user.phone_e164 or user.phone) if (user.phone_e164 or user.phone) else None
        response = UserResponse(
            id=str(user.id),
            rep_id=getattr(user, "rep_id", None),
            email=real_email(str(user.email)) or "",
            full_name=str(user.full_name),
            phone=phone_val,
            avatar_url=user.avatar_url or None,
            is_superadmin=bool(user.is_superadmin),
            is_active=bool(user.is_active),
            role=role,
            workspace_id=str(workspace.id) if workspace and workspace.id else None,
            workspace_slug=str(workspace.slug) if workspace and workspace.slug else None,
            gym_name=str(workspace.name) if workspace and workspace.name else None,
            gym_logo_url=str(workspace.logo_url) if workspace and workspace.logo_url else None,
            preferred_language=getattr(user, "preferred_language", "en") or "en",
            email_verified=bool(user.email_verified),
            phone_verified=bool(user.phone_verified),
            onboarding_required=onboarding_required,
            fitness_mode="independent" if workspace_hint == "__personal__" else getattr(user, "fitness_mode", None),
            goal_prompted=getattr(user, "goal_prompted_at", None) is not None,
            currency=(workspace.currency or "INR") if workspace else None,
            workspace_kind=(workspace.kind or "gym") if workspace else "gym",
            tools_off=tool_access.tools_off(self.db, workspace, role) if workspace else [],
        )
        return response, next_path, onboarding_required

    def issue_session(
        self,
        user: User,
        workspace_hint: str | None = None,
        session: AuthSession | None = None,
        user_agent: str | None = None,
        ip_address: str | None = None,
    ) -> Token:
        """Issues an access token bound to a server-side session (new, or `session` on refresh)."""
        if not user.is_active:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="This account has been deactivated.")
        user_response, next_path, onboarding_required = self.describe_user(user, workspace_hint)
        now = datetime.now(timezone.utc)
        raw_refresh = secrets.token_urlsafe(48)
        if session is None:
            session = AuthSession(
                user_id=user.id,
                user_agent=(user_agent or "")[:255] or None,
                ip_address=(ip_address or "")[:64] or None,
            )
            self.db.add(session)
        session.refresh_token_hash = hashlib.sha256(raw_refresh.encode()).hexdigest()
        session.expires_at = now + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)
        session.last_used_at = now
        self.db.flush()
        token = create_access_token(
            subject=user.id,
            workspace_id=user_response.workspace_id,
            role=user_response.role,
            session_id=session.id,
            personal_mode=(workspace_hint == "__personal__"),
        )
        self.db.commit()
        return Token(
            refresh_token=raw_refresh,
            expires_in=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
            access_token=token,
            workspace_id=user_response.workspace_id,
            workspace_slug=user_response.workspace_slug,
            gym_name=user_response.gym_name,
            gym_logo_url=user_response.gym_logo_url,
            role=user_response.role,
            user=user_response,
            next_path=next_path,
            onboarding_required=onboarding_required,
        )

    def refresh_session(self, raw_refresh: str, workspace_hint: str | None = None) -> Token:
        """Rotates a refresh token. Reusing an already-rotated token revokes that session."""
        invalid = HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Your session has expired. Please sign in again.")
        token_hash = hashlib.sha256(raw_refresh.strip().encode()).hexdigest()
        session = self.db.query(AuthSession).filter(AuthSession.refresh_token_hash == token_hash).first()
        if session is None or session.revoked_at is not None:
            raise invalid
        expires = session.expires_at if session.expires_at.tzinfo else session.expires_at.replace(tzinfo=timezone.utc)
        if datetime.now(timezone.utc) > expires:
            session.revoked_at = datetime.now(timezone.utc)
            session.revoked_reason = "expired"
            self.db.commit()
            raise invalid
        user = self.db.query(User).filter(User.id == session.user_id).first()
        if user is None or not user.is_active:
            raise invalid
        return self.issue_session(user, workspace_hint, session=session)

    def revoke_session(self, session_id: str | None, user_id: str, reason: str = "logout") -> None:
        if not session_id:
            return
        session = self.db.query(AuthSession).filter(AuthSession.id == session_id, AuthSession.user_id == user_id).first()
        if session and session.revoked_at is None:
            session.revoked_at = datetime.now(timezone.utc)
            session.revoked_reason = reason
            self.db.commit()

    def revoke_all_sessions(self, user_id: str, reason: str, keep_session_id: str | None = None) -> int:
        q = self.db.query(AuthSession).filter(AuthSession.user_id == user_id, AuthSession.revoked_at.is_(None))
        if keep_session_id:
            q = q.filter(AuthSession.id != keep_session_id)
        now = datetime.now(timezone.utc)
        count = 0
        for session in q.all():
            session.revoked_at = now
            session.revoked_reason = reason
            count += 1
        self.db.commit()
        return count

    # ─── Lookups ───────────────────────────────────────────────────────────

    def get_by_email(self, email: str) -> User | None:
        return self.db.query(User).filter(func.lower(User.email) == normalize_email(email)).first()

    def get_by_phone(self, phone_e164: str) -> User | None:
        user = self.db.query(User).filter(User.phone_e164 == phone_e164).first()
        if user:
            return user
        user = self.db.query(User).filter(User.phone == phone_e164).first()
        if user:
            return user
        clean = re.sub(r"\D", "", phone_e164)
        last10 = clean[-10:] if len(clean) >= 10 else clean
        last8 = clean[-8:] if len(clean) >= 8 else clean
        user = self.db.query(User).filter(
            or_(User.phone == last10, User.phone.like(f"%{last8}%"))
        ).first()
        if user and not user.phone_e164:
            user.phone_e164 = phone_e164
            self.db.flush()
        return user

    def phone_exists(self, phone_e164: str) -> bool:
        """Checks if a user, member, or trainer exists with this phone number."""
        clean = re.sub(r"\D", "", phone_e164)
        last10 = clean[-10:] if len(clean) >= 10 else clean
        last8 = clean[-8:] if len(clean) >= 8 else clean

        # 1. User
        user = (
            self.db.query(User.id)
            .filter(
                or_(
                    User.phone_e164 == phone_e164,
                    User.phone == phone_e164,
                    User.phone == last10,
                    User.phone.like(f"%{last8}%"),
                )
            )
            .first()
        )
        if user:
            return True

        # 2. Member
        member = (
            self.db.query(Member.id)
            .filter(
                or_(
                    Member.phone == phone_e164,
                    Member.phone == last10,
                    Member.phone.like(f"%{last8}%"),
                )
            )
            .first()
        )
        if member:
            return True

        # 3. Trainer
        trainer = (
            self.db.query(Trainer.id)
            .filter(
                or_(
                    Trainer.phone == phone_e164,
                    Trainer.phone == last10,
                    Trainer.phone.like(f"%{last8}%"),
                )
            )
            .first()
        )
        if trainer:
            return True

        return False

    # ─── Password sign-in ──────────────────────────────────────────────────

    def authenticate(self, req: LoginRequest) -> User:
        identifier = req.email.strip()
        invalid = HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, detail="Incorrect email, phone or password."
        )
        user: User | None
        if "@" in identifier:
            user = self.get_by_email(identifier)
        else:
            phone = normalize_phone(identifier, req.country or "IN")
            user = self.get_by_phone(phone) if phone else None
            if user is None:
                # Legacy accounts stored the raw phone string before phone_e164 existed.
                user = self.db.query(User).filter(User.phone == identifier).first()

        if user is None or not verify_password(req.password, user.hashed_password):
            # Accounts without a password (e.g. Google-only) intentionally fail here.
            raise invalid
        if not user.is_active:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="This account has been deactivated.")

        self.attach_verified_records(user)
        self.db.commit()
        return user

    # ─── Google ────────────────────────────────────────────────────────────

    def google_authenticate(self, req: GoogleLoginRequest) -> User:
        profile = verify_google_access_token(req.token)
        identity = (
            self.db.query(AuthIdentity)
            .filter(AuthIdentity.provider == GOOGLE, AuthIdentity.provider_subject == profile.subject)
            .first()
        )
        if identity:
            user = identity.user
            identity.last_used_at = datetime.now(timezone.utc)
        else:
            if not profile.email_verified:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="Your Google account email is not verified.",
                )
            user = self.get_by_email(profile.email)
            if user is None:
                user = User(
                    email=profile.email,
                    full_name=(profile.name or profile.email.split("@")[0]).strip()[:255],
                    hashed_password=UNUSABLE_PASSWORD,
                    email_verified=True,
                    is_active=True,
                    fitness_mode="independent" if req.account_type == "independent" else None,
                )
                self.db.add(user)
                self.db.flush()
            elif any(i.provider == GOOGLE for i in user.identities):
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="This account is linked to a different Google account. Sign in with that one or with your password.",
                )
            elif not user.email_verified:
                # Never merge into an account whose email ownership was never proven.
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail=(
                        "An account with this email already exists but its email isn't verified yet. "
                        "Sign in with your password or WhatsApp code, then connect Google from Profile."
                    ),
                )
            if (
                req.account_type == "independent"
                and not user.fitness_mode
                and not user.is_superadmin
                and not self._active_memberships(user)
            ):
                user.fitness_mode = "independent"
            self.db.add(
                AuthIdentity(
                    user_id=user.id,
                    provider=GOOGLE,
                    provider_subject=profile.subject,
                    email=profile.email,
                    last_used_at=datetime.now(timezone.utc),
                )
            )

        if not user.is_active:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="This account has been deactivated.")
        self.attach_verified_records(user)
        try:
            self.db.commit()
        except IntegrityError:
            self.db.rollback()
            raise HTTPException(status_code=409, detail="This Google account is already linked to another user.")
        self.db.refresh(user)
        return user

    def link_google(self, user: User, access_token: str) -> None:
        profile = verify_google_access_token(access_token)
        existing = (
            self.db.query(AuthIdentity)
            .filter(AuthIdentity.provider == GOOGLE, AuthIdentity.provider_subject == profile.subject)
            .first()
        )
        if existing and existing.user_id != user.id:
            raise HTTPException(status_code=409, detail="This Google account is already linked to another REPSI account.")
        if existing:
            return
        if any(i.provider == GOOGLE for i in user.identities):
            raise HTTPException(status_code=409, detail="A Google account is already connected. Disconnect it first.")
        if profile.email_verified and user.email.endswith(PLACEHOLDER_EMAIL_DOMAIN):
            # A phone-only account gets its first real email from Google, which has just proven it.
            if self.get_by_email(profile.email):
                raise HTTPException(status_code=409, detail="Another REPSI account already uses this Google email.")
            user.email = normalize_email(profile.email)
        if not profile.email_verified or profile.email != normalize_email(user.email):
            raise HTTPException(
                status_code=409,
                detail="Connect the Google account that uses the same email address as your REPSI account.",
            )
        self.db.add(
            AuthIdentity(user_id=user.id, provider=GOOGLE, provider_subject=profile.subject, email=profile.email)
        )
        # Google has just proven ownership of this exact email address.
        user.email_verified = True
        self.attach_verified_records(user)
        self.db.commit()

    def unlink_google(self, user: User) -> None:
        identity = next((i for i in user.identities if i.provider == GOOGLE), None)
        if identity is None:
            raise HTTPException(status_code=404, detail="No Google account is connected.")
        if not has_usable_password(user) and not (user.phone_verified and user.phone_e164):
            raise HTTPException(
                status_code=400,
                detail="Set a password or verify a phone number before disconnecting Google, so you can still sign in.",
            )
        self.db.delete(identity)
        self.db.commit()

    # ─── WhatsApp OTP sign-in / sign-up ───────────────────────────────────

    def verify_phone_for_auth(self, phone_e164: str, code: str) -> tuple[User | None, str | None]:
        """Returns (user, None) for an existing account or (None, registration_token)."""
        PhoneOtpService(self.db).verify(phone_e164, PURPOSE_AUTH, code)
        user = self.get_by_phone(phone_e164) or self._user_from_gym_record(phone_e164)
        if user is not None:
            if not user.is_active:
                self.db.commit()
                raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="This account has been deactivated.")
            user.phone_verified = True
            self.attach_verified_records(user)
            self.db.commit()
            return user, None
        self.db.commit()
        return None, self._make_signup_token(phone_e164)

    def find_proven_user(self, phone: str | None = None, email: str | None = None) -> User | None:
        """
        The active account that has proven it owns this number or email. Used when gym staff type contact
        details: an unproven match could be someone else, so it must not be linked.
        """
        e164 = normalize_phone(phone, "IN") if phone else None
        proven = []
        if e164:
            proven.append(and_(User.phone_e164 == e164, User.phone_verified.is_(True)))
        if email:
            proven.append(and_(func.lower(User.email) == normalize_email(email), User.email_verified.is_(True)))
        if not proven:
            return None
        return self.db.query(User).filter(or_(*proven), User.is_active.is_(True)).first()

    def _user_from_gym_record(self, phone_e164: str) -> User | None:
        """
        A gym added this person with just a name and mobile number. The number has now been proven, so
        their account starts here, without a sign-up form. The gym's email is not copied: nobody proved it.
        """
        for model in (Trainer, Member):
            rows = self.db.query(model).filter(
                model.user_id.is_(None), model.phone.like(f"%{phone_e164[-8:]}%")
            ).order_by(model.created_at.desc()).all()
            record = next((r for r in rows if normalize_phone(r.phone, workspace_country(self.db, r.workspace_id)) == phone_e164), None)
            if record is None:
                continue
            name = record.name if model is Trainer else f"{record.first_name} {record.last_name or ''}"
            user = User(
                email=f"{phone_e164.lstrip('+')}{PLACEHOLDER_EMAIL_DOMAIN}", full_name=name.strip()[:255],
                hashed_password=UNUSABLE_PASSWORD, phone=phone_e164, phone_e164=phone_e164,
                phone_verified=True, email_verified=False, is_active=True,
            )
            self.db.add(user)
            self.db.flush()
            return user
        return None

    @staticmethod
    def _make_signup_token(phone_e164: str) -> str:
        payload = {
            "purpose": SIGNUP_TOKEN_PURPOSE,
            "phone": phone_e164,
            "exp": datetime.now(timezone.utc) + timedelta(minutes=SIGNUP_TOKEN_MINUTES),
        }
        return jwt.encode(payload, settings.SECRET_KEY, algorithm=settings.ALGORITHM)

    @staticmethod
    def _read_signup_token(token: str) -> str:
        try:
            payload = jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
        except JWTError:
            payload = {}
        if payload.get("purpose") != SIGNUP_TOKEN_PURPOSE or not payload.get("phone") or payload.get("sub"):
            raise HTTPException(
                status_code=400,
                detail="Your phone verification has expired. Please verify your number again.",
            )
        return payload["phone"]

    def signup_user(self, req: SignupRequest) -> User:
        email = normalize_email(req.email) if req.email else None

        # Mode 1: Dual OTP verification (both WhatsApp and email verified)
        if req.phone_code and req.email_code:
            from app.core.phone import require_phone
            from app.services.otp import EmailOtpService, PhoneOtpService, PURPOSE_AUTH

            if not req.phone:
                raise HTTPException(status_code=422, detail="Phone number is required.")
            phone = require_phone(req.phone, req.country or "IN", "mobile")

            if self.get_by_phone(phone):
                raise HTTPException(status_code=409, detail="This phone number already has an account. Please sign in.")
            if self.get_by_email(email):
                raise HTTPException(status_code=409, detail="An account with this email already exists. Please sign in.")

            # Verify email code (without consuming yet)
            email_ch = EmailOtpService(self.db).verify(email, PURPOSE_AUTH, req.email_code, consume=False)
            # Verify phone last because Fast2SMS consumes a code when it confirms it.
            phone_ch = PhoneOtpService(self.db).verify(phone, PURPOSE_AUTH, req.phone_code, consume=False)

            # Both passed verification: consume both challenges
            now = datetime.now(timezone.utc)
            phone_ch.consumed_at = now
            phone_ch.code_hash = None
            email_ch.consumed_at = now
            email_ch.code_hash = None
            self.db.flush()

            user = User(
                email=email,
                full_name=req.full_name,
                hashed_password=get_password_hash(req.password),
                phone=phone,
                phone_e164=phone,
                phone_verified=True,
                email_verified=True,
                is_active=True,
                fitness_mode="independent" if req.account_type == "independent" else None,
            )
            self.db.add(user)
            try:
                self.db.flush()
                self.attach_verified_records(user)
                self.db.commit()
            except IntegrityError:
                self.db.rollback()
                raise HTTPException(status_code=409, detail="An account with these details already exists. Please sign in.")
            self.db.refresh(user)
            return user

        # Mode 2: Legacy registration_token mode
        elif req.registration_token:
            phone = self._read_signup_token(req.registration_token)
            if self.get_by_phone(phone):
                raise HTTPException(status_code=409, detail="This phone number already has an account. Please sign in.")
            if email and self.get_by_email(email):
                raise HTTPException(
                    status_code=409,
                    detail=(
                        "An account with this email already exists. Sign in to that account and add this "
                        "phone number from Profile → Sign-in methods."
                    ),
                )
            user = User(
                email=email or f"{phone.lstrip('+')}{PLACEHOLDER_EMAIL_DOMAIN}",
                full_name=req.full_name,
                hashed_password=get_password_hash(req.password) if req.password else UNUSABLE_PASSWORD,
                phone=phone,
                phone_e164=phone,
                phone_verified=True,
                email_verified=False,
                is_active=True,
                fitness_mode="independent" if req.account_type == "independent" else None,
            )
            self.db.add(user)
            try:
                self.db.flush()
                self.attach_verified_records(user)
                self.db.commit()
            except IntegrityError:
                self.db.rollback()
                raise HTTPException(status_code=409, detail="An account with these details already exists. Please sign in.")
            self.db.refresh(user)
            return user
        # Mode 3: Email-only OTP verification (for independent / email-first signup)
        elif req.email_code and not req.phone_code:
            from app.core.phone import normalize_phone
            from app.services.otp import EmailOtpService, PURPOSE_AUTH

            if self.get_by_email(email):
                raise HTTPException(status_code=409, detail="An account with this email already exists. Please sign in.")
            if req.phone and req.phone.strip():
                normalized_phone = normalize_phone(req.phone, req.country or "IN")
                if normalized_phone and self.get_by_phone(normalized_phone):
                    raise HTTPException(status_code=409, detail="This phone number already has an account. Please sign in.")
            # An unverified number is never stored on the account: sign-in lookups match users.phone,
            # so anyone could otherwise park someone else's number here and capture their OTP login.
            # The number is added (and verified) later from Profile → Sign-in methods.

            EmailOtpService(self.db).verify(email, PURPOSE_AUTH, req.email_code, consume=True)
            user = User(
                email=email,
                full_name=req.full_name,
                hashed_password=get_password_hash(req.password),
                phone=None,
                phone_e164=None,
                phone_verified=False,
                email_verified=True,
                is_active=True,
                fitness_mode="independent" if req.account_type == "independent" else None,
            )
            self.db.add(user)
            try:
                self.db.flush()
                self.attach_verified_records(user)
                self.db.commit()
            except IntegrityError:
                self.db.rollback()
                raise HTTPException(status_code=409, detail="An account with these details already exists. Please sign in.")
            self.db.refresh(user)
            return user

        else:
            raise HTTPException(
                status_code=422,
                detail="Verification required: provide both WhatsApp and email verification codes, an email verification code, or a valid registration token.",
            )

    signup_with_verified_phone = signup_user

    def list_user_workspaces(self, user: User) -> list[dict]:
        memberships = self._active_memberships(user)
        return [
            {
                "workspace_id": m.workspace.id,
                "workspace_slug": m.workspace.slug,
                "name": m.workspace.name,
                "logo_url": m.workspace.logo_url,
                "kind": m.workspace.kind or "gym",
                "role": m.role.value if hasattr(m.role, "value") else str(m.role),
            }
            for m in sorted(memberships, key=lambda item: (ROLE_PRIORITY.get(item.role, 9), item.created_at or datetime.min))
        ]

    def switch_workspace(
        self,
        user: User,
        workspace_id: str | None,
        session: AuthSession | None = None,
    ) -> Token:
        if not workspace_id:
            if not user.fitness_mode:
                user.fitness_mode = "independent"
            return self.issue_session(user, "__personal__", session=session)
        memberships = self._active_memberships(user)
        match = next((m for m in memberships if workspace_id in (m.workspace_id, m.workspace.slug)), None)
        if not match and not user.is_superadmin:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You do not belong to this gym workspace.",
            )
        return self.issue_session(user, match.workspace_id if match else workspace_id, session=session)

    def link_phone(self, user: User, phone_e164: str, code: str) -> None:
        PhoneOtpService(self.db).verify(phone_e164, PURPOSE_LINK, code)
        owner = self.get_by_phone(phone_e164)
        if owner and owner.id != user.id:
            self.db.commit()
            raise HTTPException(status_code=409, detail="This phone number is already used by another account.")
        user.phone_e164 = phone_e164
        user.phone = phone_e164
        user.phone_verified = True
        self.attach_verified_records(user)
        self.db.commit()

    # ─── Password recovery / management ───────────────────────────────────

    def request_password_reset(self, email: str) -> None:
        user = self.get_by_email(email)
        if user is None or not user.is_active:
            return  # Same response either way; no account enumeration.
        from app.core.demo import is_demo_email

        if is_demo_email(user.email):
            return  # The shared demo login's password is managed in .env only.
        raw = secrets.token_urlsafe(32)
        now = datetime.now(timezone.utc)
        self.db.query(PasswordResetToken).filter(
            PasswordResetToken.user_id == user.id, PasswordResetToken.used_at.is_(None)
        ).update({"used_at": now}, synchronize_session=False)
        self.db.add(
            PasswordResetToken(
                user_id=user.id,
                token_hash=hashlib.sha256(raw.encode()).hexdigest(),
                expires_at=now + timedelta(minutes=settings.PASSWORD_RESET_EXPIRE_MINUTES),
            )
        )
        self.db.commit()
        reset_url = f"{settings.FRONTEND_URL.rstrip('/')}/reset-password?token={raw}"
        message_log.record_email(self.db, "password_reset", send_password_reset_email(user.email, user.full_name, reset_url))

    def reset_password(self, raw_token: str, new_password: str) -> User:
        token_hash = hashlib.sha256(raw_token.strip().encode()).hexdigest()
        record = self.db.query(PasswordResetToken).filter(PasswordResetToken.token_hash == token_hash).first()
        invalid = HTTPException(status_code=400, detail="This reset link is invalid or has expired.")
        if record is None or record.used_at is not None:
            raise invalid
        expires = record.expires_at if record.expires_at.tzinfo else record.expires_at.replace(tzinfo=timezone.utc)
        if datetime.now(timezone.utc) > expires:
            raise invalid
        user = self.db.query(User).filter(User.id == record.user_id).first()
        if user is None or not user.is_active:
            raise invalid
        user.hashed_password = get_password_hash(new_password)
        # The reset link was delivered to this inbox, which proves email ownership.
        user.email_verified = True
        record.used_at = datetime.now(timezone.utc)
        self.attach_verified_records(user)
        self.db.commit()
        # Whoever knew the old password is signed out everywhere.
        self.revoke_all_sessions(user.id, "password_reset")
        return user

    def change_password(
        self, user: User, current_password: str | None, new_password: str, keep_session_id: str | None = None
    ) -> None:
        if has_usable_password(user):
            if not current_password or not verify_password(current_password, user.hashed_password):
                raise HTTPException(status_code=400, detail="Your current password is incorrect.")
        user.hashed_password = get_password_hash(new_password)
        self.db.commit()
        # Other devices are signed out; the device that changed the password stays signed in.
        self.revoke_all_sessions(user.id, "password_changed", keep_session_id=keep_session_id)

    def delete_account(self, user: User, password: str | None, confirm: str) -> None:
        """
        Self-service account deletion (required by app stores). The sign-in identity is erased and
        anonymised; gym business records (members, payments, attendance) stay with the gym,
        unlinked from this login. Owners must close or hand over their gym first.
        """
        if confirm.strip().upper() != "DELETE":
            raise HTTPException(status_code=400, detail='Type DELETE to confirm account deletion.')
        if has_usable_password(user) and (not password or not verify_password(password, user.hashed_password)):
            raise HTTPException(status_code=400, detail="Your password is incorrect.")
        if user.is_superadmin:
            raise HTTPException(status_code=403, detail="Platform administrator accounts can't be deleted here.")

        memberships = self.db.query(WorkspaceMember).filter(WorkspaceMember.user_id == user.id).all()
        owned = [m for m in memberships if m.is_active and m.role == UserRole.OWNER]
        if owned:
            raise HTTPException(
                status_code=409,
                detail="You own a gym on REPSI. Close it in Gym settings before deleting your account.",
            )

        from app.core.audit import record_audit
        from app.models.ai import AiAnswerReport, UserAiConnection
        from app.models.health import HealthDailyActivity
        from app.models.personal import (
            GymJoinRequest,
            PersonalActivitySession,
            PersonalActivityStream,
            PersonalFitnessProfile,
            PersonalFoodItem,
            PersonalFoodLog,
            PersonalMealTemplate,
            PersonalMeasurement,
            PersonalPhysiqueGoal,
            PersonalProgressPhoto,
            PersonalShoe,
            PersonalWaterLog,
            PersonalWorkoutPlan,
        )
        from app.services.physique import erase_photo_files

        erase_photo_files(self.db, user.id)  # before anything else: if a file can't go, nothing is deleted

        for m in memberships:
            m.is_active = False
            record_audit(self.db, m.workspace_id, user.id, "account.deleted", resource_type="user", resource_id=user.id)
        self.db.query(HealthDailyActivity).filter(HealthDailyActivity.user_id == user.id).delete(synchronize_session=False)
        # Personal (independent-mode) records belong to the account, not a gym, so they are erased with it.
        # Order matters: food logs reference custom foods.
        for model in (
            PersonalFoodLog,
            PersonalWaterLog,
            PersonalMealTemplate,
            PersonalFoodItem,
            PersonalActivityStream,  # GPS tracks before their activities
            PersonalActivitySession,
            PersonalShoe,
            PersonalWorkoutPlan,
            PersonalMeasurement,
            PersonalProgressPhoto,
            PersonalPhysiqueGoal,
            PersonalFitnessProfile,
            GymJoinRequest,
            UserAiConnection,  # their own AI key
            AiAnswerReport,  # AI answers they reported
        ):
            self.db.query(model).filter(model.user_id == user.id).delete(synchronize_session=False)
        self.db.query(Member).filter(Member.user_id == user.id).update({Member.user_id: None}, synchronize_session=False)
        self.db.query(Trainer).filter(Trainer.user_id == user.id).update({Trainer.user_id: None}, synchronize_session=False)
        for identity in list(user.identities):
            self.db.delete(identity)

        user.is_active = False
        user.email = f"deleted-{user.id}@deleted.invalid"
        user.full_name = "Deleted user"
        user.phone = None
        user.phone_e164 = None
        user.phone_verified = False
        user.email_verified = False
        user.birth_month = None
        previous_avatar = user.avatar_url
        user.avatar_url = None
        user.hashed_password = UNUSABLE_PASSWORD
        self.db.commit()
        from app.core.images import delete_image

        delete_image(previous_avatar, f"avatars/{user.id}", f"/api/v1/auth/avatars/{user.id}")
        self.revoke_all_sessions(user.id, "account_deleted")

    # ─── Owner-created Member / Trainer records ───────────────────────────

    def attach_verified_records(self, user: User) -> None:
        """
        Attach unclaimed Member/Trainer rows (created by gym staff) to this account, but
        only through identifiers this user has proven: a verified email or verified phone.
        Never downgrades an existing workspace role.
        """
        phone = user.phone_e164 if user.phone_verified else None

        def phone_matches(raw: str | None, country: str | None = None) -> bool:
            return bool(phone and raw and normalize_phone(raw, country or "IN") == phone)

        def candidates(model, email_col, phone_col):
            filters = []
            if user.email_verified and user.email:
                filters.append(func.lower(email_col) == normalize_email(user.email))
            if phone:
                filters.append(phone_col.like(f"%{phone[-8:]}%"))
            if not filters:
                return []
            rows = self.db.query(model).filter(model.user_id.is_(None), or_(*filters)).all()
            email_norm = normalize_email(user.email) if user.email_verified and user.email else None
            return [
                r for r in rows
                if (email_norm and (r.email or "").strip().lower() == email_norm) or phone_matches(getattr(r, "phone", None))
            ]

        for member in candidates(Member, Member.email, Member.phone):
            member.user_id = user.id
            self._ensure_membership(user, member.workspace_id, UserRole.USER)
        for trainer in candidates(Trainer, Trainer.email, Trainer.phone):
            trainer.user_id = user.id
            self._ensure_membership(user, trainer.workspace_id, UserRole.TRAINER)
        self.db.flush()

    def _ensure_membership(self, user: User, workspace_id: str, role: UserRole) -> WorkspaceMember:
        membership = (
            self.db.query(WorkspaceMember)
            .filter(WorkspaceMember.workspace_id == workspace_id, WorkspaceMember.user_id == user.id)
            .first()
        )
        if membership is None:
            membership = WorkspaceMember(workspace_id=workspace_id, user_id=user.id, role=role, is_active=True)
            self.db.add(membership)
            self.db.flush()
        elif ROLE_PRIORITY.get(role, 9) < ROLE_PRIORITY.get(membership.role, 9):
            # Only ever upgrade (e.g. USER -> TRAINER), never demote an OWNER/ADMIN.
            membership.role = role
        return membership

    # ─── Legacy registration endpoints ────────────────────────────────────

    def register(self, req: RegisterRequest) -> tuple[User, Workspace, str]:
        """
        Legacy owner registration (used by the mobile app and tests). It does not prove
        email ownership, so the account is created with email_verified=False and is never
        auto-linked to Google or to owner-created records by email.
        """
        enabled = settings.LEGACY_REGISTRATION_ENABLED
        if enabled is None:
            enabled = settings.ENVIRONMENT.lower() != "production"
        if not enabled:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Please sign up with email verification instead.",
            )
        normalized_email = normalize_email(req.email)
        if self.get_by_email(normalized_email):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="An account with this email address already exists.",
            )

        user = User(
            email=normalized_email,
            full_name=req.full_name,
            hashed_password=get_password_hash(req.password),
            phone=req.gym_phone,
            email_verified=False,
            is_active=True,
        )
        self.db.add(user)
        self.db.flush()

        workspace = Workspace(
            name=req.gym_name,
            slug=self.unique_slug(req.gym_name),
            phone=req.gym_phone,
            email=normalized_email,
            city=req.gym_city,
            is_active=True,
        )
        self.db.add(workspace)
        self.db.flush()
        self.db.add(
            WorkspaceMember(workspace_id=workspace.id, user_id=user.id, role=UserRole.OWNER, is_active=True)
        )
        self.db.commit()
        self.db.refresh(user)
        self.db.refresh(workspace)

        from app.services.billing import BillingService
        BillingService.get_or_create_workspace_subscription(self.db, workspace.id)

        token = create_access_token(subject=user.id, workspace_id=workspace.id, role=UserRole.OWNER.value)
        return user, workspace, token

    def unique_slug(self, name: str, exclude_workspace_id: str | None = None) -> str:
        base = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")[:60] or "gym"
        slug, counter = base, 1
        while True:
            q = self.db.query(Workspace).filter(func.lower(Workspace.slug) == slug)
            if exclude_workspace_id:
                q = q.filter(Workspace.id != exclude_workspace_id)
            if not q.first() and slug not in RESERVED_SLUGS:
                return slug
            slug = f"{base}-{counter}"
            counter += 1

    @staticmethod
    def _hash_otp(otp: str) -> str:
        return hashlib.sha256(otp.encode("utf-8")).hexdigest()

    def request_registration_otp(self, req: RegisterRequest) -> None:
        email = normalize_email(req.email)
        if self.get_by_email(email):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="An account with this email address already exists. Please sign in instead.",
            )

        now = datetime.now(timezone.utc)
        pending = self.db.query(PendingRegistration).filter(PendingRegistration.email == email).first()
        if pending and pending.last_sent_at:
            last_sent = pending.last_sent_at
            if last_sent.tzinfo is None:
                last_sent = last_sent.replace(tzinfo=timezone.utc)
            if (now - last_sent).total_seconds() < settings.OTP_RESEND_COOLDOWN_SECONDS:
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Please wait before requesting another code.",
                )

        otp = f"{secrets.randbelow(1_000_000):06d}"
        if pending is None:
            pending = PendingRegistration(email=email)
            self.db.add(pending)
        pending.full_name = req.full_name.strip()
        pending.password_hash = get_password_hash(req.password)
        pending.gym_name = req.gym_name.strip()
        pending.gym_phone = req.gym_phone
        pending.gym_city = req.gym_city
        pending.otp_hash = self._hash_otp(otp)
        pending.otp_expires_at = now + timedelta(minutes=settings.OTP_EXPIRE_MINUTES)
        pending.last_sent_at = now
        pending.attempts = 0
        self.db.commit()
        try:
            send_registration_otp(email, otp)
        except Exception:
            self.db.delete(pending)
            self.db.commit()
            raise

    def verify_registration_otp(self, req: VerifyRegisterOtpRequest) -> tuple[User, Workspace, str]:
        email = normalize_email(req.email)
        pending = self.db.query(PendingRegistration).filter(PendingRegistration.email == email).first()
        if pending is None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No pending verification was found for this email.",
            )
        if self.get_by_email(email):
            self.db.delete(pending)
            self.db.commit()
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="An account with this email address already exists.",
            )
        expires_at = pending.otp_expires_at
        if expires_at.tzinfo is None:
            expires_at = expires_at.replace(tzinfo=timezone.utc)
        if datetime.now(timezone.utc) > expires_at:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="This verification code has expired.")
        if pending.attempts >= 5:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many incorrect attempts. Request a new code.",
            )
        if not secrets.compare_digest(pending.otp_hash, self._hash_otp(req.otp.strip())):
            pending.attempts += 1
            self.db.commit()
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Incorrect verification code.")

        registration = RegisterRequest(
            full_name=pending.full_name,
            email=email,
            password="temporary-password-not-used",
            gym_name=pending.gym_name,
            gym_phone=pending.gym_phone,
            gym_city=pending.gym_city,
        )
        user, workspace, _ = self.register(registration)
        user.hashed_password = pending.password_hash
        user.email_verified = True  # proven by the emailed code
        self.db.delete(pending)
        self.db.commit()
        token = create_access_token(subject=user.id, workspace_id=workspace.id, role=UserRole.OWNER.value)
        return user, workspace, token

    def resend_registration_otp(self, email: str) -> None:
        normalized_email = normalize_email(email)
        pending = self.db.query(PendingRegistration).filter(PendingRegistration.email == normalized_email).first()
        if pending is None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No pending verification was found for this email.",
            )
        now = datetime.now(timezone.utc)
        last_sent = pending.last_sent_at
        if last_sent.tzinfo is None:
            last_sent = last_sent.replace(tzinfo=timezone.utc)
        if (now - last_sent).total_seconds() < settings.OTP_RESEND_COOLDOWN_SECONDS:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Please wait before requesting another code.",
            )
        otp = f"{secrets.randbelow(1_000_000):06d}"
        pending.otp_hash = self._hash_otp(otp)
        pending.otp_expires_at = now + timedelta(minutes=settings.OTP_EXPIRE_MINUTES)
        pending.last_sent_at = now
        pending.attempts = 0
        self.db.commit()
        try:
            send_registration_otp(normalized_email, otp)
        except Exception:
            self.db.rollback()
            raise

    def register_member(self, req: MemberRegisterRequest) -> tuple[User, Workspace | None, str]:
        normalized_email = normalize_email(req.email)
        if self.get_by_email(normalized_email):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="An account with this email address already exists.",
            )
        if req.account_type == "independent" or not (req.workspace_slug and req.workspace_slug.strip()):
            user = User(
                email=normalized_email,
                full_name=req.full_name,
                hashed_password=get_password_hash(req.password),
                phone=req.phone,
                email_verified=False,
                is_active=True,
                fitness_mode="independent",
            )
            self.db.add(user)
            self.db.commit()
            self.db.refresh(user)
            token = create_access_token(
                subject=user.id,
                workspace_id=None,
                role=UserRole.USER.value,
                personal_mode=True,
            )
            return user, None, token
        workspace = self.db.query(Workspace).filter(Workspace.slug == req.workspace_slug).first()
        if not workspace or not workspace.is_active:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Gym workspace not found.")
        # Self sign-up only claims a member record the gym already created for this email.
        # Anyone else needs an invitation, so a public gym slug is not an open door.
        member_record = (
            self.db.query(Member)
            .filter(
                Member.workspace_id == workspace.id,
                func.lower(Member.email) == normalized_email,
                Member.user_id.is_(None),
            )
            .first()
        )
        if not member_record:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Ask your gym to add you as a member or send you an invitation before signing up.",
            )
        user = User(
            email=normalized_email,
            full_name=req.full_name,
            hashed_password=get_password_hash(req.password),
            phone=req.phone,
            email_verified=False,
            is_active=True,
        )
        self.db.add(user)
        self.db.flush()
        self.db.add(WorkspaceMember(workspace_id=workspace.id, user_id=user.id, role=UserRole.USER, is_active=True))
        member_record.user_id = user.id
        self.db.commit()
        self.db.refresh(user)
        token = create_access_token(subject=user.id, workspace_id=workspace.id, role=UserRole.USER.value)
        return user, workspace, token


RESERVED_SLUGS = {
    "api", "superadmin", "auth", "onboarding", "admin", "dashboard",
    "billing", "settings", "login", "register", "pricing", "help",
    "docs", "site", "features", "solutions", "contact", "about",
    "signup", "invite", "verify-email", "forgot-password", "reset-password", "pay",
    # Public guides on repsi.app (/owner, /trainer, /user) and member pages.
    "owner", "trainer", "user", "member", "privacy", "terms", "delete-account", "download", "blog", "changelog",
    # The check-in tablet page.
    "kiosk",
}
