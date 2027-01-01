"""
Phone OTP delivery and verification.

The authentication flow only talks to `PhoneOtpService`. Which provider delivers the code is
decided by `OTP_PROVIDER`:

- "test":    no message is sent; the code is always `OTP_TEST_CODE` (default 123456).
             Refused at startup when ENVIRONMENT=production (see Settings validator).
- "aisensy": a random 6-digit code is delivered as a WhatsApp authentication template
             through the AiSensy campaign API.
- "fast2sms": a random 6-digit code is delivered through an approved Fast2SMS WhatsApp template
              and verified locally.

OTP codes are never stored in plaintext, logged or returned to the client. The API stores only
an HMAC of each code and enforces local expiry, attempt, cooldown and rate limits.
"""
import hashlib
import hmac
import logging
import re
import secrets
from datetime import datetime, timedelta, timezone
from typing import Protocol

import httpx
from fastapi import HTTPException, status
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.phone import mask_phone
from app.models.auth import EmailOtpChallenge, PhoneOtpChallenge
from app.services import message_log

logger = logging.getLogger(__name__)

PURPOSE_AUTH = "auth"  # sign in or sign up with a phone number
PURPOSE_LINK = "link"  # attach a phone number to the signed-in account
PURPOSES = {PURPOSE_AUTH, PURPOSE_LINK}


class OtpDeliveryError(Exception):
    def __init__(self, category: str, *, delivery_uncertain: bool = False, provider_message: str = ""):
        super().__init__(category)
        self.category = category
        self.delivery_uncertain = delivery_uncertain
        # The provider's own error text (never the phone or code) so ops can see why a send failed.
        self.provider_message = provider_message[:300]


class OtpProvider(Protocol):
    name: str
    verify_remotely: bool

    def generate_code(self) -> str | None: ...

    def send(self, phone_e164: str, code: str | None) -> None: ...

    def verify(self, phone_e164: str, code: str) -> bool: ...


class TestOtpProvider:
    """Development/testing provider: fixed code, no delivery."""

    name = "test"
    verify_remotely = False

    def generate_code(self) -> str:
        return settings.OTP_TEST_CODE

    def send(self, phone_e164: str, code: str | None) -> None:
        logger.info("Test OTP issued for %s (no message sent)", mask_phone(phone_e164))

    def verify(self, phone_e164: str, code: str) -> bool:
        return False


class AiSensyOtpProvider:
    """
    WhatsApp delivery via AiSensy's campaign API (POST {AISENSY_API_URL}).

    Requires an approved WhatsApp *authentication* template attached to an API campaign
    named AISENSY_CAMPAIGN_NAME whose single body parameter is the code. Authentication
    templates also carry a copy-code URL button whose parameter is the same code.
    """

    name = "aisensy"
    verify_remotely = False

    def generate_code(self) -> str:
        return f"{secrets.randbelow(1_000_000):06d}"

    def send(self, phone_e164: str, code: str | None) -> None:
        if not settings.AISENSY_API_KEY or not settings.AISENSY_CAMPAIGN_NAME:
            raise OtpDeliveryError("aisensy_not_configured")
        if code is None:
            raise OtpDeliveryError("aisensy_missing_code")
        payload = {
            "apiKey": settings.AISENSY_API_KEY,
            "campaignName": settings.AISENSY_CAMPAIGN_NAME,
            "destination": phone_e164.lstrip("+"),
            "userName": "REPSI User",
            "source": settings.AISENSY_SOURCE,
            "templateParams": [code],
            "buttons": [
                {
                    "type": "button",
                    "sub_type": "url",
                    "index": 0,
                    "parameters": [{"type": "text", "text": code}],
                }
            ],
        }
        try:
            resp = httpx.post(settings.AISENSY_API_URL, json=payload, timeout=settings.AISENSY_TIMEOUT_SECONDS)
        except httpx.HTTPError as exc:
            raise OtpDeliveryError("aisensy_transport", delivery_uncertain=True) from exc
        if resp.status_code >= 400:
            raise OtpDeliveryError("aisensy_rejected", delivery_uncertain=resp.status_code >= 500)

    def verify(self, phone_e164: str, code: str) -> bool:
        return False


