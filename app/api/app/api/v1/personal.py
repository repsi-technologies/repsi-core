"""Personal fitness API endpoints (accessible to independent users and gym members alike)."""
from datetime import date, datetime, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.rate_limit import enforce_rate_limit
from app.middleware.tenant import TenantContext, get_current_tenant
from app.services.activity_stats import ActivityStatsService
from app.schemas.personal import (
    PersonalMealLogRequest,
    ActivityStreamOut,
    CalorieTargetRequest,
    PersonalActivityCreate,
    PersonalActivityOut,
    PersonalActivitySyncBatch,
    PersonalActivityUpdate,
    PersonalFoodImport,
    PersonalFoodItemCreate,
    PersonalFoodItemOut,
    PersonalFoodLogCreate,
    PersonalFoodLogOut,
    PersonalFoodLogUpdate,
    PersonalMealTemplateCreate,
    PersonalMealTemplateOut,
    PersonalMeasurementCreate,
    PersonalMeasurementOut,
    PersonalMeasurementUpdate,
    PersonalPlanCreate,
    PersonalPlanOut,
    PersonalPlanUpdate,
    PersonalProfileOut,
    PersonalProfileUpdate,
    PersonalShoeCreate,
    PersonalShoeOut,
    PersonalShoeUpdate,
    PersonalWaterLogCreate,
    PersonalWaterLogOut,
)
from app.services.personal import PersonalFitnessService

router = APIRouter(prefix="/personal", tags=["Personal Fitness"])


@router.get("/home")
def get_personal_home(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).home_summary()


@router.get("/profile", response_model=PersonalProfileOut)
def get_personal_profile(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).get_or_default_profile()


@router.put("/profile", response_model=PersonalProfileOut)
def update_personal_profile(
    data: PersonalProfileUpdate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).upsert_profile(data)


@router.get("/plans", response_model=list[PersonalPlanOut])
def list_personal_plans(
    include_archived: bool = False,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).list_plans(include_archived=include_archived)


@router.post("/plans", response_model=PersonalPlanOut, status_code=201)
def create_personal_plan(
    data: PersonalPlanCreate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).create_plan(data)


@router.put("/plans/{plan_id}", response_model=PersonalPlanOut)
def update_personal_plan(
    plan_id: str,
    data: PersonalPlanUpdate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).update_plan(plan_id, data)


@router.delete("/plans/{plan_id}")
def archive_personal_plan(
    plan_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).delete_plan(plan_id)


@router.get("/activities", response_model=list[PersonalActivityOut])
def list_personal_activities(
    days: int = Query(default=90, ge=1, le=365),
    activity_type: Optional[str] = None,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).list_activities(days=days, activity_type=activity_type)


