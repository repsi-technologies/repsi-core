"""Member sections (categories) a gym groups its members into: built-ins plus owner-defined ones."""
from typing import Optional

from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from app.core.audit import record_audit
from app.core.database import get_db
from app.middleware.tenant import TenantContext, get_current_tenant, require_roles
from app.services import member_sections as sections

router = APIRouter(prefix="/member-sections", tags=["Member sections"])

_MANAGE = ("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")
_VIEW = ("OWNER", "ADMIN", "MANAGER", "STAFF", "TRAINER", "SUPER_ADMIN")


class SectionIn(BaseModel):
    label: str = Field(min_length=2, max_length=60)
    fee_exempt: bool = False


class SectionUpdate(BaseModel):
    label: Optional[str] = Field(default=None, min_length=2, max_length=60)
    fee_exempt: Optional[bool] = None
    is_active: Optional[bool] = None


@router.get("")
def list_sections(
    include_archived: bool = False,
    tenant: TenantContext = Depends(require_roles(*_VIEW)),
    db: Session = Depends(get_db),
):
    return sections.list_sections(db, tenant.workspace_id, include_archived)


@router.post("", status_code=201)
def create_section(data: SectionIn, tenant: TenantContext = Depends(require_roles(*_MANAGE)), db: Session = Depends(get_db)):
    s = sections.create_section(db, tenant.workspace_id, data.label, data.fee_exempt)
    record_audit(db, tenant.workspace_id, tenant.user_id, "member_section.created", resource_type="member_section",
                 resource_id=s.id, details={"key": s.key, "label": s.label, "fee_exempt": s.fee_exempt})
    db.commit()
    return {"key": s.key, "label": s.label, "fee_exempt": s.fee_exempt, "builtin": False, "is_active": True}


@router.put("/{key}")
def update_section(
    key: str, data: SectionUpdate, tenant: TenantContext = Depends(require_roles(*_MANAGE)), db: Session = Depends(get_db)
):
    s = sections.get_custom(db, tenant.workspace_id, key)
    changes = data.model_dump(exclude_unset=True)
    if "label" in changes and changes["label"]:
        s.label = " ".join(changes["label"].split())
    if changes.get("fee_exempt") is not None:
        s.fee_exempt = changes["fee_exempt"]
    if changes.get("is_active") is not None:
        s.is_active = changes["is_active"]
    record_audit(db, tenant.workspace_id, tenant.user_id, "member_section.updated", resource_type="member_section",
                 resource_id=s.id, details=changes)
    db.commit()
    return {"key": s.key, "label": s.label, "fee_exempt": s.fee_exempt, "builtin": False, "is_active": s.is_active}
