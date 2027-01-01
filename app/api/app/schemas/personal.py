"""Pydantic schemas for personal fitness tracking (independent and gym-linked users)."""
from datetime import date, datetime
from typing import Any, Literal, Optional

from pydantic import BaseModel, ConfigDict, Field, field_validator

ActivityType = Literal[
    "strength",
    "running",
    "walking",
    "jogging",
    "hiking",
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
    "weight_maintenance",
    "healthy_lifestyle",
]

ActivityLevelType = Literal[
    "sedentary",
    "lightly_active",
    "moderately_active",
    "very_active",
    "extra_active",
]

MealSlotType = Literal["breakfast", "lunch", "dinner", "snacks"]


class ReminderSettings(BaseModel):
    walk_reminder: bool = False
    step_goal_reminder: bool = False
    workout_reminder: bool = False
    hydration_reminder: bool = False
    walk_time: str = Field(default="07:30", max_length=10)
    workout_time: str = Field(default="18:00", max_length=10)


class PersonalProfileUpdate(BaseModel):
    display_name: Optional[str] = Field(default=None, max_length=120)
    age: Optional[int] = Field(default=None, ge=13, le=110)
    gender: Optional[Literal["male", "female", "other", "prefer_not_to_say"]] = None
    activity_level: ActivityLevelType = "moderately_active"
    goal: FitnessGoalType = "general_fitness"
    experience: Literal["beginner", "intermediate", "advanced"] = "beginner"
    preferred_activities: list[str] = Field(default_factory=list, max_length=20)
    available_equipment: list[str] = Field(default_factory=list, max_length=30)
    preferred_days: list[int] = Field(default_factory=list, max_length=7)
    workout_days_per_week: int = Field(default=3, ge=1, le=7)
    workout_duration_minutes: int = Field(default=45, ge=10, le=240)
    weight_kg: Optional[float] = Field(default=None, ge=20, le=350)
    height_cm: Optional[float] = Field(default=None, ge=80, le=260)
    daily_step_goal: int = Field(default=10000, ge=1000, le=50000)
    daily_water_goal_ml: int = Field(default=2500, ge=500, le=8000)
    daily_calorie_goal: Optional[int] = Field(default=None, ge=1000, le=6000)
    onboarding_completed: Optional[bool] = None
    reminder_settings: Optional[ReminderSettings] = None
    measurements_private: bool = True
    training_day_targets: Optional[bool] = None
    weekly_schedule: Optional[dict[str, list[str]]] = None

    @field_validator("weekly_schedule")
    @classmethod
    def _valid_schedule(cls, v: Optional[dict[str, list[str]]]) -> Optional[dict[str, list[str]]]:
        if v is None:
            return v
        out: dict[str, list[str]] = {}
        for day, ids in v.items():
            if day not in {"1", "2", "3", "4", "5", "6", "7"}:
                raise ValueError("weekly_schedule keys are weekdays 1 (Mon) to 7 (Sun).")
            if len(ids) > 6 or any(not i or len(i) > 64 for i in ids):
                raise ValueError("Up to 6 workouts per day.")
            out[day] = list(dict.fromkeys(ids))
        return out


class PersonalProfileOut(BaseModel):
    user_id: str
    display_name: Optional[str] = None
    age: Optional[int] = None
    gender: Optional[str] = None
    activity_level: str = "moderately_active"
    goal: str
    experience: str
    preferred_activities: list[str] = []
    available_equipment: list[str] = []
    preferred_days: list[int] = []
    workout_days_per_week: int
    workout_duration_minutes: int
    weight_kg: Optional[float] = None
    height_cm: Optional[float] = None
    daily_step_goal: int = 10000
    daily_water_goal_ml: int = 2500
    daily_calorie_goal: Optional[int] = None
    recommended_calories: Optional[int] = None
    onboarding_completed: bool = False
    reminder_settings: ReminderSettings = ReminderSettings()
    measurements_private: bool = True
    training_day_targets: bool = False
    weekly_schedule: dict[str, list[str]] = {}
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
    set_type: Literal["working", "warmup", "dropset", "failure"] = "working"
    reps: int = Field(default=0, ge=0, le=500)
    weight_kg: float = Field(default=0.0, ge=0, le=1000)
    duration_seconds: Optional[int] = Field(default=None, ge=0, le=36000)
    rpe: Optional[float] = Field(default=None, ge=1, le=10)
    completed: bool = True