class Fast2SmsOtpProvider:
    """Fast2SMS WhatsApp template delivery with local OTP verification."""

    name = "fast2sms"
    verify_remotely = False
    _BASE_URL = "https://www.fast2sms.com/dev/whatsapp"

    def generate_code(self) -> str:
        return f"{secrets.randbelow(1_000_000):06d}"

    @staticmethod
    def _mobile(phone_e164: str) -> str:
        if not re.fullmatch(r"\+91[6-9]\d{9}", phone_e164):
            raise HTTPException(
                status_code=422,
                detail="Fast2SMS WhatsApp OTP is available only for valid Indian mobile numbers.",
            )
        return phone_e164[3:]

    @staticmethod
    def _ensure_configured() -> None:
        if not settings.FAST2SMS_API_KEY.strip() or not settings.FAST2SMS_WHATSAPP_MESSAGE_ID.strip():
            raise OtpDeliveryError("fast2sms_not_configured")

    @staticmethod
    def _failure_category(payload: dict, status_code: int) -> str:
        messages = [str(payload.get("message", ""))]
        errors = payload.get("errors")
        if isinstance(errors, dict):
            messages.extend(str(item) for items in errors.values() for item in (items if isinstance(items, list) else [items]))
        elif isinstance(errors, list):
            messages.extend(str(item) for item in errors)
        error_keys = payload.get("errors_keys")
        if isinstance(error_keys, list):
            messages.extend(str(item) for item in error_keys)
        message = " ".join(messages).lower()
        if "balance" in message:
            return "fast2sms_insufficient_balance"
        if status_code == 401 or "authorization" in message:
            return "fast2sms_authorization"
        if "otp id" in message or "message_id" in message or "template" in message:
            return "fast2sms_template"
        return "fast2sms_rejected"

    def _post(self, payload: dict) -> tuple[httpx.Response, dict]:
        self._ensure_configured()
        try:
            response = httpx.post(
                self._BASE_URL,
                headers={"authorization": settings.FAST2SMS_API_KEY, "Content-Type": "application/json"},
                json=payload,
                timeout=settings.FAST2SMS_TIMEOUT_SECONDS,
            )
        except httpx.TimeoutException as exc:
            raise OtpDeliveryError("fast2sms_timeout", delivery_uncertain=True) from exc
        except httpx.HTTPError as exc:
            raise OtpDeliveryError("fast2sms_transport", delivery_uncertain=True) from exc
        try:
            data = response.json()
        except (ValueError, TypeError) as exc:
            raise OtpDeliveryError(
                "fast2sms_invalid_response",
                delivery_uncertain=200 <= response.status_code < 300 or response.status_code >= 500,
            ) from exc
        if not isinstance(data, dict):
            raise OtpDeliveryError(
                "fast2sms_invalid_response",
                delivery_uncertain=200 <= response.status_code < 300 or response.status_code >= 500,
            )
        return response, data

    def validate_request(self, phone_e164: str) -> None:
        self._ensure_configured()
        self._mobile(phone_e164)

    def send(self, phone_e164: str, code: str | None) -> None:
        mobile = self._mobile(phone_e164)
        if code is None:
            raise OtpDeliveryError("fast2sms_missing_code")
        payload = {
            "message_id": settings.FAST2SMS_WHATSAPP_MESSAGE_ID,
            "numbers": mobile,
            "variables_values": code,
        }
        if settings.FAST2SMS_PHONE_NUMBER_ID.strip():
            payload["phone_number_id"] = settings.FAST2SMS_PHONE_NUMBER_ID.strip()
        response, data = self._post(payload)
        if response.status_code != 200 or (data.get("return") is not True and data.get("status") is not True):
            explicit_rejection = data.get("return") is False or data.get("status") is False
            raise OtpDeliveryError(
                self._failure_category(data, response.status_code),
                delivery_uncertain=response.status_code >= 500
                or (200 <= response.status_code < 300 and not explicit_rejection),
                provider_message=f"http={response.status_code} message={data.get('message')!s} errors={data.get('errors')!s}".replace(mobile, "<number>").replace(code, "<code>"),
            )

    def verify(self, phone_e164: str, code: str) -> bool:
        return False


