"""What Repsi itself sends and who visits repsi.app, counted without saying who. Platform-wide, not tenant-owned."""
from sqlalchemy import Boolean, Column, DateTime, Float, Index, String

from app.core.database import Base
from app.models.base import TimestampMixin, generate_uuid


class MessageLog(Base, TimestampMixin):
    """One row per sign-in code or account email handed to a provider. Never the phone, address, code or text.
    Gym messages (NotificationDelivery) and super admin campaigns (PlatformCampaignRecipient) keep their own rows."""

    __tablename__ = "message_logs"
    __table_args__ = (Index("ix_message_logs_created_channel", "created_at", "channel"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    channel = Column(String(20), nullable=False)  # whatsapp | email
    provider = Column(String(30), nullable=False)  # fast2sms | aisensy | smtp
    purpose = Column(String(30), nullable=False)  # code | invitation | welcome | password_reset | reminder | alert
    status = Column(String(20), nullable=False)  # sent | failed | unconfirmed (the provider never answered)
    error = Column(String(60), nullable=True)  # our own category, e.g. fast2sms_insufficient_balance


class WalletReading(Base, TimestampMixin):
    """A prepaid balance each time it changed. `checked_at` moves on while it stays the same."""

    __tablename__ = "wallet_readings"
    __table_args__ = (Index("ix_wallet_readings_provider_created", "provider", "created_at"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    provider = Column(String(30), nullable=False, default="fast2sms")
    balance_inr = Column(Float, nullable=False)
    checked_at = Column(DateTime, nullable=False)


class SiteEvent(Base, TimestampMixin):
    """A page opened or a button pressed on repsi.app. No cookie and no network address."""

    __tablename__ = "site_events"
    __table_args__ = (
        Index("ix_site_events_created_kind", "created_at", "kind"),
        Index("ix_site_events_visitor", "visitor"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    kind = Column(String(10), nullable=False)  # view | click
    path = Column(String(200), nullable=False)
    name = Column(String(30), nullable=True)  # the button, for a click
    source = Column(String(80), nullable=True)  # where the visit came from; empty for the next pages of a visit
    device = Column(String(10), nullable=False, default="computer")  # phone | computer
    # Tells two visitors apart today only: it changes every day and is erased the day after.
    visitor = Column(String(32), nullable=True)
    is_first = Column(Boolean, nullable=False, default=False)  # this visitor's first visit, or press of this button, today