ActivityVisibility = Literal["private", "followers", "public"]

# Upper bound on uploaded track points: 1 fix/s for 14 hours. Keeps one upload under ~2 MB.
MAX_STREAM_POINTS = 50_000


class ActivityStreamIn(BaseModel):
    """Full GPS track: encoded polyline + one entry per point in each array."""

    polyline: str = Field(min_length=1, max_length=600_000)
    times: list[int] = Field(max_length=MAX_STREAM_POINTS)  # seconds since started_at, ascending
    altitudes: Optional[list[Optional[float]]] = Field(default=None, max_length=MAX_STREAM_POINTS)
    heart_rates: Optional[list[Optional[int]]] = Field(default=None, max_length=MAX_STREAM_POINTS)


class ActivitySplitIn(BaseModel):
    index: int = Field(ge=1, le=1000)
    distance_m: float = Field(gt=0, le=2000)
    seconds: float = Field(ge=0, le=86400)
    elevation_delta_m: Optional[float] = Field(default=None, ge=-2000, le=2000)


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
    is_private: bool = True
    client_ref: Optional[str] = Field(default=None, max_length=80)
    # GPS activities (all optional so existing clients keep working)
    moving_seconds: Optional[int] = Field(default=None, ge=0, le=86400)
    elevation_gain_m: Optional[float] = Field(default=None, ge=0, le=20_000)
    max_speed_kmh: Optional[float] = Field(default=None, ge=0, le=200)
    best_pace_sec_per_km: Optional[int] = Field(default=None, ge=0, le=36000)
    avg_heart_rate: Optional[int] = Field(default=None, ge=20, le=250)
    max_heart_rate: Optional[int] = Field(default=None, ge=20, le=250)
    visibility: Optional[ActivityVisibility] = None  # wins over is_private when given
    hide_route_ends_m: int = Field(default=200, ge=0, le=1000)
    source: Optional[Literal["gps", "manual", "health", "gym", "import"]] = None
    splits: list[ActivitySplitIn] = Field(default_factory=list, max_length=1000)
    best_efforts: dict[str, int] = Field(default_factory=dict, max_length=20)
    stream: Optional[ActivityStreamIn] = None
    shoe_id: Optional[str] = Field(default=None, max_length=64)


class PersonalActivityUpdate(BaseModel):
    title: Optional[str] = Field(default=None, min_length=1, max_length=150)
    notes: Optional[str] = Field(default=None, max_length=1000)
    is_private: Optional[bool] = None
    visibility: Optional[ActivityVisibility] = None
    hide_route_ends_m: Optional[int] = Field(default=None, ge=0, le=1000)
    clear_route: bool = False
    shoe_id: Optional[str] = Field(default=None, max_length=64)  # "" takes the shoe off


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
    is_private: bool = True
    client_ref: Optional[str] = None
    created_at: datetime
    moving_seconds: Optional[int] = None
    elevation_gain_m: Optional[float] = None
    max_speed_kmh: Optional[float] = None
    best_pace_sec_per_km: Optional[int] = None
    avg_heart_rate: Optional[int] = None
    max_heart_rate: Optional[int] = None
    visibility: str = "private"
    hide_route_ends_m: int = 200
    summary_polyline: Optional[str] = None
    splits: list[dict[str, Any]] = []
    best_efforts: dict[str, int] = {}
    source: Optional[str] = None
    has_stream: bool = False
    shoe_id: Optional[str] = None


class PersonalShoeCreate(BaseModel):
    name: str = Field(min_length=1, max_length=60)
    start_km: float = Field(default=0, ge=0, le=20_000)
    client_ref: Optional[str] = Field(default=None, max_length=80)


class PersonalShoeUpdate(BaseModel):
    name: Optional[str] = Field(default=None, min_length=1, max_length=60)
    start_km: Optional[float] = Field(default=None, ge=0, le=20_000)
    is_archived: Optional[bool] = None


class PersonalShoeOut(BaseModel):
    id: str
    name: str
    start_km: float
    total_km: float
    runs: int
    is_archived: bool


class ActivityStreamOut(BaseModel):
    activity_id: str
    polyline: str
    times: list[int]
    altitudes: Optional[list[Optional[float]]] = None
    heart_rates: Optional[list[Optional[int]]] = None
    point_count: int