@router.get("/activities/history")
def personal_activity_history(
    before: Optional[datetime] = None,
    limit: int = Query(default=20, ge=1, le=50),
    sport: Optional[Literal["gps", "running", "walking", "hiking", "cycling", "strength", "swimming", "yoga", "hiit", "sports", "custom"]] = None,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """The caller's activities, newest first. Pass `next_before` back as `before` for the next page."""
    if before is not None and before.tzinfo is not None:
        before = before.astimezone(timezone.utc).replace(tzinfo=None)
    return ActivityStatsService(db, tenant.user_id).history(before=before, limit=limit, sport=sport)


@router.get("/activity-stats")
def personal_activity_stats(
    period: Literal["week", "month", "year"] = "week",
    sport: Optional[Literal["all", "running", "walking", "hiking", "cycling"]] = None,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Totals per week/month/year, all-time per sport, longest activity, weekly streak."""
    return ActivityStatsService(db, tenant.user_id).stats(period=period, sport=sport)


@router.get("/records")
def personal_records(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Personal records from GPS activities, with each record's improvement history."""
    return ActivityStatsService(db, tenant.user_id).records()


@router.get("/activities/{activity_id}/records")
def personal_activity_records(
    activity_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Records this activity set (and whether they still stand)."""
    PersonalFitnessService(db, tenant.user_id).get_activity(activity_id)  # 404 unless it's the caller's
    return {"records": ActivityStatsService(db, tenant.user_id).records_for_activity(activity_id)}


@router.get("/activities/{activity_id}/same-route")
def personal_same_route(
    activity_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """The caller's last and fastest earlier activity on this one's route."""
    return ActivityStatsService(db, tenant.user_id).same_route(activity_id)


@router.get("/activities/previous-exercise/{exercise_key}")
def previous_exercise_stats(
    exercise_key: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).previous_exercise_sets(exercise_key)


@router.get("/activities/{activity_id}", response_model=PersonalActivityOut)
def get_personal_activity(
    activity_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).get_activity(activity_id)


@router.get("/activities/{activity_id}/stream", response_model=ActivityStreamOut)
def get_personal_activity_stream(
    activity_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Full GPS track of the caller's own activity (owner only)."""
    return PersonalFitnessService(db, tenant.user_id).get_activity_stream(activity_id)


@router.post("/activities", response_model=PersonalActivityOut, status_code=201)
def log_personal_activity(
    data: PersonalActivityCreate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    item, _ = PersonalFitnessService(db, tenant.user_id).log_activity(data)
    return item


@router.patch("/activities/{activity_id}", response_model=PersonalActivityOut)
def update_personal_activity(
    activity_id: str,
    data: PersonalActivityUpdate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).update_activity(activity_id, data)


@router.delete("/activities/{activity_id}")
def delete_personal_activity(
    activity_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).delete_activity(activity_id)


@router.post("/activities/sync")
def sync_personal_activities(
    batch: PersonalActivitySyncBatch,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).sync_activities(batch.sessions)


@router.get("/shoes", response_model=list[PersonalShoeOut])
def list_personal_shoes(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """The caller's shoes with the distance run in each."""
    return PersonalFitnessService(db, tenant.user_id).list_shoes()


@router.post("/shoes", response_model=PersonalShoeOut, status_code=201)
def add_personal_shoe(
    data: PersonalShoeCreate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).add_shoe(data)


@router.patch("/shoes/{shoe_id}", response_model=PersonalShoeOut)
def update_personal_shoe(
    shoe_id: str,
    data: PersonalShoeUpdate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).update_shoe(shoe_id, data)


@router.get("/measurements", response_model=list[PersonalMeasurementOut])
def list_personal_measurements(
    metric: Optional[str] = None,
    days: int = Query(default=180, ge=1, le=730),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).list_measurements(metric=metric, days=days)


@router.post("/measurements", response_model=PersonalMeasurementOut, status_code=201)
def create_personal_measurement(
    data: PersonalMeasurementCreate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).add_measurement(data)


@router.put("/measurements/{measurement_id}", response_model=PersonalMeasurementOut)
def update_personal_measurement(
    measurement_id: str,
    data: PersonalMeasurementUpdate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).update_measurement(measurement_id, data)


@router.delete("/measurements/{measurement_id}")
def delete_personal_measurement(
    measurement_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).delete_measurement(measurement_id)


@router.get("/progress")
def get_personal_progress(
    days: int = Query(default=30, ge=7, le=365),
    period: Optional[Literal["day", "week", "month", "year"]] = None,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).progress_summary(days=days, period=period)


@router.get("/achievements")
def get_personal_achievements(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).compute_achievements()


# ── Personal Nutrition & Hydration ───────────────────────────────────────


@router.get("/foods", response_model=list[PersonalFoodItemOut])
def search_personal_foods(
    search: Optional[str] = Query(default=None, max_length=100),
    region: Optional[str] = Query(default=None, max_length=40),
    category: Optional[str] = Query(default=None, max_length=40),
    custom_only: bool = False,
    limit: int = Query(default=80, ge=1, le=200),
    sort: Optional[Literal["protein"]] = None,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).search_foods(
        search=search,
        region=region,
        category=category,
        custom_only=custom_only,
        limit=limit,
        sort=sort,
    )


@router.get("/foods/barcode/{code}", response_model=PersonalFoodItemOut)
def get_food_by_barcode(
    code: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """A packaged food by its barcode: the caller's own label entry first, then the public database."""
    enforce_rate_limit(f"barcode:{tenant.user_id}", 60, 600)
    return PersonalFitnessService(db, tenant.user_id).food_by_barcode(code)


@router.post("/foods", response_model=PersonalFoodItemOut, status_code=201)
def create_personal_custom_food(
    data: PersonalFoodItemCreate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).create_custom_food(data)


@router.delete("/foods/{food_id}")
def delete_personal_custom_food(
    food_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).delete_custom_food(food_id)


@router.get("/meals", response_model=list[PersonalMealTemplateOut])
def list_personal_meals(
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).list_meal_templates()


@router.post("/meals", response_model=PersonalMealTemplateOut, status_code=201)
def create_personal_meal(
    data: PersonalMealTemplateCreate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).create_meal_template(data)


@router.post("/meals/{meal_id}/log", response_model=list[PersonalFoodLogOut], status_code=201)
def log_personal_meal(
    meal_id: str,
    data: PersonalMealLogRequest,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Logs a saved meal, a recipe serving or a whole day plan into the food diary."""
    return PersonalFitnessService(db, tenant.user_id).log_meal_template(meal_id, data)


@router.delete("/meals/{meal_id}")
def delete_personal_meal(
    meal_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).delete_meal_template(meal_id)


@router.get("/nutrition/day")
def get_personal_nutrition_day(
    on: Optional[date] = None,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).nutrition_day(on=on)


@router.get("/nutrition/recent-foods")
def get_recent_foods(
    limit: int = Query(8, ge=1, le=20),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Foods the user logged lately, one of each, ready to log again."""
    return PersonalFitnessService(db, tenant.user_id).recent_foods(limit=limit)


@router.get("/nutrition/trends")
def get_personal_nutrition_trends(
    days: int = Query(default=14, ge=7, le=90),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).nutrition_trends(days=days)


@router.post("/nutrition/calculate-targets")
def calculate_personal_calorie_targets(
    data: CalorieTargetRequest,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).calculate_calorie_targets(data)


@router.post("/nutrition/food-logs", response_model=PersonalFoodLogOut, status_code=201)
def log_personal_food(
    data: PersonalFoodLogCreate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).log_food(data)


@router.post("/nutrition/food-logs/import")
def import_personal_food_days(
    data: PersonalFoodImport,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    enforce_rate_limit(f"food-import:{tenant.user_id}", limit=120, window_seconds=600)
    return PersonalFitnessService(db, tenant.user_id).import_food_days(data)


@router.put("/nutrition/food-logs/{log_id}", response_model=PersonalFoodLogOut)
def update_personal_food_log(
    log_id: str,
    data: PersonalFoodLogUpdate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).update_food_log(log_id, data)


@router.delete("/nutrition/food-logs/{log_id}")
def delete_personal_food_log(
    log_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).delete_food_log(log_id)


@router.post("/nutrition/water", response_model=PersonalWaterLogOut, status_code=201)
def log_personal_water(
    data: PersonalWaterLogCreate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).log_water(data)


@router.delete("/nutrition/water/{water_id}")
def delete_personal_water_log(
    water_id: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).delete_water_log(water_id)
