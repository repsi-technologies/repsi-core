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
    display_name = Column(String(120), nullable=True)
    age = Column(Integer, nullable=True)
    gender = Column(String(24), nullable=True)  # male | female | other | prefer_not_to_say
    activity_level = Column(String(32), nullable=False, default="moderately_active")
    goal = Column(String(40), nullable=False, default="general_fitness")
    experience = Column(String(20), nullable=False, default="beginner")
    preferred_activities = Column(Text, nullable=True)  # JSON list of activity keys
    available_equipment = Column(Text, nullable=True)  # JSON list of equipment keys
    preferred_days = Column(Text, nullable=True)  # JSON list of weekday ints (0=Mon..6=Sun)
    workout_days_per_week = Column(Integer, nullable=False, default=3)
    workout_duration_minutes = Column(Integer, nullable=False, default=45)
    weight_kg = Column(Float, nullable=True)
    height_cm = Column(Float, nullable=True)
    daily_step_goal = Column(Integer, nullable=False, default=10000)
    daily_water_goal_ml = Column(Integer, nullable=False, default=2500)
    daily_calorie_goal = Column(Integer, nullable=True)
    onboarding_completed = Column(Boolean, nullable=False, default=False)
    reminder_settings_json = Column(Text, nullable=True)
    # {"1": [plan_id, ...], ..., "7": [...]}: workout days planned per weekday (Mon=1). Several per day.
    weekly_schedule_json = Column(Text, nullable=True)
    measurements_private = Column(Boolean, nullable=False, default=True)
    # Move the calorie goal up on training days and down on rest days (same weekly total). Opt-in.
    training_day_targets = Column(Boolean, nullable=False, default=False, server_default="0")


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
    is_private = Column(Boolean, nullable=False, default=True)
    client_ref = Column(String(80), nullable=True)
    # GPS activity summary (2026-12). Recomputed on the phone from the full track; the server
    # re-derives the map polyline itself from the uploaded stream.
    moving_seconds = Column(Integer, nullable=True)
    elevation_gain_m = Column(Float, nullable=True)
    max_speed_kmh = Column(Float, nullable=True)
    best_pace_sec_per_km = Column(Integer, nullable=True)
    avg_heart_rate = Column(Integer, nullable=True)
    max_heart_rate = Column(Integer, nullable=True)
    # private | followers | public. `is_private` stays in sync for older clients.
    visibility = Column(String(16), nullable=False, default="private")
    # Metres of route hidden at start and end for everyone but the owner (home/work privacy).
    hide_route_ends_m = Column(Integer, nullable=False, default=200)
    summary_polyline = Column(Text, nullable=True)  # simplified, untrimmed; trimmed on read for others
    splits_json = Column(Text, nullable=True)
    best_efforts_json = Column(Text, nullable=True)  # {"5k": seconds, ...}
    source = Column(String(16), nullable=True)  # gps | manual | health (watch) | gym | import
    shoe_id = Column(String(64), nullable=True)  # personal_shoes.id of the same user