class PersonalMeasurementCreate(BaseModel):
    measured_on: Optional[date] = None
    metric: str = Field(min_length=1, max_length=50)
    value: float = Field(gt=0, le=2000)
    unit: str = Field(default="kg", min_length=1, max_length=20)
    notes: Optional[str] = Field(default=None, max_length=300)


class PersonalMeasurementUpdate(BaseModel):
    measured_on: Optional[date] = None
    value: Optional[float] = Field(default=None, gt=0, le=2000)
    unit: Optional[str] = Field(default=None, min_length=1, max_length=20)
    notes: Optional[str] = Field(default=None, max_length=300)


class PersonalMeasurementOut(BaseModel):
    id: str
    measured_on: date
    metric: str
    value: float
    unit: str
    notes: Optional[str] = None
    created_at: datetime


# ── Nutrition & Hydration Schemas ────────────────────────────────────────────

# A dish photo is sent as a small data URL (the apps shrink it to ~256 px first).
_IMAGE_PREFIXES = ("data:image/jpeg;base64,", "data:image/png;base64,", "data:image/webp;base64,")
MAX_IMAGE_DATA_CHARS = 350_000


def _check_image_data(v: Optional[str]) -> Optional[str]:
    if v is None or v == "":
        return None
    if not v.startswith(_IMAGE_PREFIXES):
        raise ValueError("Photo must be a JPEG, PNG or WebP image.")
    if len(v) > MAX_IMAGE_DATA_CHARS:
        raise ValueError("Photo is too large. Pick a smaller one.")
    return v



class PersonalFoodItemCreate(BaseModel):
    name: str = Field(min_length=1, max_length=160)
    region: str = Field(default="custom", max_length=40)
    category: str = Field(default="meal", max_length=40)
    serving_label: str = Field(default="1 serving", min_length=1, max_length=80)
    serving_grams: float = Field(default=100.0, gt=0, le=5000)
    unit_type: Literal["piece", "grams", "ml", "cup", "tbsp", "serving"] = "serving"
    calories: float = Field(ge=0, le=5000)
    protein_g: float = Field(default=0.0, ge=0, le=500)
    carbs_g: float = Field(default=0.0, ge=0, le=1000)
    fat_g: float = Field(default=0.0, ge=0, le=500)
    fiber_g: float = Field(default=0.0, ge=0, le=200)
    image_data: Optional[str] = None
    barcode: Optional[str] = Field(default=None, pattern=r"^\d{8,14}$")

    @field_validator("image_data")
    @classmethod
    def _image(cls, v: Optional[str]) -> Optional[str]:
        return _check_image_data(v)


class PersonalFoodItemOut(BaseModel):
    id: Optional[str] = None  # empty for a barcode product, which isn't in our own catalog
    user_id: Optional[str] = None
    is_custom: bool = False
    name: str
    region: str
    category: str
    serving_label: str
    serving_grams: float
    unit_type: str
    calories: float
    protein_g: float
    carbs_g: float
    fat_g: float
    fiber_g: float
    source: str
    is_estimated: bool = True
    emoji: str = "🍽️"
    image_data: Optional[str] = None
    image_url: Optional[str] = None
    # Shown with the large photo; the picture's licence asks for it.
    image_credit: Optional[str] = None
    image_source: Optional[str] = None
    barcode: Optional[str] = None
    portions: list[dict[str, Any]] = Field(default_factory=list)  # see core/food_portions.py
    usual: Optional[dict[str, Any]] = None  # what this person logged last time
    cooking_fat: bool = False


class MealTemplateIngredient(BaseModel):
    food_item_id: Optional[str] = Field(default=None, max_length=64)
    food_name: str = Field(min_length=1, max_length=160)
    quantity: float = Field(default=1.0, gt=0, le=100)
    unit: str = Field(default="serving", max_length=32)
    calories: float = Field(ge=0, le=5000)
    protein_g: float = Field(default=0.0, ge=0, le=500)
    carbs_g: float = Field(default=0.0, ge=0, le=1000)
    fat_g: float = Field(default=0.0, ge=0, le=500)
    # Day plans only: which meal of the day this item belongs to.
    meal_slot: Optional[MealSlotType] = None


MealKindType = Literal["meal", "recipe", "day_plan"]


