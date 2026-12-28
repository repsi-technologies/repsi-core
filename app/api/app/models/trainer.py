import enum
from datetime import datetime, timezone
from sqlalchemy import Column, String, Integer, Float, Boolean, Text, ForeignKey, Time, Date, DateTime, Enum, Index, event, select
from sqlalchemy.orm import relationship

from app.core.database import Base
from app.models.base import TimestampMixin, TenantMixin, generate_uuid
from app.models.member import Member


class TrainerStatus(str, enum.Enum):
    INVITED = "INVITED"
    ACTIVE = "ACTIVE"
    INACTIVE = "INACTIVE"
    SUSPENDED = "SUSPENDED"
    REMOVED = "REMOVED"


class TrainerClientStatus(str, enum.Enum):
    ACTIVE = "ACTIVE"
    INACTIVE = "INACTIVE"
    ENDED = "ENDED"
    REQUESTED = "REQUESTED"


class SessionStatus(str, enum.Enum):
    SCHEDULED = "SCHEDULED"
    COMPLETED = "COMPLETED"
    CANCELLED = "CANCELLED"
    NO_SHOW = "NO_SHOW"


class Trainer(Base, TimestampMixin, TenantMixin):
    __tablename__ = "trainers"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    name = Column(String(150), nullable=False)
    email = Column(String(255), nullable=True)
    phone = Column(String(50), nullable=False)
    specialization = Column(String(150), nullable=True)  # Strength, HIIT, Yoga, Rehab
    bio = Column(Text, nullable=True)
    hourly_rate = Column(Float, default=0.0)
    commission_percentage = Column(Float, default=0.0)
    status = Column(Enum(TrainerStatus), default=TrainerStatus.ACTIVE, nullable=False, index=True)
    is_active = Column(Boolean, default=True, nullable=False)
    profile_photo = Column(String(512), nullable=True)
    experience = Column(String(100), nullable=True)
    joining_date = Column(Date, nullable=True)
    certifications = Column(Text, nullable=True)
    working_hours = Column(Text, nullable=True)
    max_active_clients = Column(Integer, nullable=True)  # NULL = no capacity limit
    emergency_contact = Column(String(100), nullable=True)


class TrainerClient(Base, TimestampMixin, TenantMixin):
    __tablename__ = "trainer_client"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    trainer_id = Column(String(64), ForeignKey("trainers.id", ondelete="CASCADE"), nullable=False, index=True)
    client_id = Column(String(64), ForeignKey("members.id", ondelete="CASCADE"), nullable=False, index=True)
    status = Column(Enum(TrainerClientStatus), default=TrainerClientStatus.ACTIVE, nullable=False, index=True)
    assigned_by = Column(String(64), nullable=True)
    assigned_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), nullable=False)
    started_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), nullable=False)
    ended_at = Column(DateTime(timezone=True), nullable=True)
    notes = Column(Text, nullable=True)

    __table_args__ = (
        Index("ix_trainer_client_ws_tr_cl", "workspace_id", "trainer_id", "client_id"),
    )


class TrainingSession(Base, TimestampMixin, TenantMixin):
    __tablename__ = "training_sessions"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    trainer_id = Column(String(64), ForeignKey("trainers.id", ondelete="CASCADE"), nullable=False, index=True)
    client_id = Column(String(64), ForeignKey("members.id", ondelete="SET NULL"), nullable=True, index=True)
    class_id = Column(String(64), ForeignKey("classes.id", ondelete="SET NULL"), nullable=True, index=True)
    title = Column(String(150), nullable=False)
    scheduled_at = Column(DateTime(timezone=True), nullable=False, index=True)
    duration_minutes = Column(Integer, default=60, nullable=False)
    status = Column(Enum(SessionStatus), default=SessionStatus.SCHEDULED, nullable=False, index=True)
    notes = Column(Text, nullable=True)
    # Appointment booking (personal training): who booked it, and cancellation history.
    source = Column(String(20), nullable=True)  # trainer | member | staff
    booked_by_user_id = Column(String(64), nullable=True)
    location = Column(String(150), nullable=True)
    meeting_link = Column(String(500), nullable=True)  # set = online session; https only
    cancelled_at = Column(DateTime(timezone=True), nullable=True)
    cancelled_by_user_id = Column(String(64), nullable=True)
    cancel_reason = Column(String(255), nullable=True)


