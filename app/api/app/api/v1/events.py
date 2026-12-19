"""Gym events: challenges, open days and workshops members can say they're coming to."""
from datetime import datetime, timedelta, timezone
from typing import Dict, List, Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field, field_validator
from sqlalchemy import func, or_
from sqlalchemy.orm import Session

from app.core.audit import record_audit
from app.core.database import get_db
from app.core.permissions import require_permission
from app.middleware.tenant import TenantContext, get_current_tenant
from app.models.event import GymEvent, GymEventRsvp
from app.models.member import Member, MemberStatus
from app.models.system import Notification

router = APIRouter(prefix="/events", tags=["Events"])

# An event without an end time counts as over this long after it starts.
DEFAULT_LENGTH = timedelta(hours=3)


def _utc(v: Optional[datetime]) -> Optional[datetime]:
    if v is None:
        return None
    return v.replace(tzinfo=timezone.utc) if v.tzinfo is None else v.astimezone(timezone.utc)


class EventFields(BaseModel):
    @field_validator("title", check_fields=False)
    @classmethod
    def _title(cls, v: Optional[str]) -> Optional[str]:
        if v is None or len(v.strip()) < 2:
            raise ValueError("Give the event a name.")
        return v.strip()


class EventIn(EventFields):
    title: str = Field(max_length=150)
    description: Optional[str] = Field(None, max_length=4000)
    location: Optional[str] = Field(None, max_length=200)
    starts_at: datetime
    ends_at: Optional[datetime] = None
    capacity: Optional[int] = Field(None, ge=1, le=10000)
    notify_members: bool = False  # tell every member with an app account (in-app)


class EventUpdate(EventFields):
    title: Optional[str] = Field(None, max_length=150)
    description: Optional[str] = Field(None, max_length=4000)
    location: Optional[str] = Field(None, max_length=200)
    starts_at: Optional[datetime] = None
    ends_at: Optional[datetime] = None
    capacity: Optional[int] = Field(None, ge=1, le=10000)


class EventOut(BaseModel):
    id: str
    title: str
    description: Optional[str] = None
    location: Optional[str] = None
    starts_at: datetime
    ends_at: Optional[datetime] = None
    capacity: Optional[int] = None
    status: str
    going_count: int = 0
    my_rsvp: bool = False


class RsvpIn(BaseModel):
    going: bool


class Attendee(BaseModel):
    member_id: str
    name: str
    phone: Optional[str] = None
    avatar_url: Optional[str] = None


def _gym(tenant: TenantContext) -> str:
    if not tenant.workspace_id:
        raise HTTPException(status_code=400, detail="Switch to your gym to see its events.")
    return tenant.workspace_id


def _event_or_404(db: Session, tenant: TenantContext, event_id: str, lock: bool = False) -> GymEvent:
    q = db.query(GymEvent).filter(GymEvent.workspace_id == _gym(tenant), GymEvent.id == event_id)
    event = (q.with_for_update() if lock else q).first()
    if not event:
        raise HTTPException(status_code=404, detail="Event not found.")
    return event


def _check_times(starts_at: datetime, ends_at: Optional[datetime]) -> None:
    if ends_at is not None and _utc(ends_at) <= _utc(starts_at):
        raise HTTPException(status_code=422, detail="The event has to end after it starts.")


def _my_member(db: Session, tenant: TenantContext) -> Optional[Member]:
    return db.query(Member).filter(Member.workspace_id == tenant.workspace_id, Member.user_id == tenant.user_id).first()


def _out(db: Session, tenant: TenantContext, events: List[GymEvent]) -> List[EventOut]:
    ids = [e.id for e in events] or ["-"]
    going: Dict[str, int] = dict(db.query(GymEventRsvp.event_id, func.count(GymEventRsvp.id)).filter(
        GymEventRsvp.workspace_id == tenant.workspace_id, GymEventRsvp.event_id.in_(ids), GymEventRsvp.status == "going",
    ).group_by(GymEventRsvp.event_id).all())
    me = _my_member(db, tenant)
    mine = {e for (e,) in db.query(GymEventRsvp.event_id).filter(
        GymEventRsvp.event_id.in_(ids), GymEventRsvp.member_id == me.id, GymEventRsvp.status == "going")} if me else set()
    return [EventOut(id=e.id, title=e.title, description=e.description, location=e.location, starts_at=_utc(e.starts_at),
                     ends_at=_utc(e.ends_at), capacity=e.capacity, status=e.status, going_count=going.get(e.id, 0),
                     my_rsvp=e.id in mine) for e in events]