class PersonalMealTemplateCreate(BaseModel):
    name: str = Field(min_length=1, max_length=150)
    meal_slot: MealSlotType = "breakfast"
    kind: MealKindType = "meal"
    # Recipes: how many servings the whole batch makes. Logging one serving logs totals / servings.
    servings: float = Field(default=1.0, gt=0, le=50)
    items: list[MealTemplateIngredient] = Field(min_length=1, max_length=40)
    notes: Optional[str] = Field(default=None, max_length=2000)
    image_data: Optional[str] = None

    @field_validator("image_data")
    @classmethod
    def _image(cls, v: Optional[str]) -> Optional[str]:
        return _check_image_data(v)


class PersonalMealLogRequest(BaseModel):
    logged_on: Optional[date] = None
    # Meals and recipes: the slot to log into (defaults to the template's). Ignored for day plans.
    meal_slot: Optional[MealSlotType] = None
    servings: float = Field(default=1.0, gt=0, le=20)
    client_ref: Optional[str] = Field(default=None, max_length=60)


class PersonalMealTemplateOut(BaseModel):
    id: str
    name: str
    meal_slot: str
    items: list[dict[str, Any]] = []
    total_calories: float
    total_protein_g: float
    total_carbs_g: float
    total_fat_g: float
    notes: Optional[str] = None
    kind: str = "meal"
    servings: float = 1.0
    per_serving: dict[str, float] = {}
    emoji: str = "🍽️"
    image_data: Optional[str] = None
    created_at: datetime


class PersonalFoodLogCreate(BaseModel):
    logged_on: Optional[date] = None
    meal_slot: MealSlotType = "breakfast"
    food_item_id: Optional[str] = Field(default=None, max_length=64)
    food_name: str = Field(min_length=1, max_length=160)
    quantity: float = Field(default=1.0, gt=0, le=1000)
    unit: str = Field(default="serving", min_length=1, max_length=32)
    calories: float = Field(ge=0, le=10000)
    protein_g: float = Field(default=0.0, ge=0, le=1000)
    carbs_g: float = Field(default=0.0, ge=0, le=2000)
    fat_g: float = Field(default=0.0, ge=0, le=1000)
    notes: Optional[str] = Field(default=None, max_length=400)
    is_estimated: bool = True
    client_ref: Optional[str] = Field(default=None, max_length=80)


class PersonalFoodImportEntry(BaseModel):
    """One meal of one day from another app's export."""

    logged_on: date
    meal_slot: MealSlotType
    calories: float = Field(gt=0, le=10000)
    protein_g: float = Field(default=0.0, ge=0, le=1000)
    carbs_g: float = Field(default=0.0, ge=0, le=2000)
    fat_g: float = Field(default=0.0, ge=0, le=1000)


class PersonalFoodImport(BaseModel):
    entries: list[PersonalFoodImportEntry] = Field(min_length=1, max_length=200)


class PersonalFoodLogUpdate(BaseModel):
    meal_slot: Optional[MealSlotType] = None
    quantity: Optional[float] = Field(default=None, gt=0, le=1000)
    unit: Optional[str] = Field(default=None, min_length=1, max_length=32)
    calories: Optional[float] = Field(default=None, ge=0, le=10000)
    protein_g: Optional[float] = Field(default=None, ge=0, le=1000)
    carbs_g: Optional[float] = Field(default=None, ge=0, le=2000)
    fat_g: Optional[float] = Field(default=None, ge=0, le=1000)
    notes: Optional[str] = Field(default=None, max_length=400)


class PersonalFoodLogOut(BaseModel):
    id: str
    logged_on: date
    meal_slot: str
    food_item_id: Optional[str] = None
    food_name: str
    quantity: float
    unit: str
    calories: float
    protein_g: float
    carbs_g: float
    fat_g: float
    notes: Optional[str] = None
    is_estimated: bool = True
    client_ref: Optional[str] = None
    emoji: str = "🍽️"
    created_at: datetime


class PersonalWaterLogCreate(BaseModel):
    logged_on: Optional[date] = None
    amount_ml: int = Field(gt=0, le=5000)
    client_ref: Optional[str] = Field(default=None, max_length=80)


class PersonalWaterLogOut(BaseModel):
    id: str
    logged_on: date
    amount_ml: int
    client_ref: Optional[str] = None
    created_at: datetime


class CalorieTargetRequest(BaseModel):
    age: int = Field(ge=13, le=110)
    gender: Literal["male", "female", "other", "prefer_not_to_say"] = "other"
    weight_kg: float = Field(ge=20, le=350)
    height_cm: float = Field(ge=80, le=260)
    activity_level: ActivityLevelType = "moderately_active"
    goal: FitnessGoalType = "general_fitness"
    save_to_profile: bool = False