class ClientNote(Base, TimestampMixin, TenantMixin):
    __tablename__ = "client_notes"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    trainer_id = Column(String(64), ForeignKey("trainers.id", ondelete="CASCADE"), nullable=False, index=True)
    client_id = Column(String(64), ForeignKey("members.id", ondelete="CASCADE"), nullable=False, index=True)
    content = Column(Text, nullable=False)


class GymClass(Base, TimestampMixin, TenantMixin):
    __tablename__ = "classes"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    trainer_id = Column(String(64), ForeignKey("trainers.id", ondelete="SET NULL"), nullable=True)
    name = Column(String(150), nullable=False)  # CrossFit WOD, Morning Yoga, Spin Cycling
    category = Column(String(50), default="General")
    schedule = Column(String(100), nullable=False)  # Mon/Wed/Fri 07:00 AM
    duration_minutes = Column(Integer, default=60, nullable=False)
    capacity = Column(Integer, default=20, nullable=False)
    room = Column(String(100), default="Main Studio")
    is_active = Column(Boolean, default=True, nullable=False)
    description = Column(Text, nullable=True)
    branch_id = Column(String(64), nullable=True)
    # Booking rules: bookings open this many hours ahead; cancelling later than the cutoff is a late cancel.
    booking_open_hours = Column(Integer, nullable=False, default=168)
    cancel_cutoff_hours = Column(Integer, nullable=False, default=2)
    waitlist_enabled = Column(Boolean, nullable=False, default=True)


class FormCheck(Base, TimestampMixin, TenantMixin):
    """A client's video of one exercise (a link they share, not a file we host) and the trainer's feedback."""
    __tablename__ = "form_checks"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    member_id = Column(String(64), ForeignKey("members.id", ondelete="CASCADE"), nullable=False, index=True)
    exercise = Column(String(120), nullable=False)
    video_url = Column(String(500), nullable=False)
    note = Column(Text, nullable=True)
    feedback = Column(Text, nullable=True)
    reviewed_at = Column(DateTime(timezone=True), nullable=True)


# ─── Solo trainers: every client is the trainer's client ──────────────────
# People reach a coaching space by invitation, join request, QR code, import or by hand. Linking them here
# covers every one of those paths, so a client can never exist without showing up on the trainer's list.

def _solo_trainer_id(connection, workspace_id):
    from app.models.user import Workspace

    ws, t = Workspace.__table__, Trainer.__table__
    return connection.execute(
        select(t.c.id).join(ws, ws.c.id == t.c.workspace_id)
        .where(ws.c.id == workspace_id, ws.c.kind == "coaching").order_by(t.c.created_at).limit(1)).scalar()


@event.listens_for(Member, "before_insert")
def _give_client_their_trainer(mapper, connection, member):
    if not member.trainer_id:
        member.trainer_id = _solo_trainer_id(connection, member.workspace_id)
        member._solo_trainer = bool(member.trainer_id)


@event.listens_for(Member, "after_insert")
def _link_client_to_trainer(mapper, connection, member):
    if getattr(member, "_solo_trainer", False):
        now = datetime.now(timezone.utc)
        connection.execute(TrainerClient.__table__.insert().values(
            id=generate_uuid(), workspace_id=member.workspace_id, trainer_id=member.trainer_id, client_id=member.id,
            status=TrainerClientStatus.ACTIVE, assigned_at=now, started_at=now, created_at=now, updated_at=now))
