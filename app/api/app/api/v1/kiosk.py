"""
Check-in tablets: members type their mobile number at the entrance.

`/attendance/kiosks` lets the gym create and revoke tablets. `/kiosk` is what a tablet itself calls,
signed with its own key (X-Kiosk-Token) rather than a staff login. Anyone can type any number on it,
so it answers only to a complete, exact number, shows a first name and photo, never mentions money,
and limits how often it can be tried.
"""
import hashlib
import secrets
from datetime import datetime, timezone
from typing import List, Optional

from fastapi import APIRouter, Depends, Header, HTTPException, Request
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from app.core.audit import record_audit
from app.core.database import get_db
from app.core.permissions import require_permission
from app.core.phone import normalize_phone
from app.core.rate_limit import client_ip, enforce_rate_limit
from app.middleware.tenant import TenantContext
from app.models.attendance import Attendance, AttendanceMethod, GymLocation, KioskDevice
from app.models.member import Member, MemberStatus
from app.models.user import Workspace
from app.services import tool_access
from app.services.access_eligibility import workspace_tz
from app.services.attendance import AttendanceService

manage_router = APIRouter(prefix="/attendance/kiosks", tags=["Attendance"])
router = APIRouter(prefix="/kiosk", tags=["Check-in tablet"])

TRIES_PER_MINUTE = 40
UNKNOWN_NUMBERS_PER_MINUTE = 8
SEE_FRONT_DESK = "Please see the front desk."


