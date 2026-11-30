"""Pydantic schemas for personal fitness tracking (independent and gym-linked users)."""
from datetime import date, datetime
from typing import Any, Literal, Optional

from pydantic import BaseModel, ConfigDict, Field

ActivityType = Literal[
    "strength",
    "running",
    "walking",
    "cycling",
    "swimming",
    "yoga",
    "hiit",
    "sports",
    "custom",
]

FitnessGoalType = Literal[
    "fat_loss",
    "muscle_building",
    "muscle_gain",
    "strength",
    "general_fitness",
    "endurance",
    "flexibility",
    "mobility",
    "maintaining_fitness",
]


class PersonalProfileUpdate(BaseModel):
    goal: FitnessGoalType = "general_fitness"
    experience: Literal["beginner", "intermediate", "advanced"] = "beginner"
    preferred_activities: list[str] = Field(default_factory=list, max_length=20)
    available_equipment: list[str] = Field(default_factory=list, max_length=30)
    preferred_days: list[int] = Field(default_factory=list, max_length=7)
    workout_days_per_week: int = Field(default=3, ge=1, le=7)
    workout_duration_minutes: int = Field(default=45, ge=10, le=240)
    weight_kg: Optional[float] = Field(default=None, ge=20, le=350)
    height_cm: Optional[float] = Field(default=None, ge=80, le=260)
    measurements_private: bool = True


class PersonalProfileOut(BaseModel):
    user_id: str
    goal: str
    experience: str
    preferred_activities: list[str] = []
    available_equipment: list[str] = []
    preferred_days: list[int] = []
    workout_days_per_week: int
    workout_duration_minutes: int
    weight_kg: Optional[float] = None
    height_cm: Optional[float] = None
    measurements_private: bool = True
    updated_at: Optional[datetime] = None


class PlanExerciseIn(BaseModel):
    exercise_id: Optional[str] = Field(default=None, max_length=64)
    name: str = Field(min_length=1, max_length=120)
    sets: int = Field(default=3, ge=1, le=20)
    reps: str = Field(default="8-12", max_length=32)
    rest_seconds: int = Field(default=60, ge=0, le=600)
    target_weight_kg: Optional[float] = Field(default=None, ge=0, le=1000)
    note: Optional[str] = Field(default=None, max_length=200)


class PlanDayIn(BaseModel):
    day_index: int = Field(default=1, ge=1, le=14)
    name: str = Field(min_length=1, max_length=80)
    focus: Optional[str] = Field(default=None, max_length=64)
    weekday: Optional[int] = Field(default=None, ge=0, le=6)
    exercises: list[PlanExerciseIn] = Field(default_factory=list, max_length=30)


class PersonalPlanCreate(BaseModel):
    title: str = Field(min_length=2, max_length=150)
    description: Optional[str] = Field(default=None, max_length=500)
    goal: Optional[str] = Field(default=None, max_length=40)
    days: list[PlanDayIn] = Field(default_factory=list, max_length=14)
    client_ref: Optional[str] = Field(default=None, max_length=80)


class PersonalPlanUpdate(BaseModel):
    title: Optional[str] = Field(default=None, min_length=2, max_length=150)
    description: Optional[str] = Field(default=None, max_length=500)
    goal: Optional[str] = Field(default=None, max_length=40)
    days: Optional[list[PlanDayIn]] = Field(default=None, max_length=14)
    is_archived: Optional[bool] = None


class PersonalPlanOut(BaseModel):
    id: str
    user_id: str
    title: str
    description: Optional[str] = None
    goal: Optional[str] = None
    days: list[dict[str, Any]] = []
    is_archived: bool = False
    client_ref: Optional[str] = None
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class LoggedSetIn(BaseModel):
    exercise_id: Optional[str] = Field(default=None, max_length=64)
    exercise_name: str = Field(min_length=1, max_length=120)
    set_number: int = Field(default=1, ge=1, le=50)
    reps: int = Field(default=0, ge=0, le=500)
    weight_kg: float = Field(default=0.0, ge=0, le=1000)
    duration_seconds: Optional[int] = Field(default=None, ge=0, le=36000)
    rpe: Optional[float] = Field(default=None, ge=1, le=10)
    completed: bool = True


class PersonalActivityCreate(BaseModel):
    activity_type: ActivityType = "strength"
    title: str = Field(min_length=1, max_length=150)
    performed_on: Optional[date] = None
    started_at: Optional[datetime] = None
    completed_at: Optional[datetime] = None
    duration_seconds: int = Field(default=0, ge=0, le=86400)
    distance_meters: Optional[float] = Field(default=None, ge=0, le=500_000)
    laps: Optional[int] = Field(default=None, ge=0, le=5000)
    avg_speed_kmh: Optional[float] = Field(default=None, ge=0, le=200)
    avg_pace_sec_per_km: Optional[int] = Field(default=None, ge=0, le=36000)
    session_type: Optional[str] = Field(default=None, max_length=64)
    calories_kcal: Optional[float] = Field(default=None, ge=0, le=20_000)
    plan_id: Optional[str] = Field(default=None, max_length=64)
    assignment_id: Optional[str] = Field(default=None, max_length=64)
    sets: list[LoggedSetIn] = Field(default_factory=list, max_length=300)
    metadata: dict[str, Any] = Field(default_factory=dict)
    notes: Optional[str] = Field(default=None, max_length=1000)
    client_ref: Optional[str] = Field(default=None, max_length=80)


class PersonalActivitySyncBatch(BaseModel):
    sessions: list[PersonalActivityCreate] = Field(default_factory=list, max_length=50)


class PersonalActivityOut(BaseModel):
    id: str
    user_id: str
    plan_id: Optional[str] = None
    assignment_id: Optional[str] = None
    activity_type: str
    title: str
    performed_on: date
    started_at: datetime
    completed_at: Optional[datetime] = None
    duration_seconds: int
    distance_meters: Optional[float] = None
    laps: Optional[int] = None
    avg_speed_kmh: Optional[float] = None
    avg_pace_sec_per_km: Optional[int] = None
    session_type: Optional[str] = None
    calories_kcal: Optional[float] = None
    total_volume_kg: float = 0.0
    sets: list[dict[str, Any]] = []
    metadata: dict[str, Any] = {}
    notes: Optional[str] = None
    client_ref: Optional[str] = None
    created_at: datetime


class PersonalMeasurementCreate(BaseModel):
    measured_on: Optional[date] = None
    metric: str = Field(min_length=1, max_length=50)
    value: float = Field(gt=0, le=2000)
    unit: str = Field(default="kg", min_length=1, max_length=20)
    notes: Optional[str] = Field(default=None, max_length=300)


class PersonalMeasurementOut(BaseModel):
    id: str
    measured_on: date
    metric: str
    value: float
    unit: str
    notes: Optional[str] = None
    created_at: datetime