def get_otp_provider() -> OtpProvider:
    provider = settings.OTP_PROVIDER.lower()
    if provider == "aisensy":
        return AiSensyOtpProvider()
    if provider == "fast2sms":
        return Fast2SmsOtpProvider()
    if settings.is_production and not settings.ALLOW_TEST_OTP_IN_PRODUCTION:
        # Defense in depth; Settings already refuses this combination unless explicitly allowed.
        raise HTTPException(status_code=503, detail="Phone verification is not available.")
    return TestOtpProvider()


def _hash_code(phone_e164: str, purpose: str, code: str) -> str:
    msg = f"{phone_e164}:{purpose}:{code}".encode("utf-8")
    return hmac.new(settings.SECRET_KEY.encode("utf-8"), msg, hashlib.sha256).hexdigest()


def _aware(dt: datetime | None) -> datetime | None:
    if dt is not None and dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt


class PhoneOtpService:
    def __init__(self, db: Session, provider: OtpProvider | None = None):
        self.db = db
        self.provider = provider or get_otp_provider()

    def _get(self, phone_e164: str, purpose: str) -> PhoneOtpChallenge | None:
        return (
            self.db.query(PhoneOtpChallenge)
            .filter(PhoneOtpChallenge.phone_e164 == phone_e164, PhoneOtpChallenge.purpose == purpose)
            .with_for_update()
            .first()
        )

    def request(self, phone_e164: str, purpose: str) -> dict:
        if purpose not in PURPOSES:
            raise HTTPException(status_code=422, detail="Unsupported verification purpose.")
        if isinstance(self.provider, Fast2SmsOtpProvider):
            try:
                self.provider.validate_request(phone_e164)
            except OtpDeliveryError as exc:
                logger.error("OTP provider unavailable category=%s phone=%s", exc.category, mask_phone(phone_e164))
                raise HTTPException(
                    status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                    detail="WhatsApp verification is not configured right now.",
                ) from exc
        now = datetime.now(timezone.utc)
        challenge = self._get(phone_e164, purpose)
        is_new = challenge is None
        cooldown_seconds = max(60, settings.PHONE_OTP_RESEND_COOLDOWN_SECONDS)
        previous_state = None
        if challenge is not None:
            previous_state = {
                field: getattr(challenge, field)
                for field in (
                    "code_hash",
                    "expires_at",
                    "last_sent_at",
                    "send_window_started_at",
                    "send_count",
                    "attempts",
                    "consumed_at",
                )
            }

        if challenge:
            last_sent = _aware(challenge.last_sent_at) or now
            wait = cooldown_seconds - (now - last_sent).total_seconds()
            if wait > 0:
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=f"Please wait {int(wait) + 1} seconds before requesting a new code.",
                    headers={"Retry-After": str(int(wait) + 1)},
                )
            window_start = _aware(challenge.send_window_started_at) or now
            if (now - window_start).total_seconds() >= 3600:
                challenge.send_window_started_at = now
                challenge.send_count = 0
            if challenge.send_count >= settings.PHONE_OTP_MAX_SENDS_PER_HOUR:
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Too many codes requested for this number. Try again later.",
                )
        else:
            challenge = PhoneOtpChallenge(
                phone_e164=phone_e164,
                purpose=purpose,
                send_window_started_at=now,
                send_count=0,
                last_sent_at=now,
                expires_at=now,
            )
            self.db.add(challenge)

        code = self.provider.generate_code()
        challenge.code_hash = _hash_code(phone_e164, purpose, code) if code is not None else None
        challenge.expires_at = now + timedelta(minutes=settings.PHONE_OTP_EXPIRE_MINUTES)
        challenge.last_sent_at = now
        challenge.send_count = (challenge.send_count or 0) + 1
        challenge.attempts = 0
        challenge.consumed_at = None
        try:
            self.db.flush()
        except IntegrityError as exc:
            self.db.rollback()
            if is_new:
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="A code was just requested for this number. Please wait before trying again.",
                ) from exc
            raise
        # Persist the cooldown before the billable request so a timeout or client retry
        # cannot immediately trigger a duplicate OTP send.
        self.db.commit()

        try:
            self.provider.send(phone_e164, code)
        except OtpDeliveryError as exc:
            logger.error(
                "OTP delivery failed category=%s phone=%s provider=%s",
                exc.category, mask_phone(phone_e164), exc.provider_message or "-",
            )
            if not exc.delivery_uncertain:
                if previous_state is None:
                    self.db.delete(challenge)
                else:
                    for field, value in previous_state.items():
                        setattr(challenge, field, value)
                self.db.commit()
                detail = "We couldn't send the WhatsApp code right now. Please try again shortly."
                headers = None
            else:
                detail = (
                    "We couldn't confirm whether the code was sent. "
                    f"Please wait {cooldown_seconds} seconds before trying again."
                )
                headers = {"Retry-After": str(cooldown_seconds)}
            message_log.record(self.db, "whatsapp", self.provider.name, "code",
                               "unconfirmed" if exc.delivery_uncertain else "failed", exc.category)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=detail,
                headers=headers,
            ) from exc
        logger.info(
            "OTP delivery accepted provider=%s phone=%s sends_this_hour=%s",
            self.provider.name,
            mask_phone(phone_e164),
            challenge.send_count,
        )
        if self.provider.name != "test":
            message_log.record(self.db, "whatsapp", self.provider.name, "code", "sent")
        return {
            "expires_in": settings.PHONE_OTP_EXPIRE_MINUTES * 60,
            "resend_in": max(60, settings.PHONE_OTP_RESEND_COOLDOWN_SECONDS),
            "channel": "whatsapp",
            "test_mode": self.provider.name == "test",
        }

    def verify(self, phone_e164: str, purpose: str, code: str, consume: bool = True) -> PhoneOtpChallenge:
        """Raises HTTPException unless `code` is the current, unexpired, unused code."""
        if isinstance(self.provider, Fast2SmsOtpProvider):
            try:
                self.provider.validate_request(phone_e164)
            except OtpDeliveryError as exc:
                logger.error("OTP provider unavailable category=%s phone=%s", exc.category, mask_phone(phone_e164))
                raise HTTPException(
                    status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                    detail="WhatsApp verification is not configured right now.",
                ) from exc
        challenge = self._get(phone_e164, purpose)
        generic = HTTPException(status_code=400, detail="Incorrect or expired code.")
        if (
            not challenge
            or challenge.consumed_at is not None
            or (not challenge.code_hash and not self.provider.verify_remotely)
        ):
            raise generic
        exp = _aware(challenge.expires_at)
        if exp is None or datetime.now(timezone.utc) > exp:
            raise HTTPException(status_code=400, detail="This code has expired. Request a new one.")
        if challenge.attempts >= settings.PHONE_OTP_MAX_ATTEMPTS:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many incorrect attempts. Request a new code.",
            )
        clean = "".join(ch for ch in (code or "") if ch.isdigit())
        if len(clean) != 6:
            challenge.attempts += 1
            self.db.commit()
            raise HTTPException(status_code=400, detail="Incorrect code. Please check and try again.")
        if self.provider.verify_remotely:
            try:
                verified = self.provider.verify(phone_e164, clean)
            except OtpDeliveryError as exc:
                logger.error("OTP verification failed category=%s phone=%s", exc.category, mask_phone(phone_e164))
                raise HTTPException(
                    status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                    detail="We couldn't verify the WhatsApp code right now. Please try again shortly.",
                ) from exc
            if not verified:
                challenge.attempts += 1
                self.db.commit()
                raise HTTPException(status_code=400, detail="Incorrect code. Please check and try again.")
        elif challenge.code_hash is None or not hmac.compare_digest(
            challenge.code_hash, _hash_code(phone_e164, purpose, clean)
        ):
            challenge.attempts += 1
            self.db.commit()
            raise HTTPException(status_code=400, detail="Incorrect code. Please check and try again.")
        if consume:
            challenge.consumed_at = datetime.now(timezone.utc)
            challenge.code_hash = None
            self.db.commit()
        return challenge


