from pathlib import Path
from typing import Annotated, Any

from pydantic import field_validator, model_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict

_CURRENT_DIR = Path(__file__).resolve().parent
_API_ENV = _CURRENT_DIR.parent.parent / ".env"
_REPO_ENV = _CURRENT_DIR.parent.parent.parent.parent / ".env"
_ENV_FILES = [str(_REPO_ENV), str(_API_ENV), ".env"]


class Settings(BaseSettings):
    PROJECT_NAME: str = "REPSI API"
    VERSION: str = "0.1.0"
    API_V1_STR: str = "/api/v1"

    # Environment
    ENVIRONMENT: str = "development"
    DEBUG: bool = True

    # Security
    SECRET_KEY: str = "repsi-super-secret-key-change-in-production-min-32-chars-long"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60 * 24 * 7  # 7 days
    FRONTEND_URL: str = "http://localhost:3000"

    SMTP_HOST: str = "smtp.gmail.com"
    SMTP_PORT: int = 587
    SMTP_USER: str = ""
    SMTP_PASSWORD: str = ""
    EMAIL_FROM: str = ""
    OTP_EXPIRE_MINUTES: int = 10
    OTP_RESEND_COOLDOWN_SECONDS: int = 60

    # Phone (WhatsApp) OTP
    # "test" sends nothing; "aisensy" and "fast2sms" deliver WhatsApp OTPs.
    # "test" is refused when ENVIRONMENT=production (see validator below).
    OTP_PROVIDER: str = "test"
    OTP_TEST_CODE: str = "123456"
    ALLOW_TEST_OTP_IN_PRODUCTION: bool = False
    PHONE_OTP_EXPIRE_MINUTES: int = 5
    PHONE_OTP_RESEND_COOLDOWN_SECONDS: int = 60
    PHONE_OTP_MAX_SENDS_PER_HOUR: int = 5
    PHONE_OTP_MAX_ATTEMPTS: int = 5

    # Fast2SMS WhatsApp template API (server-side only).
    FAST2SMS_API_KEY: str = ""
    FAST2SMS_WHATSAPP_MESSAGE_ID: str = "48862"
    FAST2SMS_PHONE_NUMBER_ID: str = ""
    FAST2SMS_TIMEOUT_SECONDS: float = 15.0

    # AiSensy WhatsApp delivery (server-side only; never exposed to the frontend)
    AISENSY_API_URL: str = "https://backend.aisensy.com/campaign/t1/api/v2"
    AISENSY_API_KEY: str = ""
    AISENSY_CAMPAIGN_NAME: str = ""
    AISENSY_SOURCE: str = "repsi-auth"
    AISENSY_TIMEOUT_SECONDS: float = 10.0
    # Platform AiSensy API campaign (approved template without variables) used for the
    # "due tomorrow" reminder and the gym's manual "Remind" button when the gym has not linked
    # its own WhatsApp template. Empty turns the fallback off.
    WHATSAPP_DUE_REMINDER_CAMPAIGN: str = "remainder_before_due"

    # Google OAuth: tokens are only accepted when issued to this client ID
    GOOGLE_CLIENT_ID: str = ""
    # Comma-separated extra OAuth client IDs (Android / iOS apps) whose tokens are also accepted.
    # A mobile app's Google access token is issued to its own platform client, not the web one.
    GOOGLE_MOBILE_CLIENT_IDS: str = ""

    @property
    def google_allowed_client_ids(self) -> set[str]:
        ids = {self.GOOGLE_CLIENT_ID.strip(), *(i.strip() for i in self.GOOGLE_MOBILE_CLIENT_IDS.split(","))}
        return {i for i in ids if i}

    PASSWORD_RESET_EXPIRE_MINUTES: int = 30
    # Legacy owner sign-up without email verification (POST /auth/register). Off in production
    # unless explicitly enabled; the verified sign-up flows replace it.
    LEGACY_REGISTRATION_ENABLED: bool | None = None
    # Server-side sessions: refresh tokens are opaque, stored hashed, and rotate on every use.
    REFRESH_TOKEN_EXPIRE_DAYS: int = 30
    # Days after a missed SaaS renewal before paid features lock (per-gym override on the subscription).
    BILLING_GRACE_DAYS: int = 3
    # Centralised SaaS billing (saas_* tables, /pay checkout). Off until the owner approves rollout.
    SAAS_BILLING_ENABLED: bool = False
    # Public base URL of this API (for Cashfree notify_url), e.g. https://api.repsi.app. Empty = use the
    # webhook URL configured in the Cashfree dashboard instead.
    SAAS_PUBLIC_API_URL: str = ""
    # Where the central checkout lives; return URLs and app handoff links point here.
    SAAS_CHECKOUT_URL: str = "http://localhost:3000/pay"
    SAAS_ORDER_TTL_MINUTES: int = 30
    SAAS_GRACE_DAYS: int = 7
    SAAS_TRIAL_DAYS: int = 14
    SAAS_HANDOFF_TTL_SECONDS: int = 300
    # Stuck/failed payment alerts (email). Empty = log only.
    SAAS_ALERT_EMAIL: str = ""
    CASHFREE_API_VERSION: str = "2026-01-01"
    # Use the X-Forwarded-For hop added by our own reverse proxy as the client IP (rate limits, audit).
    TRUST_FORWARDED_FOR: bool = False
    # Only for local end-to-end test stacks; refused when ENVIRONMENT=production.
    RATE_LIMITS_ENABLED: bool = True

    # Packaged food by barcode (public database, no key). Its operators ask apps to name themselves and
    # give a contact here, e.g. "MyApp/1.0 (help@example.com)".
    OPEN_FOOD_FACTS_URL: str = "https://world.openfoodfacts.org"
    OPEN_FOOD_FACTS_USER_AGENT: str = "FoodDiary/1.0"

    # Private file storage: "local" (app/api/private_storage) or "s3" (any S3-compatible bucket; needs boto3)
    STORAGE_BACKEND: str = "local"
    STORAGE_S3_BUCKET: str = ""
    STORAGE_S3_PREFIX: str = "repsi"
    STORAGE_S3_REGION: str = ""
    STORAGE_S3_ENDPOINT_URL: str = ""
    STORAGE_S3_ACCESS_KEY_ID: str = ""
    STORAGE_S3_SECRET_ACCESS_KEY: str = ""
    MEMBER_DOCUMENT_MAX_BYTES: int = 10 * 1024 * 1024
    # Public images (gym logos, profile photos) go to Cloudinary when configured, otherwise to the
    # storage backend above. Private files (documents, receipts, payment QR) never go to Cloudinary.
    # Either CLOUDINARY_URL=cloudinary://<api_key>:<api_secret>@<cloud_name> or the three parts.
    CLOUDINARY_URL: str = ""
    CLOUDINARY_CLOUD_NAME: str = ""
    CLOUDINARY_API_KEY: str = ""
    CLOUDINARY_API_SECRET: str = ""
    CLOUDINARY_FOLDER: str = "repsi"
    CLOUDINARY_TIMEOUT_SECONDS: float = 20.0
    AVATAR_MAX_BYTES: int = 5 * 1024 * 1024
    # Sales demo account (scripts/seed_demo.py). The password lives only in .env; empty disables seeding.
    DEMO_ACCOUNT_EMAIL: str = "demo@repsi.app"
    DEMO_ACCOUNT_PASSWORD: str = ""
    DEMO_WORKSPACE_SLUG: str = "repsi-demo"

    # SMS for essential alerts: "none", "msg91" (India, DLT template ids) or "twilio"
    SMS_PROVIDER: str = "none"
    SMS_TIMEOUT_SECONDS: float = 10.0
    MSG91_AUTH_KEY: str = ""
    MSG91_SENDER_ID: str = ""
    TWILIO_ACCOUNT_SID: str = ""
    TWILIO_AUTH_TOKEN: str = ""
    TWILIO_FROM_NUMBER: str = ""

    # Push notifications through Firebase Cloud Messaging HTTP v1 (service-account JSON file path)
    # Platform super admin bootstrapped at startup (set both in the server env file, never in git).
    # Creates the account if missing (with this password) or promotes an existing one.
    SUPERADMIN_EMAIL: str = ""
    SUPERADMIN_PASSWORD: str = ""
    FCM_PROJECT_ID: str = ""
    FCM_SERVICE_ACCOUNT_FILE: str = ""

    # Error monitoring (Sentry). Needs the optional sentry-sdk package and a DSN; off otherwise.
    SENTRY_DSN: str = ""
    SENTRY_TRACES_SAMPLE_RATE: float = 0.0

    # In-process scheduler for reminders, expiries, auto-checkout and queued messages. Enable it on
    # exactly one API process, or leave it off and run `python -m scripts.run_jobs` from cron.
    SCHEDULER_ENABLED: bool = False
    SCHEDULER_TICK_SECONDS: int = 60

    # Membership lifecycle defaults (used when a workspace has no override)
    DEFAULT_TIMEZONE: str = "Asia/Kolkata"
    MEMBERSHIP_MAX_FREEZE_DAYS: int = 90
    MEMBERSHIP_MAX_EXTENSION_DAYS: int = 365

    # Signed member QR passes (staff scan); short TTL limits screenshot reuse, jti blocks replay
    MEMBER_PASS_TTL_SECONDS: int = 60
    # Invalid scans allowed per staff user per minute before rate limiting
    ATTENDANCE_INVALID_SCAN_LIMIT: int = 10

    # Database
    DATABASE_URL: str = "sqlite:///./repsi.db"
    # Per process. Production runs 2 API workers + the job worker against a managed Postgres with
    # few connection slots (Aiven: ~20 usable). 10+20 per process exhausted it and random requests
    # (OTP, login, nutrition) failed with "remaining connection slots are reserved". Keep
    # (workers + 1) * (pool + overflow) under the plan's limit.
    DATABASE_POOL_SIZE: int = 3
    DATABASE_MAX_OVERFLOW: int = 2
    DATABASE_POOL_TIMEOUT: int = 15  # seconds a request waits for a free pooled connection

    # In-process TTL cache (entitlements, platform overview). Per worker; see app/core/cache.py.
    CACHE_ENABLED: bool = True
    ENTITLEMENT_CACHE_SECONDS: float = 30.0
    PLATFORM_OVERVIEW_CACHE_SECONDS: float = 60.0
    # Slow-request warning threshold for the request log
    SLOW_REQUEST_MS: int = 1000
    # AI (Google Gemini, free tier by default). Without GEMINI_API_KEY every AI feature still works
    # with deterministic answers and reports ai=false; nothing is faked. See app/services/ai_core.py.
    AI_ENABLED: bool = True
    GEMINI_API_KEY: str = ""
    GEMINI_API_URL: str = "https://generativelanguage.googleapis.com/v1beta"
    GEMINI_MODEL: str = "gemini-3.5-flash-lite"
    GEMINI_FALLBACK_MODEL: str = "gemini-3.1-flash-lite"
    GEMINI_TIMEOUT_SECONDS: float = 20.0
    # Free fallback providers (OpenAI-compatible), tried in this order when Gemini fails (402 billing,
    # 429 quota, outage) or has no key. Each needs only its key; leave a key empty to skip it.
    #   Groq: console.groq.com (free tier)   OpenRouter: openrouter.ai, ":free" models
    #   Cerebras: cloud.cerebras.ai (free tier)   Mistral: console.mistral.ai (free "Experiment" plan)
    GROQ_API_KEY: str = ""
    GROQ_MODEL: str = "llama-3.3-70b-versatile"
    GROQ_VISION_MODEL: str = "meta-llama/llama-4-scout-17b-16e-instruct"
    OPENROUTER_API_KEY: str = ""
    OPENROUTER_MODEL: str = "meta-llama/llama-3.3-70b-instruct:free"
    OPENROUTER_VISION_MODEL: str = "google/gemma-3-27b-it:free"
    CEREBRAS_API_KEY: str = ""
    CEREBRAS_MODEL: str = "llama-3.3-70b"
    MISTRAL_API_KEY: str = ""
    MISTRAL_MODEL: str = "mistral-small-latest"
    MISTRAL_VISION_MODEL: str = "pixtral-12b-2409"
    # Platform-wide Gemini calls (keep under the key's free-tier requests/day and requests/minute)
    AI_GLOBAL_DAILY_CALLS: int = 800
    AI_GLOBAL_CALLS_PER_MINUTE: int = 10
    # Per-person daily and monthly Gemini calls (cache/knowledge-base answers are free and unlimited)
    AI_MEMBER_DAILY_CALLS: int = 5
    AI_STAFF_DAILY_CALLS: int = 20
    AI_MEMBER_MONTHLY_CALLS: int = 80
    AI_STAFF_MONTHLY_CALLS: int = 300
    # Free monthly AI credits per member / independent user, by feature group. Cached and
    # knowledge-base answers, and a person's own connected key, use no credits. Super admins can
    # override these (and the budget) in Super admin > AI without a redeploy.
    AI_FREE_MONTHLY_CREDITS: dict[str, int] = {
        "workout": 2, "meal_plan": 2, "chat": 10, "progress_report": 4, "food_photo": 20,
    }
    # Spend cap for REPSI's shared AI per calendar month, estimated from token counts.
    AI_MONTHLY_BUDGET_INR: float = 500.0
    # US dollars per million tokens, [input, output], before tax. From https://ai.google.dev/gemini-api/docs/pricing
    # on 1 January 2027; change them when GEMINI_MODEL or Google's prices change. Thinking counts as output.
    AI_MODEL_PRICES: dict[str, tuple[float, float]] = {
        "gemini-3.5-flash-lite": (0.30, 2.50),
        "gemini-3.1-flash-lite": (0.25, 1.50),
    }
    # For a Gemini model that isn't in the list above.
    AI_INPUT_USD_PER_MILLION: float = 0.30
    AI_OUTPUT_USD_PER_MILLION: float = 2.50
    AI_USD_TO_INR: float = 94.0

    # Hard cap on request bodies (largest upload is a 10 MB payment proof)
    MAX_REQUEST_BYTES: int = 12 * 1024 * 1024

    # Cashfree Payment Gateway
    CASHFREE_APP_ID: str = ""
    CASHFREE_SECRET_KEY: str = ""
    CASHFREE_ENV: str = "TEST"

    # Instagram and Facebook lead ads (a Meta app with the Webhooks and Facebook Login products). Empty = gyms can
    # still upload a leads file. Setup: docs/INSTAGRAM_LEADS.md
    META_APP_ID: str = ""
    META_APP_SECRET: str = ""
    META_WEBHOOK_VERIFY_TOKEN: str = ""
    META_GRAPH_VERSION: str = "v27.0"
    META_REDIRECT_URL: str = "https://api.repsi.app/api/v1/integrations/meta/callback"

    # CORS
    # NoDecode lets the validator below accept comma-separated values as well as JSON lists;
    # without it pydantic-settings insists on JSON and refuses to start on a plain comma list.
    BACKEND_CORS_ORIGINS: Annotated[list[str], NoDecode] = [
        "http://localhost:3000",
        "http://localhost:3001",
        "http://localhost:3002",
        "http://localhost:8000",
        "http://127.0.0.1:3000",
        "http://127.0.0.1:8000",
        "https://repsi.app",
        "https://www.repsi.app",
        "https://repsi.vercel.app",
    ]

    @field_validator("SMTP_PORT", mode="before")
    @classmethod
    def assemble_smtp_port(cls, v: Any) -> int:
        if v is None or v == "":
            return 587
        return int(v)

    @field_validator("DATABASE_URL", mode="before")
    @classmethod
    def assemble_database_url(cls, v: Any) -> str:
        if isinstance(v, str):
            v_str = v.strip()
            if v_str.startswith("postgres://"):
                return v_str.replace("postgres://", "postgresql://", 1)
            return v_str
        return str(v) if v is not None else "sqlite:///./repsi.db"

    @field_validator("BACKEND_CORS_ORIGINS", mode="before")
    @classmethod
    def assemble_cors_origins(cls, v: str | list[str]) -> list[str]:
        if isinstance(v, str):
            if not v.strip():
                return []
            if v.startswith("[") and v.endswith("]"):
                import json
                try:
                    parsed = json.loads(v)
                    if isinstance(parsed, list):
                        return [str(i).strip() for i in parsed]
                except Exception:
                    pass
            return [i.strip() for i in v.split(",") if i.strip()]
        elif isinstance(v, list):
            return [str(i).strip() for i in v]
        raise ValueError(v)

    @model_validator(mode="after")
    def validate_production_settings(self) -> "Settings":
        if self.ENVIRONMENT.lower() == "production":
            if not self.RATE_LIMITS_ENABLED:
                raise ValueError("RATE_LIMITS_ENABLED cannot be turned off in production!")
            if self.SECRET_KEY == "repsi-super-secret-key-change-in-production-min-32-chars-long":
                raise ValueError("SECRET_KEY must be changed from the default value in production!")
            if len(self.SECRET_KEY) < 32:
                raise ValueError("SECRET_KEY must be at least 32 characters in production!")
            if self.OTP_PROVIDER.lower() == "test" and not self.ALLOW_TEST_OTP_IN_PRODUCTION:
                raise ValueError(
                    "OTP_PROVIDER=test (fixed OTP) is not allowed in production! "
                    "Set OTP_PROVIDER=fast2sms or set ALLOW_TEST_OTP_IN_PRODUCTION=true if intentionally testing in production."
                )
            if self.OTP_PROVIDER.lower() == "fast2sms" and (
                not self.FAST2SMS_API_KEY.strip() or not self.FAST2SMS_WHATSAPP_MESSAGE_ID.strip()
            ):
                raise ValueError(
                    "FAST2SMS_API_KEY and FAST2SMS_WHATSAPP_MESSAGE_ID are required when OTP_PROVIDER=fast2sms."
                )
        if self.OTP_PROVIDER.lower() not in {"test", "aisensy", "fast2sms"}:
            raise ValueError("OTP_PROVIDER must be 'test', 'aisensy', or 'fast2sms'.")
        return self

    @property
    def is_production(self) -> bool:
        return self.ENVIRONMENT.lower() == "production"

    model_config = SettingsConfigDict(
        env_file=_ENV_FILES,
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore",
    )


settings = Settings()
