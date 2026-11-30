"""Personal fitness API endpoints (accessible to independent users and gym members alike)."""
from typing import Optional

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.middleware.tenant import TenantContext, get_current_tenant
from app.schemas.personal import (
    PersonalActivityCreate,
    PersonalActivityOut,
    PersonalActivitySyncBatch,
    PersonalMeasurementCreate,
    PersonalMeasurementOut,
    PersonalPlanCreate,
    PersonalPlanOut,
    PersonalPlanUpdate,
    PersonalProfileOut,
    PersonalProfileUpdate,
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


@router.post("/activities", response_model=PersonalActivityOut, status_code=201)
def log_personal_activity(
    data: PersonalActivityCreate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    item, _ = PersonalFitnessService(db, tenant.user_id).log_activity(data)
    return item


@router.post("/activities/sync")
def sync_personal_activities(
    batch: PersonalActivitySyncBatch,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).sync_activities(batch.sessions)


@router.get("/activities/previous-exercise/{exercise_key}")
def previous_exercise_stats(
    exercise_key: str,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).previous_exercise_sets(exercise_key)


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
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    return PersonalFitnessService(db, tenant.user_id).progress_summary(days=days)
