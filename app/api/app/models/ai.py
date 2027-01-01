"""
AI usage accounting and response cache.

Every AI request writes one AiUsageLog row (no prompt or answer text, only counts), so quotas,
per-feature cost and cache-hit rates come from real data. Only rows with status `ok` or `error`
were actual Gemini calls and count against quotas; `kb`, `cached`, `rules` and `fallback` answers
cost nothing.
"""
from sqlalchemy import Boolean, Column, DateTime, ForeignKey, Index, Integer, String, Text

from app.core.database import Base
from app.models.base import TimestampMixin, generate_uuid

# Statuses that spent a model call.
BILLABLE_STATUSES = ("ok", "error", "invalid_output", "blocked")
# Statuses whose tokens REPSI pays for. `retried` is an answer we threw away before asking the next model:
# it costs money but doesn't use up anyone's allowance a second time.
COST_STATUSES = BILLABLE_STATUSES + ("retried",)


class AiUsageLog(Base, TimestampMixin):
    __tablename__ = "ai_usage_logs"
    __table_args__ = (
        Index("ix_ai_usage_ws_created", "workspace_id", "created_at"),
        Index("ix_ai_usage_user_created", "user_id", "created_at"),
        Index("ix_ai_usage_created_status", "created_at", "status"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    workspace_id = Column(String(64), nullable=True)
    user_id = Column(String(64), nullable=True)
    feature = Column(String(40), nullable=False)  # assistant | support | insights | report | workout
    # ok | cached | kb | rules | fallback | invalid_output | error | quota | disabled | blocked
    # | retried | age_unknown | age_minor
    status = Column(String(20), nullable=False)
    model = Column(String(60), nullable=True)
    input_tokens = Column(Integer, nullable=False, default=0)
    output_tokens = Column(Integer, nullable=False, default=0)
    latency_ms = Column(Integer, nullable=True)
    error = Column(String(200), nullable=True)


class AiResponseCache(Base, TimestampMixin):
    __tablename__ = "ai_response_cache"
    __table_args__ = (Index("ix_ai_cache_expires", "expires_at"),)

    # sha256 of feature + scope + normalised inputs; workspace-scoped features include the workspace id.
    key = Column(String(64), primary_key=True)
    feature = Column(String(40), nullable=False)
    workspace_id = Column(String(64), nullable=True, index=True)
    payload = Column(Text, nullable=False)  # validated JSON answer
    model = Column(String(60), nullable=True)
    expires_at = Column(DateTime, nullable=False)


class UserAiConnection(Base, TimestampMixin):
    """A person's own AI provider ("bring your own key"), used instead of REPSI's shared Gemini.

    The key is encrypted at rest (see app.services.ai_connection) and never returned by the API;
    only its last four characters are shown back. One row per user; deleted with the account.
    """

    __tablename__ = "user_ai_connections"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True, index=True)
    provider = Column(String(24), nullable=False, default="gemini")  # gemini | openai_compatible
    base_url = Column(String(300), nullable=True)  # openai_compatible only, e.g. https://api.groq.com/openai/v1
    model = Column(String(120), nullable=False)
    api_key_encrypted = Column(Text, nullable=False)
    key_hint = Column(String(8), nullable=False, default="")
    is_enabled = Column(Boolean, nullable=False, default=True)
    last_tested_at = Column(DateTime, nullable=True)
    last_test_ok = Column(Boolean, nullable=True)


class AiPlatformSetting(Base, TimestampMixin):
    """Super-admin overrides for AI limits (one row per key, JSON value). The env settings are the defaults."""

    __tablename__ = "ai_platform_settings"

    key = Column(String(60), primary_key=True)  # free_monthly_credits | monthly_budget_inr
    value = Column(Text, nullable=False)


class AiAnswerReport(Base, TimestampMixin):
    """An AI answer someone flagged as wrong, unsafe or offensive, for the REPSI team to review.

    The answer is stored because the person chose to send it. Only super admins read these (never the
    person's gym), and they are erased with the account.
    """

    __tablename__ = "ai_answer_reports"
    __table_args__ = (
        Index("ix_ai_answer_reports_status_created", "status", "created_at"),
        Index("ix_ai_answer_reports_user_created", "user_id", "created_at"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    workspace_id = Column(String(64), nullable=True)  # null in personal mode
    feature = Column(String(30), nullable=False)
    reason = Column(String(20), nullable=False)
    details = Column(Text, nullable=True)
    answer = Column(Text, nullable=False)
    status = Column(String(20), nullable=False, default="open")  # open | reviewed
    note = Column(Text, nullable=True)
    reviewed_by_user_id = Column(String(64), nullable=True)
    reviewed_at = Column(DateTime, nullable=True)