def _hash(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


# ─── Managing tablets ──────────────────────────────────────────────────


class KioskIn(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    gym_location_id: Optional[str] = None


class KioskOut(BaseModel):
    id: str
    name: str
    gym_location_id: Optional[str] = None
    created_at: datetime
    last_used_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


class KioskCreated(KioskOut):
    token: str  # shown once; only its hash is kept


@manage_router.get("", response_model=List[KioskOut])
def list_kiosks(tenant: TenantContext = Depends(require_permission("attendance.configure")), db: Session = Depends(get_db)):
    return db.query(KioskDevice).filter(
        KioskDevice.workspace_id == tenant.workspace_id, KioskDevice.revoked_at.is_(None)
    ).order_by(KioskDevice.created_at.desc()).all()


@manage_router.post("", response_model=KioskCreated, status_code=201)
def create_kiosk(
    data: KioskIn,
    tenant: TenantContext = Depends(require_permission("attendance.configure")),
    db: Session = Depends(get_db),
):
    if data.gym_location_id and not db.query(GymLocation.id).filter(
            GymLocation.workspace_id == tenant.workspace_id, GymLocation.id == data.gym_location_id).first():
        raise HTTPException(status_code=404, detail="Branch not found in this gym.")
    token = secrets.token_urlsafe(32)
    kiosk = KioskDevice(workspace_id=tenant.workspace_id, name=data.name.strip(), gym_location_id=data.gym_location_id,
                        token_hash=_hash(token), created_by=tenant.user_id)
    db.add(kiosk)
    db.flush()
    record_audit(db, tenant.workspace_id, tenant.user_id, "kiosk.created", resource_type="kiosk", resource_id=kiosk.id,
                 details={"name": kiosk.name})
    db.commit()
    return KioskCreated(**KioskOut.model_validate(kiosk).model_dump(), token=token)


@manage_router.delete("/{kiosk_id}")
def revoke_kiosk(
    kiosk_id: str,
    tenant: TenantContext = Depends(require_permission("attendance.configure")),
    db: Session = Depends(get_db),
):
    kiosk = db.query(KioskDevice).filter(
        KioskDevice.workspace_id == tenant.workspace_id, KioskDevice.id == kiosk_id, KioskDevice.revoked_at.is_(None)
    ).first()
    if not kiosk:
        raise HTTPException(status_code=404, detail="Check-in tablet not found.")
    kiosk.revoked_at = datetime.now(timezone.utc)
    record_audit(db, tenant.workspace_id, tenant.user_id, "kiosk.revoked", resource_type="kiosk", resource_id=kiosk.id,
                 details={"name": kiosk.name})
    db.commit()
    return {"status": "success"}


# ─── The tablet itself ─────────────────────────────────────────────────


def current_kiosk(
    request: Request,
    x_kiosk_token: Optional[str] = Header(None),
    db: Session = Depends(get_db),
) -> KioskDevice:
    kiosk = db.query(KioskDevice).filter(
        KioskDevice.token_hash == _hash(x_kiosk_token), KioskDevice.revoked_at.is_(None)
    ).first() if x_kiosk_token else None
    if kiosk is None:
        enforce_rate_limit(f"kiosk-bad-key:{client_ip(request)}", 30, 60)
        raise HTTPException(status_code=401, detail="This check-in screen is no longer active. Set it up again from Attendance.")
    ws = db.get(Workspace, kiosk.workspace_id)
    if ws is None or ws.is_active is False:
        raise HTTPException(status_code=403, detail="Check-in is not available right now.")
    if tool_access.is_off(db, ws.id, "kiosk") or tool_access.is_off(db, ws.id, "attendance"):
        raise HTTPException(status_code=403, detail="Check-in on this tablet is turned off right now. Please ask at the desk.")
    return kiosk


class KioskPhone(BaseModel):
    phone: str = Field(min_length=6, max_length=24)


class KioskResult(BaseModel):
    result: str  # checked_in | already_in | checked_out | not_in | see_front_desk
    message: str
    first_name: Optional[str] = None
    photo_url: Optional[str] = None
    time: Optional[str] = None  # gym-local, e.g. "6:42 PM"


@router.get("")
def kiosk_info(kiosk: KioskDevice = Depends(current_kiosk), db: Session = Depends(get_db)):
    ws = db.get(Workspace, kiosk.workspace_id)
    return {"gym_name": ws.name, "logo_url": ws.logo_url, "kiosk_name": kiosk.name,
            "country_code": ws.country_code or "IN", "timezone": ws.timezone}


def _find_member(db: Session, kiosk: KioskDevice, raw: str) -> Member:
    """The one member with exactly this number. Never a partial match: the staff search is fuzzy, this isn't."""
    enforce_rate_limit(f"kiosk:{kiosk.id}", TRIES_PER_MINUTE, 60)
    ws = db.get(Workspace, kiosk.workspace_id)
    country = ws.country_code or "IN"
    phone = normalize_phone(raw, country)
    matches = []
    if phone:
        # Stored numbers may predate E.164 ("98000 00001"), so narrow by the last digits, then compare in full.
        candidates = db.query(Member).filter(
            Member.workspace_id == kiosk.workspace_id, Member.status != MemberStatus.ARCHIVED,
            Member.phone.like(f"%{phone[-4:]}"),
        ).all()
        matches = [m for m in candidates if normalize_phone(m.phone, country) == phone]
    if len(matches) == 1:
        return matches[0]
    enforce_rate_limit(f"kiosk-unknown:{kiosk.id}", UNKNOWN_NUMBERS_PER_MINUTE, 60)
    if matches:  # shared by several members: only a person can tell who is standing here
        raise HTTPException(status_code=404, detail=SEE_FRONT_DESK)
    raise HTTPException(status_code=404, detail="We couldn't find that number. Check it, or see the front desk.")


def _result(db: Session, kiosk: KioskDevice, member: Member, result: str, message: str, at: Optional[datetime] = None) -> KioskResult:
    local = None
    if at is not None:
        at = at if at.tzinfo else at.replace(tzinfo=timezone.utc)
        local = at.astimezone(workspace_tz(db, kiosk.workspace_id)).strftime("%I:%M %p").lstrip("0")
    return KioskResult(result=result, message=message, first_name=member.first_name, photo_url=member.photo_url, time=local)


def _touch(db: Session, kiosk: KioskDevice) -> None:
    kiosk.last_used_at = datetime.now(timezone.utc)
    db.commit()


@router.post("/check-in", response_model=KioskResult)
def kiosk_check_in(data: KioskPhone, kiosk: KioskDevice = Depends(current_kiosk), db: Session = Depends(get_db)):
    member = _find_member(db, kiosk, data.phone)
    _touch(db, kiosk)
    svc = AttendanceService(db, kiosk.workspace_id)
    svc.run_smart_auto_checkout()
    inside: Optional[Attendance] = svc._active_visit(member.id, None)
    if inside:
        return _result(db, kiosk, member, "already_in", "You're already checked in.", inside.check_in_time)
    if not svc.evaluate_access({"type": "member", "obj": member}, kiosk.gym_location_id).allowed:
        return _result(db, kiosk, member, "see_front_desk", SEE_FRONT_DESK)
    try:
        visit = svc.check_in(member_id=member.id, gym_location_id=kiosk.gym_location_id, method=AttendanceMethod.MANUAL,
                             terminal_id=f"kiosk:{kiosk.id}", member_facing=True)
    except HTTPException as exc:
        if exc.status_code >= 500:
            raise
        # e.g. scanned out a few seconds ago, or a second tap that raced the first
        return _result(db, kiosk, member, "see_front_desk", SEE_FRONT_DESK)
    return _result(db, kiosk, member, "checked_in", "You're checked in. Have a good session.", visit.check_in_time)


@router.post("/check-out", response_model=KioskResult)
def kiosk_check_out(data: KioskPhone, kiosk: KioskDevice = Depends(current_kiosk), db: Session = Depends(get_db)):
    member = _find_member(db, kiosk, data.phone)
    _touch(db, kiosk)
    svc = AttendanceService(db, kiosk.workspace_id)
    visit = svc._active_visit(member.id, None)
    if not visit:
        return _result(db, kiosk, member, "not_in", "You're not checked in.")
    visit = svc.check_out(attendance_id=visit.id, checkout_type="MANUAL")
    return _result(db, kiosk, member, "checked_out", "You're checked out. See you soon.", visit.check_out_time)