@router.get("", response_model=List[EventOut])
def list_events(
    scope: Literal["upcoming", "past"] = Query("upcoming"),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    q = db.query(GymEvent).filter(GymEvent.workspace_id == _gym(tenant))
    not_over = or_(GymEvent.ends_at >= now, (GymEvent.ends_at.is_(None)) & (GymEvent.starts_at >= now - DEFAULT_LENGTH))
    if scope == "upcoming":
        events = q.filter(not_over).order_by(GymEvent.starts_at).limit(100).all()
    else:
        events = q.filter(~not_over).order_by(GymEvent.starts_at.desc()).limit(100).all()
    return _out(db, tenant, events)


@router.post("", response_model=EventOut, status_code=201)
def create_event(data: EventIn, tenant: TenantContext = Depends(require_permission("classes.manage")), db: Session = Depends(get_db)):
    _check_times(data.starts_at, data.ends_at)
    event = GymEvent(workspace_id=_gym(tenant), created_by=tenant.user_id, starts_at=_utc(data.starts_at), ends_at=_utc(data.ends_at),
                     **data.model_dump(exclude={"starts_at", "ends_at", "notify_members"}))
    db.add(event)
    db.flush()
    if data.notify_members:
        _tell_members(db, event, f"New event: {event.title}", "Open Events to see the details and tell the gym you're coming.")
    record_audit(db, tenant.workspace_id, tenant.user_id, "event.created", resource_type="event", resource_id=event.id,
                 details={"title": event.title, "notified": data.notify_members})
    db.commit()
    return _out(db, tenant, [event])[0]


def _tell_members(db: Session, event: GymEvent, title: str, message: str, only: Optional[List[str]] = None) -> None:
    q = db.query(Member.user_id).filter(Member.workspace_id == event.workspace_id, Member.user_id.is_not(None),
                                        Member.status == MemberStatus.ACTIVE)
    if only is not None:
        q = q.filter(Member.id.in_(only or ["-"]))
    db.add_all(Notification(workspace_id=event.workspace_id, user_id=uid, title=title[:255], message=message,
                            action_url="/member/events", is_read=False) for (uid,) in q.distinct())


@router.put("/{event_id}", response_model=EventOut)
def update_event(event_id: str, data: EventUpdate, tenant: TenantContext = Depends(require_permission("classes.manage")),
                 db: Session = Depends(get_db)):
    event = _event_or_404(db, tenant, event_id)
    changes = data.model_dump(exclude_unset=True)
    if "starts_at" in changes and changes["starts_at"] is None:
        raise HTTPException(status_code=422, detail="An event needs a start time.")
    _check_times(changes.get("starts_at", event.starts_at), changes.get("ends_at", event.ends_at))
    for field, value in changes.items():
        setattr(event, field, _utc(value) if field in ("starts_at", "ends_at") else value)
    record_audit(db, tenant.workspace_id, tenant.user_id, "event.updated", resource_type="event", resource_id=event.id,
                 details={"fields": sorted(changes)})
    db.commit()
    return _out(db, tenant, [event])[0]


def _going_ids(db: Session, event: GymEvent) -> List[str]:
    return [m for (m,) in db.query(GymEventRsvp.member_id).filter(
        GymEventRsvp.workspace_id == event.workspace_id, GymEventRsvp.event_id == event.id, GymEventRsvp.status == "going")]


@router.post("/{event_id}/cancel", response_model=EventOut)
def cancel_event(event_id: str, tenant: TenantContext = Depends(require_permission("classes.manage")), db: Session = Depends(get_db)):
    event = _event_or_404(db, tenant, event_id)
    if event.status != "cancelled":
        event.status = "cancelled"
        _tell_members(db, event, f"Cancelled: {event.title}", "The gym has cancelled this event.", only=_going_ids(db, event))
        record_audit(db, tenant.workspace_id, tenant.user_id, "event.cancelled", resource_type="event", resource_id=event.id)
        db.commit()
    return _out(db, tenant, [event])[0]


@router.post("/{event_id}/rsvp", response_model=EventOut)
def rsvp(event_id: str, data: RsvpIn, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    event = _event_or_404(db, tenant, event_id, lock=True)  # so two people can't both take the last place
    me = _my_member(db, tenant)
    if me is None:
        raise HTTPException(status_code=403, detail="Only members of this gym can join its events.")
    row = db.query(GymEventRsvp).filter(GymEventRsvp.event_id == event.id, GymEventRsvp.member_id == me.id).first()
    if data.going and not (row and row.status == "going"):
        over = (_utc(event.ends_at) or _utc(event.starts_at) + DEFAULT_LENGTH) < datetime.now(timezone.utc)
        if event.status == "cancelled" or over:
            raise HTTPException(status_code=409, detail="This event is cancelled." if not over else "This event is over.")
        if event.capacity and len(_going_ids(db, event)) >= event.capacity:
            raise HTTPException(status_code=409, detail="This event is full.")
    if row:
        row.status = "going" if data.going else "cancelled"
    elif data.going:
        db.add(GymEventRsvp(workspace_id=tenant.workspace_id, event_id=event.id, member_id=me.id))
    db.commit()
    return _out(db, tenant, [event])[0]


@router.get("/{event_id}/attendees", response_model=List[Attendee])
def attendees(event_id: str, tenant: TenantContext = Depends(require_permission("members.view")), db: Session = Depends(get_db)):
    event = _event_or_404(db, tenant, event_id)
    members = db.query(Member).filter(Member.workspace_id == tenant.workspace_id, Member.id.in_(_going_ids(db, event) or ["-"])
                                      ).order_by(Member.first_name).all()
    return [Attendee(member_id=m.id, name=f"{m.first_name} {m.last_name or ''}".strip(), phone=m.phone, avatar_url=m.photo_url)
            for m in members]
