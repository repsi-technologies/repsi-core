"""Gym events (challenges, open days, workshops) and who is coming."""
from sqlalchemy import Column, DateTime, ForeignKey, Index, Integer, String, Text, UniqueConstraint

from app.core.database import Base
from app.models.base import TenantMixin, TimestampMixin, generate_uuid


class GymEvent(Base, TimestampMixin, TenantMixin):
    __tablename__ = "gym_events"
    __table_args__ = (Index("ix_gym_events_ws_starts", "workspace_id", "starts_at"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    title = Column(String(150), nullable=False)
    description = Column(Text, nullable=True)
    location = Column(String(200), nullable=True)
    starts_at = Column(DateTime(timezone=True), nullable=False)
    ends_at = Column(DateTime(timezone=True), nullable=True)
    capacity = Column(Integer, nullable=True)  # NULL = no limit
    status = Column(String(20), default="scheduled", nullable=False)  # scheduled | cancelled
    created_by = Column(String(64), nullable=True)


class GymEventRsvp(Base, TimestampMixin, TenantMixin):
    __tablename__ = "gym_event_rsvps"
    __table_args__ = (UniqueConstraint("event_id", "member_id", name="uq_gym_event_rsvp_member"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    event_id = Column(String(64), ForeignKey("gym_events.id", ondelete="CASCADE"), nullable=False, index=True)
    member_id = Column(String(64), ForeignKey("members.id", ondelete="CASCADE"), nullable=False, index=True)
    status = Column(String(20), default="going", nullable=False)  # going | cancelled
