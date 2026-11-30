"""
Personal fitness models scoped strictly to `user_id`.

These records belong to the user account rather than a single gym workspace, so
independent fitness users can track workouts, multi-activity sessions, body
measurements, and goals without a gym—and keep every record intact if they
later join or switch gyms.
"""
from sqlalchemy import Boolean, Column, Date, DateTime, Float, ForeignKey, Index, Integer, String, Text, UniqueConstraint

from app.core.database import Base
from app.models.base import TimestampMixin, generate_uuid


class PersonalFitnessProfile(Base, TimestampMixin):
    __tablename__ = "personal_fitness_profiles"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True, index=True)
    goal = Column(String(40), nullable=False, default="general_fitness")
    experience = Column(String(20), nullable=False, default="beginner")
    preferred_activities = Column(Text, nullable=True)  # JSON list of activity keys
    available_equipment = Column(Text, nullable=True)  # JSON list of equipment keys
    preferred_days = Column(Text, nullable=True)  # JSON list of weekday ints (0=Mon..6=Sun)
    workout_days_per_week = Column(Integer, nullable=False, default=3)
    workout_duration_minutes = Column(Integer, nullable=False, default=45)
    weight_kg = Column(Float, nullable=True)
    height_cm = Column(Float, nullable=True)
    measurements_private = Column(Boolean, nullable=False, default=True)


class PersonalWorkoutPlan(Base, TimestampMixin):
    __tablename__ = "personal_workout_plans"
    __table_args__ = (
        UniqueConstraint("user_id", "client_ref", name="uq_personal_plan_user_client_ref"),
        Index("ix_personal_plans_user_archived", "user_id", "is_archived"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    title = Column(String(150), nullable=False)
    description = Column(Text, nullable=True)
    goal = Column(String(40), nullable=True)
    days_json = Column(Text, nullable=False, default="[]")  # JSON list of workout days & exercises
    is_archived = Column(Boolean, nullable=False, default=False)
    client_ref = Column(String(80), nullable=True)


class PersonalActivitySession(Base, TimestampMixin):
    """Unified workout & multi-activity log owned by `user_id`."""

    __tablename__ = "personal_activity_sessions"
    __table_args__ = (
        UniqueConstraint("user_id", "client_ref", name="uq_personal_activity_user_client_ref"),
        Index("ix_personal_activity_user_date", "user_id", "performed_on"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    plan_id = Column(String(64), nullable=True)
    assignment_id = Column(String(64), nullable=True)
    activity_type = Column(String(32), nullable=False, default="strength", index=True)
    title = Column(String(150), nullable=False)
    performed_on = Column(Date, nullable=False, index=True)
    started_at = Column(DateTime, nullable=False)
    completed_at = Column(DateTime, nullable=True)
    duration_seconds = Column(Integer, nullable=False, default=0)
    distance_meters = Column(Float, nullable=True)
    laps = Column(Integer, nullable=True)
    avg_speed_kmh = Column(Float, nullable=True)
    avg_pace_sec_per_km = Column(Integer, nullable=True)
    session_type = Column(String(64), nullable=True)  # e.g. Vinyasa, Hatha, Intervals, Casual
    calories_kcal = Column(Float, nullable=True)
    total_volume_kg = Column(Float, nullable=False, default=0.0)
    sets_json = Column(Text, nullable=True)  # JSON list of logged strength/exercise sets
    metadata_json = Column(Text, nullable=True)  # JSON for custom activity-specific fields
    notes = Column(Text, nullable=True)
    client_ref = Column(String(80), nullable=True)


class PersonalMeasurement(Base, TimestampMixin):
    __tablename__ = "personal_measurements"
    __table_args__ = (
        Index("ix_personal_measurements_user_metric_date", "user_id", "metric", "measured_on"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    measured_on = Column(Date, nullable=False)
    metric = Column(String(50), nullable=False)
    value = Column(Float, nullable=False)
    unit = Column(String(20), nullable=False)
    notes = Column(Text, nullable=True)
    voided_at = Column(DateTime, nullable=True)


class GymJoinRequest(Base, TimestampMixin):
    """Pending request from an independent/existing user to join a gym by code or QR."""

    __tablename__ = "gym_join_requests"
    __table_args__ = (
        Index("ix_gym_join_requests_ws_status", "workspace_id", "status"),
        Index("ix_gym_join_requests_user_ws", "user_id", "workspace_id"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    workspace_id = Column(String(64), ForeignKey("workspaces.id", ondelete="CASCADE"), nullable=False, index=True)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    status = Column(String(20), nullable=False, default="pending", index=True)  # pending | approved | declined | cancelled
    invite_code = Column(String(120), nullable=True)
    message = Column(Text, nullable=True)
    reviewed_by_user_id = Column(String(64), nullable=True)
    reviewed_at = Column(DateTime, nullable=True)
