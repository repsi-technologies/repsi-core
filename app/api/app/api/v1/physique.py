"""The personal "six-pack" goal: progress, weekly plan and private photos. Owner only."""
from datetime import date
from typing import Optional

from fastapi import APIRouter, Depends, File, Form, Response, UploadFile
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.rate_limit import enforce_rate_limit
from app.middleware.tenant import TenantContext, get_current_tenant
from app.schemas.physique import PhysiqueGoalIn, WeekPlanIn
from app.services.physique import PHOTO_MAX_BYTES, PhysiqueService

router = APIRouter(prefix="/personal/physique", tags=["Personal Fitness"])


def _service(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)) -> PhysiqueService:
    return PhysiqueService(db, tenant.user_id)


@router.get("")
def physique_overview(service: PhysiqueService = Depends(_service)):
    return service.overview()


@router.put("")
def save_physique_goal(data: PhysiqueGoalIn, service: PhysiqueService = Depends(_service)):
    return service.save_goal(data)


@router.delete("")
def end_physique_goal(service: PhysiqueService = Depends(_service)):
    return service.end_goal()


@router.put("/week")
def save_physique_week(data: WeekPlanIn, service: PhysiqueService = Depends(_service)):
    return service.save_week(data)


@router.post("/apply-calories")
def apply_physique_calories(service: PhysiqueService = Depends(_service)):
    return service.apply_suggestion()


@router.post("/photos", status_code=201)
async def add_progress_photo(
    file: UploadFile = File(...),
    taken_on: Optional[date] = Form(default=None),
    service: PhysiqueService = Depends(_service),
):
    enforce_rate_limit(f"progress-photo:{service.user_id}", limit=20, window_seconds=3600)
    return service.add_photo(await file.read(PHOTO_MAX_BYTES + 1), taken_on)


@router.get("/photos/{photo_id}/file")
def progress_photo_file(photo_id: str, service: PhysiqueService = Depends(_service)):
    data, mime = service.photo_file(photo_id)
    return Response(content=data, media_type=mime, headers={"Cache-Control": "private, no-store", "X-Content-Type-Options": "nosniff"})


@router.delete("/photos/{photo_id}")
def delete_progress_photo(photo_id: str, service: PhysiqueService = Depends(_service)):
    return service.delete_photo(photo_id)