class PersonalShoe(Base, TimestampMixin):
    """A pair of shoes, so a runner sees how far each has gone. Retired pairs are archived, never deleted."""

    __tablename__ = "personal_shoes"
    __table_args__ = (UniqueConstraint("user_id", "client_ref", name="uq_personal_shoe_user_client_ref"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    name = Column(String(60), nullable=False)
    start_km = Column(Float, nullable=False, default=0.0)  # already run before being added here
    is_archived = Column(Boolean, nullable=False, default=False)
    client_ref = Column(String(80), nullable=True)


class PersonalActivityStream(Base, TimestampMixin):
    """Full-resolution GPS track of one activity, kept apart so activity lists stay small.

    One row per activity: an encoded polyline plus parallel arrays (seconds from start,
    altitude, heart rate). Only the owner can read it.
    """

    __tablename__ = "personal_activity_streams"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    activity_id = Column(
        String(64), ForeignKey("personal_activity_sessions.id", ondelete="CASCADE"), nullable=False, unique=True
    )
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    polyline = Column(Text, nullable=False)
    times_json = Column(Text, nullable=False)  # seconds since start, one per point
    altitudes_json = Column(Text, nullable=True)
    heart_rates_json = Column(Text, nullable=True)
    point_count = Column(Integer, nullable=False, default=0)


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


class PersonalPhysiqueGoal(Base, TimestampMixin):
    """A dated body goal ("six-pack in 12 months"). Ending one keeps the row; one at a time is active."""

    __tablename__ = "personal_physique_goals"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    started_on = Column(Date, nullable=False)
    target_date = Column(Date, nullable=False)
    start_weight_kg = Column(Float, nullable=True)
    start_waist_cm = Column(Float, nullable=True)
    target_weight_kg = Column(Float, nullable=True)
    runs_per_week = Column(Integer, nullable=False, default=0)
    lifts_per_week = Column(Integer, nullable=False, default=0)
    week_plan_json = Column(Text, nullable=False)  # 7 x {weekday, run, lift, core}
    calories_changed_on = Column(Date, nullable=True)
    ended_at = Column(DateTime, nullable=True)


class PersonalProgressPhoto(Base, TimestampMixin):
    """A private body photo. The file lives in private storage and is served to its owner only."""

    __tablename__ = "personal_progress_photos"
    __table_args__ = (Index("ix_personal_progress_photos_user_date", "user_id", "taken_on"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    taken_on = Column(Date, nullable=False)
    storage_key = Column(String(250), nullable=False)
    content_type = Column(String(40), nullable=False)
    size_bytes = Column(Integer, nullable=False, default=0)
    weight_kg = Column(Float, nullable=True)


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
    # "member" (default) or "trainer": an independent trainer asking to coach at this gym.
    requested_role = Column(String(20), nullable=False, default="member", server_default="member")
    # "request": the user asked to join; "invite": the gym invited them by REP ID and they must accept.
    direction = Column(String(10), nullable=False, default="request", server_default="request")
    reviewed_by_user_id = Column(String(64), nullable=True)
    reviewed_at = Column(DateTime, nullable=True)


class PersonalFoodItem(Base, TimestampMixin):
    """Global curated food database (`user_id IS NULL`) + user-created custom foods."""

    __tablename__ = "personal_food_items"
    __table_args__ = (
        Index("ix_personal_food_items_user_name", "user_id", "name"),
        Index("ix_personal_food_items_region_cat", "region", "category"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=True, index=True)
    slug = Column(String(120), nullable=True, unique=True, index=True)
    name = Column(String(160), nullable=False, index=True)
    region = Column(String(40), nullable=False, default="indian")  # tamil_nadu | kerala | south_indian | north_indian | indian | international
    category = Column(String(40), nullable=False, default="meal")  # breakfast | meal | curry | bread | rice | protein | fruit | vegetable | snack | beverage
    serving_label = Column(String(80), nullable=False, default="1 serving")
    serving_grams = Column(Float, nullable=False, default=100.0)
    unit_type = Column(String(24), nullable=False, default="serving")  # piece | grams | ml | cup | tbsp | serving
    calories = Column(Float, nullable=False)
    protein_g = Column(Float, nullable=False, default=0.0)
    carbs_g = Column(Float, nullable=False, default=0.0)
    fat_g = Column(Float, nullable=False, default=0.0)
    fiber_g = Column(Float, nullable=False, default=0.0)
    source = Column(String(80), nullable=False, default="IFCT-2017 / NIN Estimate")
    is_estimated = Column(Boolean, nullable=False, default=True)
    is_archived = Column(Boolean, nullable=False, default=False)
    # Custom foods copied from a label: scanning the pack again finds them.
    barcode = Column(String(14), nullable=True)
    # Optional photo of a custom food: a small JPEG/PNG/WebP data URL the app shrinks first (2026-12).
    image_data = Column(Text, nullable=True)


class BarcodeProduct(Base, TimestampMixin):
    """Our copy of a public barcode lookup (Open Food Facts, ODbL). Holds nothing about any person."""

    __tablename__ = "barcode_products"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    barcode = Column(String(14), nullable=False, unique=True, index=True)
    found = Column(Boolean, nullable=False, default=False)
    name = Column(String(160), nullable=True)
    serving_label = Column(String(80), nullable=True)
    serving_grams = Column(Float, nullable=False, default=100.0)
    kcal_100g = Column(Float, nullable=False, default=0.0)
    protein_100g = Column(Float, nullable=False, default=0.0)
    carbs_100g = Column(Float, nullable=False, default=0.0)
    fat_100g = Column(Float, nullable=False, default=0.0)
    fiber_100g = Column(Float, nullable=False, default=0.0)
    image_url = Column(String(500), nullable=True)
    fetched_at = Column(DateTime, nullable=False)


class PersonalMealTemplate(Base, TimestampMixin):
    """User-saved reusable meals & recipes (e.g. '2 Idlis with Sambar')."""

    __tablename__ = "personal_meal_templates"
    __table_args__ = (
        Index("ix_personal_meal_templates_user", "user_id", "is_archived"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    name = Column(String(150), nullable=False)
    meal_slot = Column(String(24), nullable=False, default="breakfast")
    items_json = Column(Text, nullable=False, default="[]")
    total_calories = Column(Float, nullable=False, default=0.0)
    total_protein_g = Column(Float, nullable=False, default=0.0)
    total_carbs_g = Column(Float, nullable=False, default=0.0)
    total_fat_g = Column(Float, nullable=False, default=0.0)
    notes = Column(Text, nullable=True)
    is_archived = Column(Boolean, nullable=False, default=False)
    # 2026-12: meal (one plate) | recipe (a batch split into `servings`) | day_plan (items carry their own slot).
    kind = Column(String(16), nullable=False, default="meal")
    servings = Column(Float, nullable=False, default=1.0)
    image_data = Column(Text, nullable=True)


class PersonalFoodLog(Base, TimestampMixin):
    """Daily food diary entry owned strictly by `user_id`."""

    __tablename__ = "personal_food_logs"
    __table_args__ = (
        UniqueConstraint("user_id", "client_ref", name="uq_personal_food_log_user_client_ref"),
        Index("ix_personal_food_logs_user_date", "user_id", "logged_on"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    logged_on = Column(Date, nullable=False, index=True)
    meal_slot = Column(String(24), nullable=False, default="breakfast")  # breakfast | lunch | dinner | snacks
    food_item_id = Column(String(64), ForeignKey("personal_food_items.id", ondelete="SET NULL"), nullable=True)
    food_name = Column(String(160), nullable=False)
    quantity = Column(Float, nullable=False, default=1.0)
    unit = Column(String(32), nullable=False, default="serving")
    calories = Column(Float, nullable=False, default=0.0)
    protein_g = Column(Float, nullable=False, default=0.0)
    carbs_g = Column(Float, nullable=False, default=0.0)
    fat_g = Column(Float, nullable=False, default=0.0)
    notes = Column(Text, nullable=True)
    is_estimated = Column(Boolean, nullable=False, default=True)
    client_ref = Column(String(80), nullable=True)


class PersonalWaterLog(Base, TimestampMixin):
    """Daily water intake entry owned strictly by `user_id`."""

    __tablename__ = "personal_water_logs"
    __table_args__ = (
        UniqueConstraint("user_id", "client_ref", name="uq_personal_water_log_user_client_ref"),
        Index("ix_personal_water_logs_user_date", "user_id", "logged_on"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    logged_on = Column(Date, nullable=False, index=True)
    amount_ml = Column(Integer, nullable=False)
    client_ref = Column(String(80), nullable=True)
