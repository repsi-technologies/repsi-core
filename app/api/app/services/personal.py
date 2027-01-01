"""Personal fitness service scoped strictly to `user_id`."""
import json
from collections import defaultdict
from datetime import date, datetime, timedelta, timezone
from typing import Any, Optional

from fastapi import HTTPException
from sqlalchemy import and_, func, or_
from sqlalchemy.orm import Session

from app.middleware.request_context import user_date, user_today
from app.core import polyline as route_codec
from app.core.food_photos import food_photo
from app.core.food_portions import adds_cooking_fat, portions_for
from app.core.food_seed import CURATED_FOODS, SEARCH_ALIASES, seed_food_catalog
from app.core.food_visuals import food_emoji
from app.models.health import HealthDailyActivity
from app.models.personal import (
    PersonalActivityStream,
    PersonalActivitySession,
    PersonalFitnessProfile,
    PersonalFoodItem,
    PersonalFoodLog,
    PersonalMealTemplate,
    PersonalMeasurement,
    PersonalShoe,
    PersonalWaterLog,
    PersonalWorkoutPlan,
)
from app.schemas.personal import (
    ActivityStreamIn,
    CalorieTargetRequest,
    PersonalActivityCreate,
    PersonalActivityUpdate,
    PersonalFoodImport,
    PersonalFoodItemCreate,
    PersonalFoodLogCreate,
    PersonalFoodLogUpdate,
    PersonalMealLogRequest,
    PersonalMealTemplateCreate,
    PersonalMeasurementCreate,
    PersonalMeasurementUpdate,
    PersonalPlanCreate,
    PersonalPlanUpdate,
    PersonalProfileUpdate,
    PersonalShoeCreate,
    PersonalShoeUpdate,
    PersonalWaterLogCreate,
    ReminderSettings,
)
from app.services import barcode_food
from app.services.saas_billing import as_utc

ACTIVITY_MULTIPLIERS: dict[str, float] = {
    "sedentary": 1.2,
    "lightly_active": 1.375,
    "moderately_active": 1.55,
    "very_active": 1.725,
    "extra_active": 1.9,
}

GOAL_CALORIE_DELTA: dict[str, int] = {
    "fat_loss": -450,
    "muscle_building": 250,
    "muscle_gain": 250,
    "strength": 150,
    "endurance": 150,
    "general_fitness": 0,
    "flexibility": 0,
    "mobility": 0,
    "maintaining_fitness": 0,
    "weight_maintenance": 0,
    "healthy_lifestyle": 0,
}

# Calories typed in without a food ("450 kcal"). Counted like any entry, never offered as a food again.
QUICK_ADD_UNIT = "quick add"

PROTEIN_FOCUSED_GOALS = ("fat_loss", "muscle_building", "muscle_gain", "strength")

# Rough effort (MET) per activity, only for sessions saved without calories.
_SESSION_MET: dict[str, float] = {
    "strength": 5.0, "running": 9.8, "jogging": 7.0, "walking": 3.5, "hiking": 6.0, "cycling": 7.5,
    "swimming": 7.0, "yoga": 2.8, "hiit": 8.0, "sports": 6.5, "custom": 4.0,
}

# Shown until the user has logged protein foods of their own: (name, unit, protein per unit, step).
_DEFAULT_PROTEIN_FOODS = (
    ("Boiled eggs", "eggs", 6.3, 1.0),
    ("Chicken breast, cooked", "g", 0.31, 50.0),
    ("Paneer", "g", 0.18, 50.0),
    ("Soya chunks, dry", "g", 0.52, 10.0),
)

CALORIE_DISCLAIMER = (
    "Estimated using the Mifflin-St Jeor equation and standard activity multipliers. "
    "These targets are general fitness estimates, not medical or clinical dietetic advice."
)


def _utcnow_naive() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _json_loads_list(raw: Optional[str]) -> list[Any]:
    if not raw:
        return []
    try:
        data = json.loads(raw)
        return data if isinstance(data, list) else []
    except ValueError:
        return []


def _json_loads_dict(raw: Optional[str]) -> dict[str, Any]:
    if not raw:
        return {}
    try:
        data = json.loads(raw)
        return data if isinstance(data, dict) else {}
    except ValueError:
        return {}


def compute_sets_volume_kg(sets: list[dict[str, Any]]) -> float:
    total = 0.0
    for s in sets:
        if s.get("completed") is False:
            continue
        if s.get("set_type") == "warmup":
            continue
        reps = float(s.get("reps") or 0)
        weight = float(s.get("weight_kg") or 0)
        if reps > 0 and weight > 0:
            total += reps * weight
    return round(total, 2)


def compute_bmi(weight_kg: Optional[float], height_cm: Optional[float]) -> Optional[dict[str, Any]]:
    """Body-mass index with the WHO bands; None when height or weight is missing."""
    if not weight_kg or not height_cm or height_cm <= 0:
        return None
    m = height_cm / 100.0
    bmi = round(weight_kg / (m * m), 1)
    if bmi < 18.5:
        category, label = "underweight", "Underweight"
    elif bmi < 25:
        category, label = "normal", "Healthy weight"
    elif bmi < 30:
        category, label = "overweight", "Overweight"
    else:
        category, label = "obese", "Obese"
    # Weight range for a BMI of 18.5-24.9 at this height.
    healthy_min = round(18.5 * m * m, 1)
    healthy_max = round(24.9 * m * m, 1)
    return {
        "bmi": bmi,
        "category": category,
        "label": label,
        "healthy_weight_min_kg": healthy_min,
        "healthy_weight_max_kg": healthy_max,
    }


def compute_mifflin_st_jeor(
    *,
    age: int,
    gender: Optional[str],
    weight_kg: float,
    height_cm: float,
    activity_level: str,
    goal: str,
) -> dict[str, Any]:
    """Computes BMR, TDEE, daily calorie target, and macro split using Mifflin-St Jeor."""
    base = (10.0 * weight_kg) + (6.25 * height_cm) - (5.0 * age)
    if gender == "male":
        bmr = base + 5.0
    elif gender == "female":
        bmr = base - 161.0
    else:
        bmr = base - 78.0

    mult = ACTIVITY_MULTIPLIERS.get(activity_level, 1.55)
    tdee = bmr * mult
    delta = GOAL_CALORIE_DELTA.get(goal, 0)
    min_safe = 1500 if gender == "male" else 1200
    target_calories = max(min_safe, round(tdee + delta))

    # Protein priority: ~1.8 g/kg for muscle/strength/fat_loss, ~1.4 g/kg otherwise
    protein_factor = 1.8 if goal in ("fat_loss", "muscle_building", "muscle_gain", "strength") else 1.4
    protein_g = round(max(50.0, min(260.0, weight_kg * protein_factor)))
    fat_kcal = target_calories * 0.27
    fat_g = round(fat_kcal / 9.0)
    remaining_kcal = max(200.0, target_calories - (protein_g * 4.0) - (fat_g * 9.0))
    carbs_g = round(remaining_kcal / 4.0)

    return {
        "bmr_kcal": round(bmr),
        "tdee_kcal": round(tdee),
        "daily_calorie_target": target_calories,
        "protein_target_g": protein_g,
        "carbs_target_g": carbs_g,
        "fat_target_g": fat_g,
        "method": "Mifflin-St Jeor",
        "bmi": compute_bmi(weight_kg, height_cm),
        "disclaimer": CALORIE_DISCLAIMER,
    }


# Best-effort keys the app may report, per activity type (mirrors efforts.dart).
_BEST_EFFORT_METERS: dict[str, dict[str, float]] = {
    "running": {"400m": 400, "1k": 1000, "1mi": 1609.344, "5k": 5000, "10k": 10000,
                "half_marathon": 21097.5, "marathon": 42195},
    "cycling": {"5k": 5000, "10k": 10000, "20k": 20000, "40k": 40000},
    "walking": {"1k": 1000, "5k": 5000},
}
# Fastest believable average speed per sport (m/s); anything faster is a GPS error.
_MAX_SPEED_MPS = {"running": 12.5, "walking": 4.5, "hiking": 4.5, "cycling": 33.0}


def _validated_stream(stream: ActivityStreamIn, duration_seconds: int) -> list[tuple[float, float]]:
    """Decode and sanity-check an uploaded GPS track. 422 on anything inconsistent."""
    try:
        points = route_codec.decode(stream.polyline)
    except ValueError as exc:
        raise HTTPException(status_code=422, detail=f"Invalid GPS route: {exc}.") from exc
    n = len(points)
    if n < 2:
        raise HTTPException(status_code=422, detail="A GPS route needs at least two points.")
    if len(stream.times) != n:
        raise HTTPException(status_code=422, detail="GPS route times do not match its points.")
    for arr, name in ((stream.altitudes, "altitudes"), (stream.heart_rates, "heart rates")):
        if arr is not None and len(arr) != n:
            raise HTTPException(status_code=422, detail=f"GPS route {name} do not match its points.")
    if any(t < 0 for t in stream.times) or any(b < a for a, b in zip(stream.times, stream.times[1:])):
        raise HTTPException(status_code=422, detail="GPS route times must start at 0 and never go back.")
    # Elapsed time includes pauses, so the track can't be longer than the activity (+1 min slack).
    if duration_seconds and stream.times[-1] > duration_seconds + 60:
        raise HTTPException(status_code=422, detail="GPS route is longer than the activity.")
    return points


def _streak_stats(dates_set: set[date], today: date) -> tuple[int, int]:
    if not dates_set:
        return 0, 0
    current = 0
    cursor = today if today in dates_set else today - timedelta(days=1)
    while cursor in dates_set:
        current += 1
        cursor -= timedelta(days=1)

    ordered = sorted(dates_set)
    longest = 1
    run = 1
    for i in range(1, len(ordered)):
        if (ordered[i] - ordered[i - 1]).days == 1:
            run += 1
            if run > longest:
                longest = run
        else:
            run = 1
    return current, longest


# The same session told by two apps rarely agrees on the exact type.
_SPORT_FAMILY = {"jogging": "running", "hiking": "walking", "hiit": "strength", "custom": "strength"}


def _family(activity_type: str) -> str:
    return _SPORT_FAMILY.get(activity_type, activity_type)


def _no_future_day(day: Optional[date]) -> None:
    # One day of slack for time zones ahead of the server; anything later is a future log.
    if day is not None and day > user_today() + timedelta(days=1):
        raise HTTPException(status_code=422, detail="You can't log food or water for a future date.")


