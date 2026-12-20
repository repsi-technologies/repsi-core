"""Instagram and Facebook lead ads: connected Pages, a short-lived connect flow, and one row per lead received."""
from datetime import datetime, timezone

from sqlalchemy import Column, DateTime, Index, Integer, String, Text, UniqueConstraint

from app.core.database import Base
from app.models.base import TenantMixin, TimestampMixin, generate_uuid


def _now() -> datetime:
    return datetime.now(timezone.utc)


class MetaLeadPage(Base, TimestampMixin, TenantMixin):
    """A Facebook Page (with its Instagram account) whose ad leads go into this gym's CRM."""
    __tablename__ = "meta_lead_pages"
    __table_args__ = (UniqueConstraint("workspace_id", "page_id", name="uq_meta_lead_page"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    page_id = Column(String(64), nullable=False, index=True)
    page_name = Column(String(255), nullable=False)
    instagram_username = Column(String(100), nullable=True)
    access_token_encrypted = Column(Text, nullable=False)  # never returned by the API
    status = Column(String(20), nullable=False, default="active")  # active | reconnect
    connected_by_id = Column(String(64), nullable=True)
    last_lead_at = Column(DateTime, nullable=True)


class MetaConnectSession(Base, TenantMixin):
    """One attempt to connect. Both secrets are stored hashed and work once, for 15 minutes."""
    __tablename__ = "meta_connect_sessions"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), nullable=False)
    state_hash = Column(String(64), nullable=True, unique=True)
    confirm_hash = Column(String(64), nullable=True, unique=True)
    pages_encrypted = Column(Text, nullable=True)
    expires_at = Column(DateTime, nullable=False)
    created_at = Column(DateTime, default=_now, nullable=False)


class MetaLeadRecord(Base, TimestampMixin, TenantMixin):
    """A lead Meta told us about. Unique per gym, so a repeated webhook or import never adds a lead twice."""
    __tablename__ = "meta_lead_records"
    __table_args__ = (
        UniqueConstraint("workspace_id", "external_id", name="uq_meta_lead_record"),
        Index("ix_meta_lead_records_due", "status", "next_attempt_at"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    external_id = Column(String(64), nullable=False)
    page_id = Column(String(64), nullable=True)
    status = Column(String(20), nullable=False, default="pending")  # pending | done | failed
    attempts = Column(Integer, nullable=False, default=0)
    next_attempt_at = Column(DateTime, default=_now, nullable=False)
    lead_id = Column(String(64), nullable=True)