def _hash_email_code(email: str, purpose: str, code: str) -> str:
    msg = f"{email.lower().strip()}:{purpose}:{code}".encode("utf-8")
    return hmac.new(settings.SECRET_KEY.encode("utf-8"), msg, hashlib.sha256).hexdigest()


class EmailOtpService:
    def __init__(self, db: Session):
        self.db = db

    def _get(self, email: str, purpose: str) -> EmailOtpChallenge | None:
        return (
            self.db.query(EmailOtpChallenge)
            .filter(EmailOtpChallenge.email == email.lower().strip(), EmailOtpChallenge.purpose == purpose)
            .first()
        )

    @property
    def is_test_mode(self) -> bool:
        # Only mobile (WhatsApp) uses OTP_PROVIDER="test". Email OTP is production-ready.
        # We only return test mode during automated test suite runs (ENVIRONMENT="test").
        return settings.ENVIRONMENT.lower() == "test"

    def request(self, email: str, purpose: str = PURPOSE_AUTH) -> dict:
        normalized_email = email.lower().strip()
        now = datetime.now(timezone.utc)
        challenge = self._get(normalized_email, purpose)

        if challenge:
            last_sent = _aware(challenge.last_sent_at) or now
            wait = settings.OTP_RESEND_COOLDOWN_SECONDS - (now - last_sent).total_seconds()
            if wait > 0 and challenge.consumed_at is None:
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=f"Please wait {int(wait) + 1} seconds before requesting a new email code.",
                    headers={"Retry-After": str(int(wait) + 1)},
                )
            window_start = _aware(challenge.send_window_started_at) or now
            if (now - window_start).total_seconds() >= 3600:
                challenge.send_window_started_at = now
                challenge.send_count = 0
            if challenge.send_count >= 5:
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Too many email codes requested. Try again later.",
                )
        else:
            challenge = EmailOtpChallenge(
                email=normalized_email,
                purpose=purpose,
                send_window_started_at=now,
                send_count=0,
                last_sent_at=now,
                expires_at=now,
            )
            self.db.add(challenge)

        test_mode = self.is_test_mode
        code = settings.OTP_TEST_CODE if test_mode else f"{secrets.randbelow(900_000) + 100_000:06d}"
        challenge.code_hash = _hash_email_code(normalized_email, purpose, code)
        challenge.expires_at = now + timedelta(minutes=settings.OTP_EXPIRE_MINUTES)
        challenge.last_sent_at = now
        challenge.send_count = (challenge.send_count or 0) + 1
        challenge.attempts = 0
        challenge.consumed_at = None
        self.db.flush()

        from app.core.email import _smtp_configured, send_registration_otp
        try:
            send_registration_otp(normalized_email, code)
        except HTTPException:
            self.db.rollback()
            message_log.record_email(self.db, "code", False if _smtp_configured() else None)
            raise
        except Exception as exc:
            self.db.rollback()
            logger.error("Email OTP delivery failed for %s: %s", normalized_email, exc)
            message_log.record_email(self.db, "code", False)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="We couldn't send the email verification code right now. Please try again shortly.",
            )
        self.db.commit()
        message_log.record_email(self.db, "code", True if _smtp_configured() else None)
        return {
            "expires_in": settings.OTP_EXPIRE_MINUTES * 60,
            "resend_in": settings.OTP_RESEND_COOLDOWN_SECONDS,
            "channel": "email",
            "test_mode": test_mode,
        }

    def verify(self, email: str, purpose: str, code: str, consume: bool = True) -> EmailOtpChallenge:
        normalized_email = email.lower().strip()
        challenge = self._get(normalized_email, purpose)
        generic = HTTPException(status_code=400, detail="Incorrect or expired email verification code.")
        if not challenge or challenge.consumed_at is not None or not challenge.code_hash:
            raise generic
        exp = _aware(challenge.expires_at)
        if exp is None or datetime.now(timezone.utc) > exp:
            raise HTTPException(status_code=400, detail="This email verification code has expired. Request a new one.")
        if challenge.attempts >= 5:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many incorrect email code attempts. Request a new code.",
            )
        clean = "".join(ch for ch in (code or "") if ch.isdigit())
        if len(clean) != 6 or not hmac.compare_digest(challenge.code_hash, _hash_email_code(normalized_email, purpose, clean)):
            challenge.attempts += 1
            self.db.commit()
            raise HTTPException(status_code=400, detail="Incorrect email verification code. Please check and try again.")
        if consume:
            challenge.consumed_at = datetime.now(timezone.utc)
            challenge.code_hash = None
            self.db.commit()
        return challenge