class PersonalFitnessService:
    def __init__(self, db: Session, user_id: str):
        self.db = db
        self.user_id = user_id

    def _recommended_calories(
        self,
        *,
        age: Optional[int],
        gender: Optional[str],
        weight_kg: Optional[float],
        height_cm: Optional[float],
        activity_level: str,
        goal: str,
    ) -> Optional[int]:
        if age and weight_kg and height_cm:
            calc = compute_mifflin_st_jeor(
                age=age,
                gender=gender,
                weight_kg=weight_kg,
                height_cm=height_cm,
                activity_level=activity_level,
                goal=goal,
            )
            return int(calc["daily_calorie_target"])
        return None

    def get_or_default_profile(self) -> dict[str, Any]:
        row = self.db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == self.user_id).first()
        if not row:
            return {
                "user_id": self.user_id,
                "display_name": None,
                "age": None,
                "gender": None,
                "activity_level": "moderately_active",
                "goal": "general_fitness",
                "experience": "beginner",
                "preferred_activities": ["strength"],
                "available_equipment": ["bodyweight"],
                "preferred_days": [0, 2, 4],
                "workout_days_per_week": 3,
                "workout_duration_minutes": 45,
                "weight_kg": None,
                "height_cm": None,
                "daily_step_goal": 10000,
                "daily_water_goal_ml": 2500,
                "daily_calorie_goal": None,
                "recommended_calories": None,
                "onboarding_completed": False,
                "reminder_settings": ReminderSettings().model_dump(),
                "measurements_private": True,
                "training_day_targets": False,
                "weekly_schedule": {},
                "updated_at": None,
            }
        return self._profile_out(row)

    def upsert_profile(self, data: PersonalProfileUpdate) -> dict[str, Any]:
        row = self.db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == self.user_id).first()
        is_new = row is None
        if not row:
            row = PersonalFitnessProfile(user_id=self.user_id)
            self.db.add(row)
        # Screens save one setting at a time (step goal, reminders). Only fields the client actually
        # sent are applied, so changing the step goal no longer wipes weight, height or water goal.
        # A brand-new profile still gets every default.
        sent = data.model_fields_set

        def given(field: str) -> bool:
            return is_new or field in sent

        if data.display_name is not None:
            row.display_name = data.display_name.strip() or None
        if data.age is not None:
            row.age = data.age
        if data.gender is not None:
            row.gender = data.gender
        if given("activity_level"):
            row.activity_level = data.activity_level
        if given("goal"):
            row.goal = data.goal
        if given("experience"):
            row.experience = data.experience
        if given("preferred_activities"):
            row.preferred_activities = json.dumps(data.preferred_activities)
        if given("available_equipment"):
            row.available_equipment = json.dumps(data.available_equipment)
        if given("preferred_days"):
            row.preferred_days = json.dumps(sorted({d for d in data.preferred_days if 0 <= d <= 6}))
        if given("workout_days_per_week"):
            row.workout_days_per_week = data.workout_days_per_week
        if given("workout_duration_minutes"):
            row.workout_duration_minutes = data.workout_duration_minutes
        if given("weight_kg"):
            row.weight_kg = data.weight_kg
        if given("height_cm"):
            row.height_cm = data.height_cm
        if given("daily_step_goal"):
            row.daily_step_goal = data.daily_step_goal
        if given("daily_water_goal_ml"):
            row.daily_water_goal_ml = data.daily_water_goal_ml
        if data.daily_calorie_goal is not None:
            row.daily_calorie_goal = data.daily_calorie_goal
        if data.onboarding_completed is not None:
            row.onboarding_completed = data.onboarding_completed
        else:
            row.onboarding_completed = True
        if data.reminder_settings is not None:
            row.reminder_settings_json = json.dumps(data.reminder_settings.model_dump())
        if given("measurements_private"):
            row.measurements_private = data.measurements_private
        if data.training_day_targets is not None:
            row.training_day_targets = data.training_day_targets
        if data.weekly_schedule is not None:
            row.weekly_schedule_json = json.dumps(data.weekly_schedule)
        self.db.commit()
        self.db.refresh(row)
        return self._profile_out(row)

    def _profile_out(self, row: PersonalFitnessProfile) -> dict[str, Any]:
        reminders = ReminderSettings(**_json_loads_dict(row.reminder_settings_json)).model_dump()
        rec_cal = self._recommended_calories(
            age=row.age,
            gender=row.gender,
            weight_kg=row.weight_kg,
            height_cm=row.height_cm,
            activity_level=row.activity_level or "moderately_active",
            goal=row.goal,
        )
        return {
            "user_id": row.user_id,
            "display_name": row.display_name,
            "age": row.age,
            "gender": row.gender,
            "activity_level": row.activity_level or "moderately_active",
            "goal": row.goal,
            "experience": row.experience,
            "preferred_activities": _json_loads_list(row.preferred_activities),
            "available_equipment": _json_loads_list(row.available_equipment),
            "preferred_days": _json_loads_list(row.preferred_days),
            "workout_days_per_week": row.workout_days_per_week,
            "workout_duration_minutes": row.workout_duration_minutes,
            "weight_kg": row.weight_kg,
            "height_cm": row.height_cm,
            "daily_step_goal": row.daily_step_goal or 10000,
            "daily_water_goal_ml": row.daily_water_goal_ml or 2500,
            "daily_calorie_goal": row.daily_calorie_goal,
            "recommended_calories": rec_cal,
            "onboarding_completed": bool(row.onboarding_completed),
            "reminder_settings": reminders,
            "measurements_private": row.measurements_private,
            "training_day_targets": bool(row.training_day_targets),
            "weekly_schedule": _json_loads_dict(row.weekly_schedule_json),
            "updated_at": row.updated_at,
        }

    # ── Workout Plans ────────────────────────────────────────────────────

    def list_plans(self, include_archived: bool = False) -> list[dict[str, Any]]:
        q = self.db.query(PersonalWorkoutPlan).filter(PersonalWorkoutPlan.user_id == self.user_id)
        if not include_archived:
            q = q.filter(PersonalWorkoutPlan.is_archived == False)
        rows = q.order_by(PersonalWorkoutPlan.updated_at.desc()).limit(200).all()
        return [self._plan_out(r) for r in rows]

    def create_plan(self, data: PersonalPlanCreate) -> dict[str, Any]:
        if data.client_ref:
            existing = (
                self.db.query(PersonalWorkoutPlan)
                .filter(
                    PersonalWorkoutPlan.user_id == self.user_id,
                    PersonalWorkoutPlan.client_ref == data.client_ref,
                )
                .first()
            )
            if existing:
                return self._plan_out(existing)
        row = PersonalWorkoutPlan(
            user_id=self.user_id,
            title=data.title.strip(),
            description=(data.description or "").strip() or None,
            goal=data.goal,
            days_json=json.dumps([d.model_dump() for d in data.days]),
            client_ref=data.client_ref,
        )
        self.db.add(row)
        self.db.commit()
        self.db.refresh(row)
        return self._plan_out(row)

    def update_plan(self, plan_id: str, data: PersonalPlanUpdate) -> dict[str, Any]:
        row = (
            self.db.query(PersonalWorkoutPlan)
            .filter(PersonalWorkoutPlan.id == plan_id, PersonalWorkoutPlan.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Workout plan not found.")
        if data.title is not None:
            row.title = data.title.strip()
        if data.description is not None:
            row.description = data.description.strip() or None
        if data.goal is not None:
            row.goal = data.goal
        if data.days is not None:
            row.days_json = json.dumps([d.model_dump() for d in data.days])
        if data.is_archived is not None:
            row.is_archived = data.is_archived
        self.db.commit()
        self.db.refresh(row)
        return self._plan_out(row)

    def delete_plan(self, plan_id: str) -> dict[str, str]:
        row = (
            self.db.query(PersonalWorkoutPlan)
            .filter(PersonalWorkoutPlan.id == plan_id, PersonalWorkoutPlan.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Workout plan not found.")
        row.is_archived = True
        self.db.commit()
        return {"status": "archived", "id": plan_id}

    def _plan_out(self, row: PersonalWorkoutPlan) -> dict[str, Any]:
        return {
            "id": row.id,
            "user_id": row.user_id,
            "title": row.title,
            "description": row.description,
            "goal": row.goal,
            "days": _json_loads_list(row.days_json),
            "is_archived": row.is_archived,
            "client_ref": row.client_ref,
            "created_at": row.created_at,
            "updated_at": row.updated_at,
        }

    # ── Activities & Offline Sync & Privacy ──────────────────────────────

    def list_activities(self, days: int = 90, activity_type: Optional[str] = None) -> list[dict[str, Any]]:
        since = user_today() - timedelta(days=max(1, min(days, 365)))
        q = self.db.query(PersonalActivitySession).filter(
            PersonalActivitySession.user_id == self.user_id,
            PersonalActivitySession.performed_on >= since,
        )
        if activity_type:
            q = q.filter(PersonalActivitySession.activity_type == activity_type)
        rows = q.order_by(PersonalActivitySession.performed_on.desc(), PersonalActivitySession.started_at.desc()).limit(200).all()
        return [self._activity_out(r) for r in rows]

    def get_activity(self, activity_id: str) -> dict[str, Any]:
        row = (
            self.db.query(PersonalActivitySession)
            .filter(PersonalActivitySession.id == activity_id, PersonalActivitySession.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Activity not found.")
        return self._activity_out(row)

    def update_activity(self, activity_id: str, data: PersonalActivityUpdate) -> dict[str, Any]:
        row = (
            self.db.query(PersonalActivitySession)
            .filter(PersonalActivitySession.id == activity_id, PersonalActivitySession.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Activity not found.")
        if data.title is not None:
            row.title = data.title.strip()
        if data.notes is not None:
            row.notes = data.notes.strip() or None
        if data.visibility is not None:
            row.visibility = data.visibility
            row.is_private = data.visibility == "private"
        elif data.is_private is not None:
            row.is_private = data.is_private
            row.visibility = "private" if data.is_private else "followers"
        if data.hide_route_ends_m is not None:
            row.hide_route_ends_m = data.hide_route_ends_m
        if data.shoe_id is not None:
            row.shoe_id = self._own_shoe_id(data.shoe_id)
        if data.clear_route:
            meta = _json_loads_dict(row.metadata_json)
            meta.pop("route_points", None)
            meta["route_deleted"] = True
            row.metadata_json = json.dumps(meta)
            row.summary_polyline = None
            self._delete_stream(row.id)
        self.db.commit()
        self.db.refresh(row)
        return self._activity_out(row)

    def delete_activity(self, activity_id: str) -> dict[str, str]:
        row = (
            self.db.query(PersonalActivitySession)
            .filter(PersonalActivitySession.id == activity_id, PersonalActivitySession.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Activity not found.")
        self._delete_stream(row.id)  # SQLite doesn't enforce ON DELETE CASCADE
        self.db.delete(row)
        self.db.commit()
        return {"status": "deleted", "id": activity_id}

    def log_activity(self, data: PersonalActivityCreate) -> tuple[dict[str, Any], bool]:
        if data.client_ref:
            existing = (
                self.db.query(PersonalActivitySession)
                .filter(
                    PersonalActivitySession.user_id == self.user_id,
                    PersonalActivitySession.client_ref == data.client_ref,
                )
                .first()
            )
            if existing:
                return self._activity_out(existing), True

        sets_payload = [s.model_dump() for s in data.sets]
        volume_kg = compute_sets_volume_kg(sets_payload)
        started = data.started_at or _utcnow_naive()
        if started.tzinfo is not None:
            started = started.astimezone(timezone.utc).replace(tzinfo=None)
        completed = data.completed_at
        if completed and completed.tzinfo is not None:
            completed = completed.astimezone(timezone.utc).replace(tzinfo=None)
        performed = data.performed_on or user_date(started)
        if data.source in ("health", "import"):
            twin = self._overlapping(data.activity_type, started, data.duration_seconds)
            if twin:
                return self._activity_out(twin), True

        avg_pace = data.avg_pace_sec_per_km
        if avg_pace is None and data.distance_meters and data.distance_meters > 0 and data.duration_seconds > 0:
            avg_pace = round(data.duration_seconds / (data.distance_meters / 1000.0))

        avg_speed = data.avg_speed_kmh
        if avg_speed is None and data.distance_meters and data.distance_meters > 0 and data.duration_seconds > 0:
            avg_speed = round((data.distance_meters / 1000.0) / (data.duration_seconds / 3600.0), 2)

        points = _validated_stream(data.stream, data.duration_seconds) if data.stream else None
        visibility = data.visibility or ("private" if data.is_private else "followers")
        best_efforts = self._validated_best_efforts(data, points)

        row = PersonalActivitySession(
            user_id=self.user_id,
            plan_id=data.plan_id,
            assignment_id=data.assignment_id,
            activity_type=data.activity_type,
            title=data.title.strip(),
            performed_on=performed,
            started_at=started,
            completed_at=completed or started + timedelta(seconds=data.duration_seconds),
            duration_seconds=data.duration_seconds,
            distance_meters=data.distance_meters,
            laps=data.laps,
            avg_speed_kmh=avg_speed,
            avg_pace_sec_per_km=avg_pace,
            session_type=(data.session_type or "").strip() or None,
            calories_kcal=data.calories_kcal,
            total_volume_kg=volume_kg,
            sets_json=json.dumps(sets_payload) if sets_payload else None,
            metadata_json=json.dumps(data.metadata) if data.metadata else None,
            notes=(data.notes or "").strip() or None,
            is_private=visibility == "private",
            client_ref=data.client_ref,
            moving_seconds=data.moving_seconds,
            elevation_gain_m=data.elevation_gain_m,
            max_speed_kmh=data.max_speed_kmh,
            best_pace_sec_per_km=data.best_pace_sec_per_km,
            avg_heart_rate=data.avg_heart_rate,
            max_heart_rate=data.max_heart_rate,
            visibility=visibility,
            hide_route_ends_m=data.hide_route_ends_m,
            # The map line is derived here, never trusted from the client: ~5 m tolerance keeps
            # a 10 km run around 150–300 points.
            summary_polyline=route_codec.encode(route_codec.simplify(points, 5.0)) if points else None,
            splits_json=json.dumps([sp.model_dump() for sp in data.splits]) if data.splits else None,
            best_efforts_json=json.dumps(best_efforts) if best_efforts else None,
            source=data.source or ("gps" if points else None),
            shoe_id=self._own_shoe_id(data.shoe_id),
        )
        self.db.add(row)
        if points:
            self.db.flush()
            self.db.add(PersonalActivityStream(
                activity_id=row.id,
                user_id=self.user_id,
                polyline=data.stream.polyline,
                times_json=json.dumps(data.stream.times),
                altitudes_json=json.dumps(data.stream.altitudes) if data.stream.altitudes is not None else None,
                heart_rates_json=json.dumps(data.stream.heart_rates) if data.stream.heart_rates is not None else None,
                point_count=len(points),
            ))
        self.db.commit()
        self.db.refresh(row)
        return self._activity_out(row), False

    def _overlapping(self, activity_type: str, started: datetime, seconds: int) -> Optional[PersonalActivitySession]:
        """A session already here that covers the same time: the phone recorded it and the watch did too."""
        ended = started + timedelta(seconds=seconds)
        rows = (
            self.db.query(PersonalActivitySession)
            .filter(
                PersonalActivitySession.user_id == self.user_id,
                PersonalActivitySession.started_at > started - timedelta(days=1),
                PersonalActivitySession.started_at < max(ended, started + timedelta(minutes=2)),
            )
            .all()
        )
        for r in rows:
            if _family(r.activity_type) != _family(activity_type):
                continue
            r_end = r.started_at + timedelta(seconds=r.duration_seconds or 0)
            shared = (min(ended, r_end) - max(started, r.started_at)).total_seconds()
            shorter = min(seconds, r.duration_seconds or 0)
            if (shorter > 0 and shared >= 0.5 * shorter) or abs((r.started_at - started).total_seconds()) < 120:
                return r
        return None

    def _validated_best_efforts(self, data: PersonalActivityCreate, points) -> dict[str, int]:
        """Keep only known distances the activity actually covers at a believable speed.
        Records need a GPS route: manual and indoor entries never set one."""
        if not data.best_efforts or not points or (data.session_type or "").lower() == "indoor":
            return {}
        known = _BEST_EFFORT_METERS.get(data.activity_type, {})
        max_mps = _MAX_SPEED_MPS.get(data.activity_type, 12.5)
        covered = data.distance_meters or 0
        out: dict[str, int] = {}
        for key, seconds in data.best_efforts.items():
            meters = known.get(key)
            if meters is None or seconds <= 0 or meters > covered + 1 or meters / seconds > max_mps:
                continue
            out[key] = int(seconds)
        return out

    def get_activity_stream(self, activity_id: str) -> dict[str, Any]:
        """Full-resolution track. Owner only: other people get the trimmed summary polyline."""
        stream = (
            self.db.query(PersonalActivityStream)
            .filter(PersonalActivityStream.activity_id == activity_id, PersonalActivityStream.user_id == self.user_id)
            .first()
        )
        if not stream:
            raise HTTPException(status_code=404, detail="This activity has no GPS route.")
        return {
            "activity_id": activity_id,
            "polyline": stream.polyline,
            "times": _json_loads_list(stream.times_json),
            "altitudes": json.loads(stream.altitudes_json) if stream.altitudes_json else None,
            "heart_rates": json.loads(stream.heart_rates_json) if stream.heart_rates_json else None,
            "point_count": stream.point_count,
        }

    def _delete_stream(self, activity_id: str) -> None:
        self.db.query(PersonalActivityStream).filter(
            PersonalActivityStream.activity_id == activity_id,
            PersonalActivityStream.user_id == self.user_id,
        ).delete(synchronize_session=False)

    def sync_activities(self, sessions: list[PersonalActivityCreate]) -> dict[str, Any]:
        synced: list[dict[str, Any]] = []
        deduplicated = 0
        for item in sessions:
            out, reused = self.log_activity(item)
            if reused:
                deduplicated += 1
            synced.append(out)
        return {"synced_count": len(synced) - deduplicated, "deduplicated_count": deduplicated, "items": synced}

    def previous_exercise_sets(self, exercise_key: str) -> dict[str, Any]:
        rows = (
            self.db.query(PersonalActivitySession)
            .filter(
                PersonalActivitySession.user_id == self.user_id,
                PersonalActivitySession.sets_json.isnot(None),
            )
            .order_by(PersonalActivitySession.performed_on.desc(), PersonalActivitySession.started_at.desc())
            .limit(40)
            .all()
        )
        key_lower = exercise_key.strip().lower()
        for row in rows:
            sets = _json_loads_list(row.sets_json)
            matched = [
                s
                for s in sets
                if s.get("completed") is not False
                and (
                    str(s.get("exercise_id") or "").lower() == key_lower
                    or str(s.get("exercise_name") or "").strip().lower() == key_lower
                )
            ]
            if matched:
                best_weight = max((float(s.get("weight_kg") or 0) for s in matched), default=0.0)
                best_reps = max((int(s.get("reps") or 0) for s in matched), default=0)
                return {
                    "found": True,
                    "exercise": exercise_key,
                    "performed_on": row.performed_on.isoformat(),
                    "session_title": row.title,
                    "best_weight_kg": best_weight,
                    "best_reps": best_reps,
                    "total_volume_kg": compute_sets_volume_kg(matched),
                    "sets": matched,
                }
        return {"found": False, "exercise": exercise_key, "sets": []}

    def _activity_out(self, row: PersonalActivitySession) -> dict[str, Any]:
        return {
            "id": row.id,
            "user_id": row.user_id,
            "plan_id": row.plan_id,
            "assignment_id": row.assignment_id,
            "activity_type": row.activity_type,
            "title": row.title,
            "performed_on": row.performed_on,
            # Stored as naive UTC. Sent with the offset, or phones read them as their own local time.
            "started_at": as_utc(row.started_at),
            "completed_at": as_utc(row.completed_at),
            "duration_seconds": row.duration_seconds,
            "distance_meters": row.distance_meters,
            "laps": row.laps,
            "avg_speed_kmh": row.avg_speed_kmh,
            "avg_pace_sec_per_km": row.avg_pace_sec_per_km,
            "session_type": row.session_type,
            "calories_kcal": row.calories_kcal,
            "total_volume_kg": row.total_volume_kg or 0.0,
            "sets": _json_loads_list(row.sets_json),
            "metadata": _json_loads_dict(row.metadata_json),
            "notes": row.notes,
            "is_private": bool(row.is_private) if row.is_private is not None else True,
            "client_ref": row.client_ref,
            "created_at": as_utc(row.created_at),
            "moving_seconds": row.moving_seconds,
            "elevation_gain_m": row.elevation_gain_m,
            "max_speed_kmh": row.max_speed_kmh,
            "best_pace_sec_per_km": row.best_pace_sec_per_km,
            "avg_heart_rate": row.avg_heart_rate,
            "max_heart_rate": row.max_heart_rate,
            "visibility": row.visibility or ("private" if row.is_private else "followers"),
            "hide_route_ends_m": row.hide_route_ends_m if row.hide_route_ends_m is not None else 200,
            "summary_polyline": row.summary_polyline,
            "splits": _json_loads_list(row.splits_json),
            "best_efforts": _json_loads_dict(row.best_efforts_json),
            "source": row.source,
            # A summary line is only stored alongside a stream, so no extra query per row.
            "has_stream": row.summary_polyline is not None,
            "shoe_id": row.shoe_id,
        }

    # ── Shoes ────────────────────────────────────────────────────────────

    def _own_shoe_id(self, shoe_id: Optional[str]) -> Optional[str]:
        """The id if it is this person's shoe, else None. A run is never refused over its shoe."""
        if not shoe_id:
            return None
        found = self.db.query(PersonalShoe.id).filter(
            PersonalShoe.id == shoe_id, PersonalShoe.user_id == self.user_id).first()
        return found[0] if found else None

    def list_shoes(self) -> list[dict[str, Any]]:
        shoes = (
            self.db.query(PersonalShoe)
            .filter(PersonalShoe.user_id == self.user_id)
            .order_by(PersonalShoe.is_archived, PersonalShoe.created_at.desc())
            .all()
        )
        used = {
            shoe_id: (runs, metres or 0)
            for shoe_id, runs, metres in self.db.query(
                PersonalActivitySession.shoe_id,
                func.count(PersonalActivitySession.id),
                func.sum(PersonalActivitySession.distance_meters),
            )
            .filter(PersonalActivitySession.user_id == self.user_id, PersonalActivitySession.shoe_id.isnot(None))
            .group_by(PersonalActivitySession.shoe_id)
        }
        return [
            {
                "id": s.id,
                "name": s.name,
                "start_km": s.start_km or 0.0,
                "total_km": round((s.start_km or 0.0) + used.get(s.id, (0, 0))[1] / 1000, 1),
                "runs": used.get(s.id, (0, 0))[0],
                "is_archived": bool(s.is_archived),
            }
            for s in shoes
        ]

    def _shoe_out(self, shoe_id: str) -> dict[str, Any]:
        return next(s for s in self.list_shoes() if s["id"] == shoe_id)

    def add_shoe(self, data: PersonalShoeCreate) -> dict[str, Any]:
        name = data.name.strip()
        if not name:
            raise HTTPException(status_code=422, detail="Give your shoes a name.")
        mine = self.db.query(PersonalShoe).filter(PersonalShoe.user_id == self.user_id)
        if data.client_ref:
            existing = mine.filter(PersonalShoe.client_ref == data.client_ref).first()
            if existing:
                return self._shoe_out(existing.id)
        if mine.count() >= 100:
            raise HTTPException(status_code=409, detail="You already have 100 pairs of shoes here.")
        row = PersonalShoe(user_id=self.user_id, name=name, start_km=data.start_km, client_ref=data.client_ref)
        self.db.add(row)
        self.db.commit()
        return self._shoe_out(row.id)

    def update_shoe(self, shoe_id: str, data: PersonalShoeUpdate) -> dict[str, Any]:
        row = self.db.query(PersonalShoe).filter(
            PersonalShoe.id == shoe_id, PersonalShoe.user_id == self.user_id).first()
        if not row:
            raise HTTPException(status_code=404, detail="Shoes not found.")
        if data.name is not None and data.name.strip():
            row.name = data.name.strip()
        if data.start_km is not None:
            row.start_km = data.start_km
        if data.is_archived is not None:
            row.is_archived = data.is_archived
        self.db.commit()
        return self._shoe_out(shoe_id)

    # ── Measurements ─────────────────────────────────────────────────────

    def list_measurements(self, metric: Optional[str] = None, days: int = 180) -> list[dict[str, Any]]:
        since = user_today() - timedelta(days=max(1, min(days, 730)))
        q = self.db.query(PersonalMeasurement).filter(
            PersonalMeasurement.user_id == self.user_id,
            PersonalMeasurement.voided_at.is_(None),
            PersonalMeasurement.measured_on >= since,
        )
        if metric:
            q = q.filter(PersonalMeasurement.metric == metric)
        rows = q.order_by(PersonalMeasurement.measured_on.desc(), PersonalMeasurement.created_at.desc()).limit(250).all()
        return [self._measurement_out(r) for r in rows]

    def add_measurement(self, data: PersonalMeasurementCreate) -> dict[str, Any]:
        row = PersonalMeasurement(
            user_id=self.user_id,
            measured_on=data.measured_on or user_today(),
            metric=data.metric.strip().lower(),
            value=round(float(data.value), 2),
            unit=data.unit.strip(),
            notes=(data.notes or "").strip() or None,
        )
        self.db.add(row)
        self._sync_profile_body_metric(row.metric, row.value)
        self.db.commit()
        self.db.refresh(row)
        return self._measurement_out(row)

    def update_measurement(self, measurement_id: str, data: PersonalMeasurementUpdate) -> dict[str, Any]:
        row = (
            self.db.query(PersonalMeasurement)
            .filter(
                PersonalMeasurement.id == measurement_id,
                PersonalMeasurement.user_id == self.user_id,
                PersonalMeasurement.voided_at.is_(None),
            )
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Measurement not found.")
        if data.measured_on is not None:
            row.measured_on = data.measured_on
        if data.value is not None:
            row.value = round(float(data.value), 2)
        if data.unit is not None:
            row.unit = data.unit.strip()
        if data.notes is not None:
            row.notes = data.notes.strip() or None
        self._sync_profile_body_metric(row.metric, row.value)
        self.db.commit()
        self.db.refresh(row)
        return self._measurement_out(row)

    def _sync_profile_body_metric(self, metric: str, value: float) -> None:
        if metric in ("weight", "body_weight", "weight_kg"):
            profile = self.db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == self.user_id).first()
            if profile:
                profile.weight_kg = value
        elif metric in ("height", "height_cm"):
            profile = self.db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == self.user_id).first()
            if profile:
                profile.height_cm = value

    def delete_measurement(self, measurement_id: str) -> dict[str, str]:
        row = (
            self.db.query(PersonalMeasurement)
            .filter(
                PersonalMeasurement.id == measurement_id,
                PersonalMeasurement.user_id == self.user_id,
                PersonalMeasurement.voided_at.is_(None),
            )
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Measurement not found.")
        row.voided_at = _utcnow_naive()
        self.db.commit()
        return {"status": "deleted", "id": measurement_id}

    def _measurement_out(self, row: PersonalMeasurement) -> dict[str, Any]:
        return {
            "id": row.id,
            "measured_on": row.measured_on,
            "metric": row.metric,
            "value": row.value,
            "unit": row.unit,
            "notes": row.notes,
            "created_at": row.created_at,
        }

    # ── Nutrition, Food Database, Custom Meals & Water ───────────────────

    def _ensure_food_catalog(self) -> None:
        # Seeds the first time, and again whenever a release adds dishes (idempotent by slug).
        have = (
            self.db.query(func.count(PersonalFoodItem.id))
            .filter(PersonalFoodItem.user_id.is_(None), PersonalFoodItem.slug.isnot(None))
            .scalar()
        )
        if (have or 0) < len(CURATED_FOODS):
            seed_food_catalog(self.db)

    def _usual_amounts(self, rows: list[PersonalFoodItem]) -> dict[str, dict[str, Any]]:
        """How much of each food this person logged last time, as servings of the catalogue food."""
        foods = {r.id: r for r in rows if (r.calories or 0) > 0}
        if not foods:
            return {}
        logs = (
            self.db.query(PersonalFoodLog)
            .filter(
                PersonalFoodLog.user_id == self.user_id,
                PersonalFoodLog.food_item_id.in_(foods),
                PersonalFoodLog.unit != QUICK_ADD_UNIT,
                PersonalFoodLog.calories > 0,
            )
            .order_by(PersonalFoodLog.created_at.desc(), PersonalFoodLog.id.desc())
            .limit(500)
            .all()
        )
        usual: dict[str, dict[str, Any]] = {}
        for log in logs:
            if log.food_item_id not in usual:
                usual[log.food_item_id] = {
                    "servings": round(log.calories / foods[log.food_item_id].calories, 4),
                    "quantity": log.quantity,
                    "unit": log.unit,
                }
        return usual

    def _food_out(self, row: PersonalFoodItem, usual: Optional[dict[str, Any]] = None) -> dict[str, Any]:
        photo = food_photo(row.name) if row.user_id is None else None
        shown = {"name": row.name, "category": row.category, "serving_label": row.serving_label,
                 "serving_grams": row.serving_grams, "unit_type": row.unit_type}
        return {
            "image_url": photo["url"] if photo else None,
            "image_credit": photo["credit"] if photo else None,
            "image_source": photo["source"] if photo else None,
            "portions": portions_for(shown) if row.user_id is None else [],
            "usual": usual,
            "cooking_fat": row.user_id is None and adds_cooking_fat(row.name, row.category),
            "id": row.id,
            "user_id": row.user_id,
            "is_custom": row.user_id is not None,
            "name": row.name,
            "region": row.region,
            "category": row.category,
            "serving_label": row.serving_label,
            "serving_grams": row.serving_grams,
            "unit_type": row.unit_type,
            "calories": row.calories,
            "protein_g": row.protein_g,
            "carbs_g": row.carbs_g,
            "fat_g": row.fat_g,
            "fiber_g": row.fiber_g,
            "source": row.source,
            "is_estimated": bool(row.is_estimated),
            "emoji": food_emoji(row.name, row.category),
            "image_data": row.image_data,
            "barcode": row.barcode,
        }

    def food_by_barcode(self, code: str) -> dict[str, Any]:
        found = barcode_food.lookup(self.db, self.user_id, code.strip())
        return found if isinstance(found, dict) else self._food_out(found, self._usual_amounts([found]).get(found.id))

    def search_foods(
        self,
        *,
        search: Optional[str] = None,
        region: Optional[str] = None,
        category: Optional[str] = None,
        custom_only: bool = False,
        limit: int = 80,
        sort: Optional[str] = None,
    ) -> list[dict[str, Any]]:
        self._ensure_food_catalog()
        q = self.db.query(PersonalFoodItem).filter(PersonalFoodItem.is_archived == False)
        if custom_only:
            q = q.filter(PersonalFoodItem.user_id == self.user_id)
        else:
            q = q.filter(or_(PersonalFoodItem.user_id.is_(None), PersonalFoodItem.user_id == self.user_id))
        words = [w for w in (search or "").strip().lower().replace(",", " ").split() if w][:5]
        if words:
            # Every typed word must match the name (or one of its known local spellings).
            clauses = []
            for w in words:
                options = {w, *SEARCH_ALIASES.get(w, "").split()}
                clauses.append(or_(*[func.lower(PersonalFoodItem.name).like(f"%{o}%") for o in options]))
            q = q.filter(and_(*clauses))
        if category:
            q = q.filter(PersonalFoodItem.category == category.strip().lower())
        base = q
        if region:
            q = q.filter(PersonalFoodItem.region == region.strip().lower())
        cap = max(1, min(limit, 200))
        # Searches fetch generously so the exact dish isn't cut off before ranking.
        fetch = max(cap * 3, 200) if words else cap * 3
        rows = q.order_by(PersonalFoodItem.user_id.desc(), PersonalFoodItem.name.asc()).limit(fetch).all()
        if words and region and not rows:
            # Searching inside one cuisine found nothing: look everywhere rather than say "no dish".
            rows = base.order_by(PersonalFoodItem.user_id.desc(), PersonalFoodItem.name.asc()).limit(cap * 3).all()
        if words:
            first = words[0]

            typed = " ".join(words)

            def rank(r: PersonalFoodItem) -> tuple:
                n = r.name.lower()
                # The dish itself before its variants: "sambar" -> "Sambar (Toor Dal & Veg)" ahead of
                # "Sambar Vada", which matters most for photo scans that log the first match.
                base = n.split(" (")[0].strip()
                return (r.user_id is None, base != typed, not n.startswith(first), first not in n.split(), len(n))

            rows.sort(key=rank)
        if sort == "protein":
            # Most protein per calorie first: what to eat when protein is short today.
            rows = q.all()
            rows = [r for r in rows if (r.calories or 0) > 0 and (r.protein_g or 0) >= 5]
            rows.sort(key=lambda r: (-(r.protein_g / r.calories), r.name))
        rows = rows[:cap]
        usual = self._usual_amounts(rows)
        return [self._food_out(r, usual.get(r.id)) for r in rows]

    def create_custom_food(self, data: PersonalFoodItemCreate) -> dict[str, Any]:
        row = PersonalFoodItem(
            user_id=self.user_id,
            name=data.name.strip(),
            region=data.region.strip().lower() or "custom",
            category=data.category.strip().lower() or "meal",
            serving_label=data.serving_label.strip(),
            serving_grams=round(data.serving_grams, 1),
            unit_type=data.unit_type,
            calories=round(data.calories, 1),
            protein_g=round(data.protein_g, 1),
            carbs_g=round(data.carbs_g, 1),
            fat_g=round(data.fat_g, 1),
            fiber_g=round(data.fiber_g, 1),
            source="User Custom Food",
            is_estimated=False,
            image_data=data.image_data,
            barcode=data.barcode,
        )
        self.db.add(row)
        self.db.commit()
        self.db.refresh(row)
        return self._food_out(row)

    def delete_custom_food(self, food_id: str) -> dict[str, str]:
        row = (
            self.db.query(PersonalFoodItem)
            .filter(PersonalFoodItem.id == food_id, PersonalFoodItem.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Custom food not found.")
        row.is_archived = True
        self.db.commit()
        return {"status": "deleted", "id": food_id}

    def list_meal_templates(self) -> list[dict[str, Any]]:
        rows = (
            self.db.query(PersonalMealTemplate)
            .filter(PersonalMealTemplate.user_id == self.user_id, PersonalMealTemplate.is_archived == False)
            .order_by(PersonalMealTemplate.updated_at.desc())
            .limit(100)
            .all()
        )
        return [self._meal_template_out(r) for r in rows]

    def create_meal_template(self, data: PersonalMealTemplateCreate) -> dict[str, Any]:
        items = [it.model_dump() for it in data.items]
        row = PersonalMealTemplate(
            user_id=self.user_id,
            name=data.name.strip(),
            meal_slot=data.meal_slot,
            items_json=json.dumps(items),
            total_calories=round(sum(i["calories"] * i["quantity"] for i in items), 1),
            total_protein_g=round(sum(i["protein_g"] * i["quantity"] for i in items), 1),
            total_carbs_g=round(sum(i["carbs_g"] * i["quantity"] for i in items), 1),
            total_fat_g=round(sum(i["fat_g"] * i["quantity"] for i in items), 1),
            notes=(data.notes or "").strip() or None,
            kind=data.kind,
            servings=round(data.servings, 2) if data.kind == "recipe" else 1.0,
            image_data=data.image_data,
        )
        self.db.add(row)
        self.db.commit()
        self.db.refresh(row)
        return self._meal_template_out(row)

    def delete_meal_template(self, meal_id: str) -> dict[str, str]:
        row = (
            self.db.query(PersonalMealTemplate)
            .filter(PersonalMealTemplate.id == meal_id, PersonalMealTemplate.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Meal template not found.")
        row.is_archived = True
        self.db.commit()
        return {"status": "deleted", "id": meal_id}

    def _meal_template_out(self, row: PersonalMealTemplate) -> dict[str, Any]:
        items = _json_loads_list(row.items_json)
        for it in items:
            if isinstance(it, dict):
                it.setdefault("emoji", food_emoji(it.get("food_name")))
        servings = float(row.servings or 1.0) if (row.kind or "meal") == "recipe" else 1.0
        first = next((it for it in items if isinstance(it, dict)), {})
        return {
            "id": row.id,
            "name": row.name,
            "meal_slot": row.meal_slot,
            "kind": row.kind or "meal",
            "servings": servings,
            "items": items,
            "total_calories": row.total_calories,
            "total_protein_g": row.total_protein_g,
            "total_carbs_g": row.total_carbs_g,
            "total_fat_g": row.total_fat_g,
            "per_serving": {
                "calories": round(row.total_calories / servings, 1),
                "protein_g": round(row.total_protein_g / servings, 1),
                "carbs_g": round(row.total_carbs_g / servings, 1),
                "fat_g": round(row.total_fat_g / servings, 1),
            },
            "emoji": food_emoji(row.name) if food_emoji(row.name) != "🍽️" else first.get("emoji", "🍱"),
            "image_data": row.image_data,
            "notes": row.notes,
            "created_at": row.created_at,
        }

    def log_meal_template(self, meal_id: str, data: PersonalMealLogRequest) -> list[dict[str, Any]]:
        """Logs a saved meal, a recipe serving or a whole day plan into the diary in one go.

        Meals and recipes become one diary entry (recipes scaled to the servings eaten); a day plan
        logs each item into its own slot. Repeating the same `client_ref` logs nothing twice.
        """
        row = (
            self.db.query(PersonalMealTemplate)
            .filter(
                PersonalMealTemplate.id == meal_id,
                PersonalMealTemplate.user_id == self.user_id,
                PersonalMealTemplate.is_archived == False,
            )
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Meal not found.")
        meal = self._meal_template_out(row)
        ref = data.client_ref or f"tpl-{meal_id[:12]}-{datetime.now(timezone.utc).timestamp():.0f}"
        logs: list[dict[str, Any]] = []
        if meal["kind"] == "day_plan":
            for i, it in enumerate(meal["items"]):
                if not isinstance(it, dict):
                    continue
                q = float(it.get("quantity") or 1) * data.servings
                logs.append(self.log_food(PersonalFoodLogCreate(
                    logged_on=data.logged_on,
                    meal_slot=it.get("meal_slot") or row.meal_slot,
                    food_item_id=it.get("food_item_id"),
                    food_name=str(it.get("food_name") or "Food")[:160],
                    quantity=round(q, 2),
                    unit=str(it.get("unit") or "serving")[:32],
                    calories=round(float(it.get("calories") or 0) * q, 1),
                    protein_g=round(float(it.get("protein_g") or 0) * q, 1),
                    carbs_g=round(float(it.get("carbs_g") or 0) * q, 1),
                    fat_g=round(float(it.get("fat_g") or 0) * q, 1),
                    notes=f"From plan: {row.name}"[:400],
                    client_ref=f"{ref}-{i}"[:80],
                )))
            return logs
        per = meal["per_serving"]
        logs.append(self.log_food(PersonalFoodLogCreate(
            logged_on=data.logged_on,
            meal_slot=data.meal_slot or row.meal_slot,
            food_name=row.name[:160],
            quantity=data.servings,
            unit="serving" if meal["kind"] == "recipe" else "meal",
            calories=round(per["calories"] * data.servings, 1),
            protein_g=round(per["protein_g"] * data.servings, 1),
            carbs_g=round(per["carbs_g"] * data.servings, 1),
            fat_g=round(per["fat_g"] * data.servings, 1),
            notes=("Recipe: " if meal["kind"] == "recipe" else "Saved meal: ") + row.name[:380],
            client_ref=ref[:80],
        )))
        return logs

    def log_food(self, data: PersonalFoodLogCreate) -> dict[str, Any]:
        _no_future_day(getattr(data, "logged_on", None))
        if data.client_ref:
            existing = (
                self.db.query(PersonalFoodLog)
                .filter(PersonalFoodLog.user_id == self.user_id, PersonalFoodLog.client_ref == data.client_ref)
                .first()
            )
            if existing:
                return self._food_log_out(existing)
        row = PersonalFoodLog(
            user_id=self.user_id,
            logged_on=data.logged_on or user_today(),
            meal_slot=data.meal_slot,
            food_item_id=data.food_item_id,
            food_name=data.food_name.strip(),
            quantity=round(data.quantity, 2),
            unit=data.unit.strip(),
            calories=round(data.calories, 1),
            protein_g=round(data.protein_g, 1),
            carbs_g=round(data.carbs_g, 1),
            fat_g=round(data.fat_g, 1),
            notes=(data.notes or "").strip() or None,
            is_estimated=data.is_estimated,
            client_ref=data.client_ref,
        )
        self.db.add(row)
        self.db.commit()
        self.db.refresh(row)
        return self._food_log_out(row)

    def import_food_days(self, data: PersonalFoodImport) -> dict[str, int]:
        """Adds meals from a MyFitnessPal export. A day already logged here is left as it is."""
        refs = {f"mfp-{e.logged_on.isoformat()}-{e.meal_slot}": e for e in data.entries}
        days = {e.logged_on for e in data.entries}
        existing = (
            self.db.query(PersonalFoodLog.logged_on, PersonalFoodLog.client_ref)
            .filter(PersonalFoodLog.user_id == self.user_id, PersonalFoodLog.logged_on.in_(days))
            .all()
        )
        have = {ref for _, ref in existing if ref}
        logged_here = {d for d, ref in existing if not (ref or "").startswith("mfp-")}
        added = already = 0
        today = user_today()
        for ref, e in refs.items():
            if ref in have or e.logged_on in logged_here or e.logged_on > today:
                already += 1
                continue
            self.db.add(PersonalFoodLog(
                user_id=self.user_id, logged_on=e.logged_on, meal_slot=e.meal_slot, food_name="From MyFitnessPal",
                quantity=1, unit=QUICK_ADD_UNIT, calories=round(e.calories, 1), protein_g=round(e.protein_g, 1),
                carbs_g=round(e.carbs_g, 1), fat_g=round(e.fat_g, 1), is_estimated=False, client_ref=ref,
            ))
            added += 1
        self.db.commit()
        return {"added": added, "skipped": already}

    def update_food_log(self, log_id: str, data: PersonalFoodLogUpdate) -> dict[str, Any]:
        row = (
            self.db.query(PersonalFoodLog)
            .filter(PersonalFoodLog.id == log_id, PersonalFoodLog.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Food entry not found.")
        if data.meal_slot is not None:
            row.meal_slot = data.meal_slot
        if data.quantity is not None:
            row.quantity = round(data.quantity, 2)
        if data.unit is not None:
            row.unit = data.unit.strip()
        if data.calories is not None:
            row.calories = round(data.calories, 1)
        if data.protein_g is not None:
            row.protein_g = round(data.protein_g, 1)
        if data.carbs_g is not None:
            row.carbs_g = round(data.carbs_g, 1)
        if data.fat_g is not None:
            row.fat_g = round(data.fat_g, 1)
        if data.notes is not None:
            row.notes = data.notes.strip() or None
        self.db.commit()
        self.db.refresh(row)
        return self._food_log_out(row)

    def delete_food_log(self, log_id: str) -> dict[str, str]:
        row = (
            self.db.query(PersonalFoodLog)
            .filter(PersonalFoodLog.id == log_id, PersonalFoodLog.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Food entry not found.")
        self.db.delete(row)
        self.db.commit()
        return {"status": "deleted", "id": log_id}

    def _food_log_out(self, row: PersonalFoodLog) -> dict[str, Any]:
        return {
            "id": row.id,
            "logged_on": row.logged_on,
            "meal_slot": row.meal_slot,
            "food_item_id": row.food_item_id,
            "food_name": row.food_name,
            "quantity": row.quantity,
            "unit": row.unit,
            "calories": row.calories,
            "protein_g": row.protein_g,
            "carbs_g": row.carbs_g,
            "fat_g": row.fat_g,
            "notes": row.notes,
            "is_estimated": bool(row.is_estimated),
            "client_ref": row.client_ref,
            "emoji": food_emoji(row.food_name),
            "created_at": row.created_at,
        }

    def log_water(self, data: PersonalWaterLogCreate) -> dict[str, Any]:
        _no_future_day(getattr(data, "logged_on", None))
        if data.client_ref:
            existing = (
                self.db.query(PersonalWaterLog)
                .filter(PersonalWaterLog.user_id == self.user_id, PersonalWaterLog.client_ref == data.client_ref)
                .first()
            )
            if existing:
                return self._water_log_out(existing)
        row = PersonalWaterLog(
            user_id=self.user_id,
            logged_on=data.logged_on or user_today(),
            amount_ml=data.amount_ml,
            client_ref=data.client_ref,
        )
        self.db.add(row)
        self.db.commit()
        self.db.refresh(row)
        return self._water_log_out(row)

    def delete_water_log(self, water_id: str) -> dict[str, str]:
        row = (
            self.db.query(PersonalWaterLog)
            .filter(PersonalWaterLog.id == water_id, PersonalWaterLog.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Water entry not found.")
        self.db.delete(row)
        self.db.commit()
        return {"status": "deleted", "id": water_id}

    def _water_log_out(self, row: PersonalWaterLog) -> dict[str, Any]:
        return {
            "id": row.id,
            "logged_on": row.logged_on,
            "amount_ml": row.amount_ml,
            "client_ref": row.client_ref,
            "created_at": row.created_at,
        }

    def calculate_calorie_targets(self, req: CalorieTargetRequest) -> dict[str, Any]:
        calc = compute_mifflin_st_jeor(
            age=req.age,
            gender=req.gender,
            weight_kg=req.weight_kg,
            height_cm=req.height_cm,
            activity_level=req.activity_level,
            goal=req.goal,
        )
        if req.save_to_profile:
            row = self.db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == self.user_id).first()
            if not row:
                row = PersonalFitnessProfile(user_id=self.user_id)
                self.db.add(row)
            row.age = req.age
            row.gender = req.gender
            row.weight_kg = req.weight_kg
            row.height_cm = req.height_cm
            row.activity_level = req.activity_level
            row.goal = req.goal
            row.daily_calorie_goal = int(calc["daily_calorie_target"])
            self.db.commit()
        return calc

    def nutrition_day(self, on: Optional[date] = None) -> dict[str, Any]:
        day = on or user_today()
        profile = self.get_or_default_profile()
        food_rows = (
            self.db.query(PersonalFoodLog)
            .filter(PersonalFoodLog.user_id == self.user_id, PersonalFoodLog.logged_on == day)
            .order_by(PersonalFoodLog.created_at.asc())
            .all()
        )
        water_rows = (
            self.db.query(PersonalWaterLog)
            .filter(PersonalWaterLog.user_id == self.user_id, PersonalWaterLog.logged_on == day)
            .order_by(PersonalWaterLog.created_at.asc())
            .all()
        )

        slots: dict[str, list[dict[str, Any]]] = {"breakfast": [], "lunch": [], "dinner": [], "snacks": []}
        totals = {"calories": 0.0, "protein_g": 0.0, "carbs_g": 0.0, "fat_g": 0.0}
        for r in food_rows:
            out = self._food_log_out(r)
            slots.setdefault(r.meal_slot, []).append(out)
            totals["calories"] += r.calories
            totals["protein_g"] += r.protein_g
            totals["carbs_g"] += r.carbs_g
            totals["fat_g"] += r.fat_g

        calories_consumed = round(totals["calories"])
        base_goal = profile.get("daily_calorie_goal") or profile.get("recommended_calories") or 2000
        adjustment, day_type = self._training_adjustment(day, base_goal, profile)
        calorie_goal = base_goal + adjustment
        activity = self._day_activity(day)
        water_ml = sum(w.amount_ml for w in water_rows)
        water_goal = int(profile.get("daily_water_goal_ml") or 2500)

        weight = profile.get("weight_kg") or 68.0
        protein_goal = round(weight * (1.8 if profile.get("goal") in PROTEIN_FOCUSED_GOALS else 1.4))
        fat_goal = round((calorie_goal * 0.27) / 9.0)
        carbs_goal = round(max(60.0, (calorie_goal - protein_goal * 4.0 - fat_goal * 9.0) / 4.0))

        return {
            "date": day.isoformat(),
            "calorie_goal": calorie_goal,
            # The goal already allows for usual activity, so burned calories are never taken off again.
            "base_calorie_goal": base_goal,
            "training_adjustment": adjustment,
            "day_type": day_type,
            "protein_ideas": self._protein_ideas(protein_goal - totals["protein_g"]),
            "calories_consumed": calories_consumed,
            "calories_remaining": calorie_goal - calories_consumed,
            "macros": {
                "protein_g": round(totals["protein_g"], 1),
                "carbs_g": round(totals["carbs_g"], 1),
                "fat_g": round(totals["fat_g"], 1),
                "protein_target_g": protein_goal,
                "carbs_target_g": carbs_goal,
                "fat_target_g": fat_goal,
            },
            "water": {
                "consumed_ml": water_ml,
                "goal_ml": water_goal,
                "entries": [self._water_log_out(w) for w in water_rows],
            },
            "meals": slots,
            "activity": activity,
            "net_calories": calories_consumed - activity["calories_burned"],
            "bmi": compute_bmi(profile.get("weight_kg"), profile.get("height_cm")),
            "entries": [self._food_log_out(r) for r in food_rows],
            "disclaimer": "Nutritional values for home-cooked foods are estimates.",
        }

    def _training_adjustment(self, day: date, base_goal: int, profile: dict[str, Any]) -> tuple[int, Optional[str]]:
        """How far today's goal moves from the usual one, and why: (kcal, "training" | "rest" | None).

        The plain goal already spreads usual training over the week. This only moves that food to the
        days it is burned: today's sessions minus the average day of the last four weeks.
        """
        if not profile.get("training_day_targets"):
            return 0, None
        rows = (
            self.db.query(PersonalActivitySession)
            .filter(
                PersonalActivitySession.user_id == self.user_id,
                PersonalActivitySession.performed_on >= day - timedelta(days=28),
                PersonalActivitySession.performed_on <= day,
            )
            .all()
        )
        weight = float(profile.get("weight_kg") or 68.0)

        def kcal(s: PersonalActivitySession) -> float:
            if s.calories_kcal:
                return float(s.calories_kcal)
            return _SESSION_MET.get(s.activity_type, 4.0) * weight * (s.duration_seconds or 0) / 3600.0

        past = [r for r in rows if r.performed_on < day]
        span = (day - min(r.performed_on for r in past)).days if past else 0
        if len(past) < 4 or span < 14:
            return 0, None  # too little history to know the usual week
        usual = sum(kcal(r) for r in past) / span
        diff = sum(kcal(r) for r in rows if r.performed_on == day) - usual
        adjustment = int(round(max(-250.0, min(500.0, diff)) / 10.0) * 10)
        floor = 1500 if profile.get("gender") == "male" else 1200
        if adjustment < 0:
            adjustment = min(0, max(adjustment, floor - base_goal))
        if adjustment == 0:
            return 0, None
        return adjustment, "training" if adjustment > 0 else "rest"

    def _protein_ideas(self, left_g: float, limit: int = 3) -> list[dict[str, Any]]:
        """Foods that would close today's protein gap: the user's own protein foods first."""
        if left_g < 5:
            return []
        ideas: list[dict[str, Any]] = []
        rows = (
            self.db.query(PersonalFoodLog)
            .filter(PersonalFoodLog.user_id == self.user_id, PersonalFoodLog.unit != QUICK_ADD_UNIT)
            .order_by(PersonalFoodLog.created_at.desc())
            .limit(300)
            .all()
        )
        seen: dict[str, tuple[int, PersonalFoodLog]] = {}
        for r in rows:
            if r.quantity <= 0 or r.protein_g < 6 or r.protein_g * 4 < 0.25 * r.calories:
                continue
            key = r.food_name.strip().lower()
            count, newest = seen.get(key, (0, r))
            seen[key] = (count + 1, newest)
        for _, r in sorted(seen.values(), key=lambda t: -t[0])[:limit]:
            qty = f"{r.quantity:g}"
            ideas.append({"name": r.food_name, "amount": f"{qty} {r.unit}", "protein_g": round(r.protein_g),
                          "calories": round(r.calories), "yours": True})
        for name, unit, per_unit, step in _DEFAULT_PROTEIN_FOODS:
            if len(ideas) >= limit:
                break
            most = 4 if unit == "eggs" else (60 if name.startswith("Soya") else 200)
            amount = min(most, max(step, step * round(left_g / per_unit / step)))
            ideas.append({"name": name, "amount": f"{amount:g} {unit}", "protein_g": round(amount * per_unit),
                          "calories": None, "yours": False})
        return ideas

    def _day_activity(self, day: date) -> dict[str, Any]:
        """Steps, walks and calories burned on one day, for the nutrition page's energy balance.

        Steps come from the phone's health data (highest single source). Distance and calories use
        the larger of health data and REPSI-logged activities, so a tracked walk isn't counted twice.
        """
        health = (
            self.db.query(HealthDailyActivity)
            .filter(HealthDailyActivity.user_id == self.user_id, HealthDailyActivity.day == day)
            .all()
        )
        best = max(health, key=lambda h: h.steps, default=None)
        sessions = (
            self.db.query(PersonalActivitySession)
            .filter(PersonalActivitySession.user_id == self.user_id, PersonalActivitySession.performed_on == day)
            .all()
        )
        walk_types = ("walking", "hiking", "jogging", "running")
        walks = [s for s in sessions if s.activity_type in walk_types]
        session_kcal = sum(float(s.calories_kcal or 0) for s in sessions)
        session_m = sum(float(s.distance_meters or 0) for s in walks)
        steps = int(best.steps) if best else 0
        health_kcal = float(best.active_calories or 0) if best else 0.0
        health_m = float(best.distance_meters or 0) if best else 0.0
        burned = max(health_kcal, session_kcal)
        if burned <= 0 and steps > 0:
            # Phones that report steps but no calories: ~0.04 kcal a step is the usual walking estimate.
            burned = steps * 0.04
        return {
            "steps": steps,
            "walk_km": round(max(health_m, session_m) / 1000.0, 2),
            "walks_logged": len(walks),
            "workouts_logged": len(sessions) - len(walks),
            "calories_burned": round(burned),
            "source": best.source if best else ("repsi" if sessions else None),
        }

    def recent_foods(self, limit: int = 8) -> list[dict[str, Any]]:
        rows = (
            self.db.query(PersonalFoodLog)
            .filter(PersonalFoodLog.user_id == self.user_id, PersonalFoodLog.unit != QUICK_ADD_UNIT)
            .order_by(PersonalFoodLog.created_at.desc(), PersonalFoodLog.id.desc())
            .limit(200)
            .all()
        )
        newest: dict[str, PersonalFoodLog] = {}
        for row in rows:
            newest.setdefault((row.food_name or "").strip().lower(), row)
        return [self._food_log_out(row) for row in list(newest.values())[:limit]]

    def nutrition_trends(self, days: int = 14) -> dict[str, Any]:
        window = max(7, min(days, 90))
        today = user_today()
        since = today - timedelta(days=window - 1)
        rows = (
            self.db.query(PersonalFoodLog)
            .filter(PersonalFoodLog.user_id == self.user_id, PersonalFoodLog.logged_on >= since)
            .order_by(PersonalFoodLog.logged_on.asc())
            .all()
        )
        water_rows = (
            self.db.query(PersonalWaterLog)
            .filter(PersonalWaterLog.user_id == self.user_id, PersonalWaterLog.logged_on >= since)
            .all()
        )
        daily_map: dict[date, dict[str, Any]] = {}
        for i in range(window):
            d = since + timedelta(days=i)
            daily_map[d] = {
                "date": d.isoformat(),
                "calories": 0.0,
                "protein_g": 0.0,
                "carbs_g": 0.0,
                "fat_g": 0.0,
                "water_ml": 0,
            }
        for r in rows:
            if r.logged_on in daily_map:
                daily_map[r.logged_on]["calories"] = round(daily_map[r.logged_on]["calories"] + r.calories, 1)
                daily_map[r.logged_on]["protein_g"] = round(daily_map[r.logged_on]["protein_g"] + r.protein_g, 1)
                daily_map[r.logged_on]["carbs_g"] = round(daily_map[r.logged_on]["carbs_g"] + r.carbs_g, 1)
                daily_map[r.logged_on]["fat_g"] = round(daily_map[r.logged_on]["fat_g"] + r.fat_g, 1)
        for w in water_rows:
            if w.logged_on in daily_map:
                daily_map[w.logged_on]["water_ml"] += w.amount_ml

        series = list(daily_map.values())
        logged_days = [d for d in series if d["calories"] > 0]
        avg_cal = round(sum(d["calories"] for d in logged_days) / len(logged_days)) if logged_days else 0
        avg_protein = round(sum(d["protein_g"] for d in logged_days) / len(logged_days), 1) if logged_days else 0.0
        return {
            "days": window,
            "logged_days_count": len(logged_days),
            "avg_calories": avg_cal,
            "avg_protein_g": avg_protein,
            "daily_series": series,
        }

    # ── Achievements & Goals ─────────────────────────────────────────────

    def compute_achievements(self) -> dict[str, Any]:
        profile = self.get_or_default_profile()
        sessions = (
            self.db.query(PersonalActivitySession)
            .filter(PersonalActivitySession.user_id == self.user_id)
            .all()
        )
        health_rows = (
            self.db.query(HealthDailyActivity)
            .filter(HealthDailyActivity.user_id == self.user_id)
            .all()
        )
        food_dates = {
            r[0]
            for r in self.db.query(PersonalFoodLog.logged_on)
            .filter(PersonalFoodLog.user_id == self.user_id)
            .distinct()
            .all()
        }

        today = user_today()
        activity_dates = {s.performed_on for s in sessions}
        current_streak, longest_streak = _streak_stats(activity_dates, today)
        max_distance_m = max((float(s.distance_meters or 0.0) for s in sessions), default=0.0)
        has_pr = any(bool(_json_loads_list(s.sets_json)) for s in sessions)
        max_steps_day = max((h.steps for h in health_rows), default=0)
        step_goal = int(profile.get("daily_step_goal") or 10000)
        best_food_streak = _streak_stats(food_dates, today)[1]

        milestones = [
            {
                "key": "first_workout",
                "title": "First Session Logged",
                "description": "Record your first workout, walk, or run.",
                "earned": len(sessions) >= 1,
                "progress": min(1, len(sessions)),
                "target": 1,
            },
            {
                "key": "first_5k",
                "title": "5K Explorer",
                "description": "Complete a 5 km walk or run in a single session.",
                "earned": max_distance_m >= 5000,
                "progress": round(min(5.0, max_distance_m / 1000.0), 2),
                "target": 5.0,
            },
            {
                "key": "ten_k_steps",
                "title": "10,000-Step Day",
                "description": f"Hit {step_goal:,} steps in a day.",
                "earned": max_steps_day >= step_goal,
                "progress": min(step_goal, max_steps_day),
                "target": step_goal,
            },
            {
                "key": "week_consistency",
                "title": "7-Day Active Streak",
                "description": "Stay active for 7 days in a row.",
                "earned": longest_streak >= 7,
                "progress": min(7, max(current_streak, longest_streak)),
                "target": 7,
            },
            {
                "key": "first_pr",
                "title": "Strength Tracker",
                "description": "Log weighted gym sets to track personal records.",
                "earned": has_pr,
                "progress": 1 if has_pr else 0,
                "target": 1,
            },
            {
                "key": "nutrition_week",
                "title": "7-Day Food Diary",
                "description": "Log meals consistently for 7 days.",
                "earned": best_food_streak >= 7 or len(food_dates) >= 7,
                "progress": min(7, len(food_dates)),
                "target": 7,
            },
            {
                "key": "thirty_day_challenge",
                "title": "30-Day Fitness Habit",
                "description": "Record 30 total fitness sessions.",
                "earned": len(sessions) >= 30,
                "progress": min(30, len(sessions)),
                "target": 30,
            },
        ]
        earned_count = sum(1 for m in milestones if m["earned"])
        return {
            "earned_count": earned_count,
            "total_count": len(milestones),
            "current_streak_days": current_streak,
            "longest_streak_days": longest_streak,
            "milestones": milestones,
        }

    # ── Progress & Home Summary ──────────────────────────────────────────

    def progress_summary(self, days: int = 30, period: Optional[str] = None) -> dict[str, Any]:
        """`period` (day | week | month | year) picks the chart bucket and a matching window:
        last 14 days, the `days` window by week, last 12 months, last 5 years."""
        window = 180 if days >= 150 else (90 if days >= 60 else 30)
        window = {"day": 14, "month": 365, "year": 1826}.get(period or "", window)
        today = user_today()
        since = today - timedelta(days=window - 1)
        profile = self.get_or_default_profile()

        rows = (
            self.db.query(PersonalActivitySession)
            .filter(
                PersonalActivitySession.user_id == self.user_id,
                PersonalActivitySession.performed_on >= since,
            )
            .order_by(PersonalActivitySession.performed_on.asc())
            .all()
        )
        all_dates = {
            r[0]
            for r in self.db.query(PersonalActivitySession.performed_on)
            .filter(PersonalActivitySession.user_id == self.user_id)
            .all()
        }
        current_streak, longest_streak = _streak_stats(all_dates, today)

        weeks = max(1.0, window / 7.0)
        target_per_week = int(profile.get("workout_days_per_week") or 3)
        planned_sessions = max(1, round(target_per_week * weeks))
        completed_sessions = len(rows)
        consistency_pct = min(100, round((completed_sessions / planned_sessions) * 100))

        weekly_buckets: dict[date, dict[str, Any]] = defaultdict(
            lambda: {"sessions": 0, "volume_kg": 0.0, "duration_minutes": 0, "distance_km": 0.0, "calories_kcal": 0}
        )
        by_type: dict[str, dict[str, Any]] = defaultdict(lambda: {"sessions": 0, "duration_minutes": 0, "distance_km": 0.0})
        prs: dict[str, dict[str, Any]] = {}

        total_volume = 0.0
        total_duration_sec = 0
        total_distance_m = 0.0
        total_calories = 0.0

        for r in rows:
            d = r.performed_on
            wk_start = (d if period == "day" else date(d.year, d.month, 1) if period == "month"
                        else date(d.year, 1, 1) if period == "year" else d - timedelta(days=d.weekday()))
            dur_min = round((r.duration_seconds or 0) / 60)
            dist_km = round((r.distance_meters or 0.0) / 1000.0, 2)
            vol = float(r.total_volume_kg or 0.0)

            b = weekly_buckets[wk_start]
            b["sessions"] += 1
            b["volume_kg"] = round(b["volume_kg"] + vol, 1)
            b["duration_minutes"] += dur_min
            b["distance_km"] = round(b["distance_km"] + dist_km, 2)

            t = by_type[r.activity_type]
            t["sessions"] += 1
            t["duration_minutes"] += dur_min
            t["distance_km"] = round(t["distance_km"] + dist_km, 2)

            total_volume += vol
            total_duration_sec += int(r.duration_seconds or 0)
            total_distance_m += float(r.distance_meters or 0.0)
            total_calories += float(r.calories_kcal or 0.0)
            b["calories_kcal"] += round(float(r.calories_kcal or 0.0))

            for s in _json_loads_list(r.sets_json):
                if s.get("completed") is False or s.get("set_type") == "warmup":
                    continue
                name = str(s.get("exercise_name") or "").strip()
                if not name:
                    continue
                w = float(s.get("weight_kg") or 0.0)
                reps = int(s.get("reps") or 0)
                est_1rm = round(w * (1.0 + min(reps, 30) / 30.0), 1) if w > 0 and reps > 0 else w
                prev = prs.get(name.lower())
                if not prev or est_1rm > prev["estimated_1rm_kg"] or (est_1rm == prev["estimated_1rm_kg"] and w > prev["weight_kg"]):
                    prs[name.lower()] = {
                        "exercise_id": s.get("exercise_id"),
                        "exercise_name": name,
                        "weight_kg": round(w, 1),
                        "reps": reps,
                        "estimated_1rm_kg": est_1rm,
                        "achieved_on": r.performed_on.isoformat(),
                    }

        measurements = self.list_measurements(days=window)
        recent_7d = sum(1 for r in rows if r.performed_on >= today - timedelta(days=6))

        return {
            "days": window,
            "period": period or "week",
            "consistency": {
                "completed_sessions": completed_sessions,
                "planned_sessions": planned_sessions,
                "rate_pct": consistency_pct,
                "current_streak_days": current_streak,
                "longest_streak_days": longest_streak,
                "this_week_sessions": recent_7d,
                "weekly_target": target_per_week,
            },
            "totals": {
                "volume_kg": round(total_volume, 1),
                "duration_minutes": round(total_duration_sec / 60),
                "distance_km": round(total_distance_m / 1000.0, 2),
                "calories_kcal": round(total_calories),
            },
            "weekly_series": [
                {"week_start": wk.isoformat(), **vals}
                for wk, vals in sorted(weekly_buckets.items())
            ],
            "activity_breakdown": [
                {"activity_type": k, **v}
                for k, v in sorted(by_type.items(), key=lambda kv: -kv[1]["sessions"])
            ],
            "personal_records": sorted(prs.values(), key=lambda p: -p["estimated_1rm_kg"])[:12],
            "measurements": measurements[:40],
            "goal_progress": {
                "goal": profile["goal"],
                "experience": profile["experience"],
                "weekly_target": target_per_week,
                "this_week_sessions": recent_7d,
                "completion_pct": min(100, round((recent_7d / max(1, target_per_week)) * 100)),
            },
        }

    def home_summary(self) -> dict[str, Any]:
        today = user_today()
        week_start = today - timedelta(days=today.weekday())
        profile = self.get_or_default_profile()
        plans = self.list_plans(include_archived=False)
        today_workout = None
        weekday = today.weekday()
        for p in plans:
            days = p.get("days") or []
            matched = next((d for d in days if d.get("weekday") == weekday), None)
            if matched or days:
                day_obj = matched or days[0]
                today_workout = {
                    "plan_id": p["id"],
                    "plan_title": p["title"],
                    "day_name": day_obj.get("name"),
                    "focus": day_obj.get("focus"),
                    "exercise_count": len(day_obj.get("exercises") or []),
                    "exercises": day_obj.get("exercises") or [],
                }
                break

        recent_rows = (
            self.db.query(PersonalActivitySession)
            .filter(PersonalActivitySession.user_id == self.user_id)
            .order_by(PersonalActivitySession.performed_on.desc(), PersonalActivitySession.started_at.desc())
            .limit(5)
            .all()
        )
        week_rows = (
            self.db.query(PersonalActivitySession)
            .filter(
                PersonalActivitySession.user_id == self.user_id,
                PersonalActivitySession.performed_on >= week_start,
            )
            .all()
        )
        today_activities = [r for r in week_rows if r.performed_on == today]
        all_dates = {
            r[0]
            for r in self.db.query(PersonalActivitySession.performed_on)
            .filter(PersonalActivitySession.user_id == self.user_id)
            .all()
        }
        streak, _ = _streak_stats(all_dates, today)
        weekly_target = int(profile.get("workout_days_per_week") or 3)

        # Health Connect / daily steps for today (highest single source, no double-counting)
        today_health_rows = (
            self.db.query(HealthDailyActivity)
            .filter(HealthDailyActivity.user_id == self.user_id, HealthDailyActivity.day == today)
            .all()
        )
        best_health = max(today_health_rows, key=lambda h: h.steps, default=None)
        steps_today = best_health.steps if best_health else 0
        steps_source = best_health.source if best_health else None
        health_distance_m = float(best_health.distance_meters or 0.0) if best_health else 0.0
        health_calories = float(best_health.active_calories or 0.0) if best_health else 0.0
        health_active_min = int(best_health.active_minutes or 0) if best_health else 0

        activity_distance_m = sum(float(r.distance_meters or 0.0) for r in today_activities)
        activity_calories = sum(float(r.calories_kcal or 0.0) for r in today_activities)
        activity_active_min = round(sum(int(r.duration_seconds or 0) for r in today_activities) / 60)

        # Avoid double-counting: use max of Health Connect vs Repsi logged activity totals for distance/calories/active min
        today_distance_km = round(max(health_distance_m, activity_distance_m) / 1000.0, 2)
        today_calories_burned = round(max(health_calories, activity_calories))
        today_active_minutes = max(health_active_min, activity_active_min)

        nutrition = self.nutrition_day(today)
        calories_consumed = nutrition["calories_consumed"]

        # Build truthful, real-data daily summary text
        summary_parts = []
        if steps_today > 0:
            summary_parts.append(f"walked {steps_today:,} steps")
        if today_activities:
            summary_parts.append(f"completed {len(today_activities)} {'workout' if len(today_activities) == 1 else 'workouts'} ({activity_active_min} min)")
        if calories_consumed > 0:
            summary_parts.append(f"logged {calories_consumed:,} kcal")
        if summary_parts:
            daily_summary_text = "Today you " + ", ".join(summary_parts[:-1]) + (", and " + summary_parts[-1] if len(summary_parts) > 1 else summary_parts[0]) + "."
        else:
            daily_summary_text = "No activity or meals logged yet today. Start a walk, workout, or log breakfast to see your daily summary."

        # Unified daily timeline (chronological)
        timeline: list[dict[str, Any]] = []
        for a in today_activities:
            dur_m = round((a.duration_seconds or 0) / 60)
            dist_str = f" — {round((a.distance_meters or 0) / 1000.0, 2)} km" if a.distance_meters else ""
            timeline.append({
                "id": f"act-{a.id}",
                "kind": "activity",
                "activity_type": a.activity_type,
                "timestamp": as_utc(a.started_at).isoformat(),
                "title": a.title,
                "subtitle": f"{dur_m} min{dist_str}",
                "calories": a.calories_kcal,
            })
        for entry in nutrition["entries"]:
            timeline.append({
                "id": f"food-{entry['id']}",
                "kind": "meal",
                "meal_slot": entry["meal_slot"],
                "timestamp": as_utc(entry["created_at"]).isoformat(),
                "title": f"{entry['meal_slot'].capitalize()}: {entry['food_name']}",
                "subtitle": f"{round(entry['calories'])} kcal · {entry['protein_g']}g P",
                "calories": entry["calories"],
            })
        for w in nutrition["water"]["entries"]:
            timeline.append({
                "id": f"water-{w['id']}",
                "kind": "water",
                "timestamp": as_utc(w["created_at"]).isoformat(),
                "title": "Water intake",
                "subtitle": f"+{w['amount_ml']} ml",
                "calories": None,
            })
        timeline.sort(key=lambda item: item["timestamp"], reverse=True)

        achievements = self.compute_achievements()

        return {
            "profile": profile,
            "today_workout": today_workout,
            "streak_days": streak,
            "weekly_sessions": len(week_rows),
            "weekly_target": weekly_target,
            "weekly_duration_minutes": round(sum(r.duration_seconds or 0 for r in week_rows) / 60),
            "weekly_distance_km": round(sum(r.distance_meters or 0.0 for r in week_rows) / 1000.0, 2),
            "weekly_volume_kg": round(sum(r.total_volume_kg or 0.0 for r in week_rows), 1),
            "today_summary": {
                "steps": steps_today,
                "step_goal": int(profile.get("daily_step_goal") or 10000),
                "steps_source": steps_source,
                "distance_km": today_distance_km,
                "calories_burned": today_calories_burned,
                "active_minutes": today_active_minutes,
                "workouts_completed": len(today_activities),
                "calories_consumed": calories_consumed,
                "calorie_goal": nutrition["calorie_goal"],
                "water_ml": nutrition["water"]["consumed_ml"],
                "water_goal_ml": nutrition["water"]["goal_ml"],
                "summary_text": daily_summary_text,
            },
            "timeline": timeline[:20],
            "achievements_summary": {
                "earned_count": achievements["earned_count"],
                "total_count": achievements["total_count"],
            },
            "recent_activities": [self._activity_out(r) for r in recent_rows],
        }
