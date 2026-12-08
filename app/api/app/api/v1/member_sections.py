"""Member sections (categories) a gym groups its members into: built-ins plus owner-defined ones."""
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException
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
    # Monthly fee for this section (e.g. day scholars ₹500); empty = the plan price applies.
    fee_amount: Optional[float] = Field(default=None, ge=0, le=1_000_000)


class SectionUpdate(BaseModel):
    label: Optional[str] = Field(default=None, min_length=2, max_length=60)
    fee_exempt: Optional[bool] = None
    is_active: Optional[bool] = None
    # Send null to clear the fee (back to the plan price).
    fee_amount: Optional[float] = Field(default=None, ge=0, le=1_000_000)


@router.get("")
def list_sections(
    include_archived: bool = False,
    tenant: TenantContext = Depends(require_roles(*_VIEW)),
    db: Session = Depends(get_db),
):
    return sections.list_sections(db, tenant.workspace_id, include_archived)


@router.post("", status_code=201)
def create_section(data: SectionIn, tenant: TenantContext = Depends(require_roles(*_MANAGE)), db: Session = Depends(get_db)):
    s = sections.create_section(db, tenant.workspace_id, data.label, data.fee_exempt, data.fee_amount)
    record_audit(db, tenant.workspace_id, tenant.user_id, "member_section.created", resource_type="member_section",
                 resource_id=s.id, details={"key": s.key, "label": s.label, "fee_exempt": s.fee_exempt,
                                            "fee_amount": s.fee_amount})
    db.commit()
    return sections.section_dict(s)


@router.put("/{key}")
def update_section(
    key: str, data: SectionUpdate, tenant: TenantContext = Depends(require_roles(*_MANAGE)), db: Session = Depends(get_db)
):
    changes = data.model_dump(exclude_unset=True)
    if key in sections.BUILTIN_KEYS:
        # Built-ins keep their name and fee-exempt default; only their monthly fee can be set.
        if set(changes) - {"fee_amount"}:
            raise HTTPException(status_code=422, detail="Built-in sections can't be renamed or archived; only their fee can change.")
        if "fee_amount" not in changes:
            raise HTTPException(status_code=422, detail="Nothing to change.")
        out = sections.set_builtin_fee(db, tenant.workspace_id, key, changes["fee_amount"])
        record_audit(db, tenant.workspace_id, tenant.user_id, "member_section.updated", resource_type="member_section",
                     resource_id=key, details=changes)
        db.commit()
        return out
    s = sections.get_custom(db, tenant.workspace_id, key)
    if "label" in changes and changes["label"]:
        s.label = " ".join(changes["label"].split())
    if changes.get("fee_exempt") is not None:
        s.fee_exempt = changes["fee_exempt"]
    if changes.get("is_active") is not None:
        s.is_active = changes["is_active"]
    if "fee_amount" in changes:
        s.fee_amount = changes["fee_amount"]
    if s.fee_exempt:
        s.fee_amount = None  # a no-fee section has no fee to apply
    record_audit(db, tenant.workspace_id, tenant.user_id, "member_section.updated", resource_type="member_section",
                 resource_id=s.id, details=changes)
    db.commit()
    return sections.section_dict(s)
