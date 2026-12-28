"""Solo trainers: their Today page and settings, and the parts of a client's record only coaching uses."""
from typing import Optional

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from app.core.audit import record_audit
from app.core.database import get_db
from app.middleware.tenant import TenantContext, get_current_tenant
from app.models.member import Member
from app.models.system import Notification
from app.models.trainer import FormCheck
from app.models.user import Workspace
from app.services import coaching_space as svc
from app.services.tool_access import COACHING

router = APIRouter(prefix="/coach", tags=["Solo trainers"])


def _space(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)) -> Workspace:
    ws = db.get(Workspace, tenant.workspace_id) if tenant.workspace_id else None
    if ws is None or ws.kind != COACHING:
        raise HTTPException(status_code=404, detail="This is for solo trainers and their clients.")
    return ws


def _as_trainer(tenant: TenantContext = Depends(get_current_tenant), ws: Workspace = Depends(_space)) -> Workspace:
    if tenant.role not in ("OWNER", "SUPER_ADMIN"):
        raise HTTPException(status_code=403, detail="Only the trainer can open this.")
    return ws


def _client(db: Session, ws: Workspace, tenant: TenantContext, member_id: Optional[str]) -> Member:
    """The trainer names a client; a client can only ever be themselves (their own id, or "me")."""
    q = db.query(Member).filter(Member.workspace_id == ws.id)
    member = q.filter(Member.user_id == tenant.user_id).first() if tenant.role == "USER" else q.filter(Member.id == member_id).first()
    if member is None or (tenant.role == "USER" and member_id and member_id not in ("me", member.id)):
        raise HTTPException(status_code=404, detail="Client not found.")
    return member


@router.get("/today")
def today(ws: Workspace = Depends(_as_trainer), db: Session = Depends(get_db)):
    return svc.today(db, ws.id)


class CoachSettings(BaseModel):
    model_config = ConfigDict(extra="forbid")

    default_meeting_link: Optional[str] = Field(default=None, max_length=500)  # "" clears it
    specialization: Optional[str] = Field(default=None, max_length=150)
    experience: Optional[str] = Field(default=None, max_length=100)
    bio: Optional[str] = Field(default=None, max_length=2000)


def _settings(db: Session, ws: Workspace) -> dict:
    t = svc.me(db, ws.id)
    return {"trainer_id": t.id, "name": ws.name, "phone": ws.phone, "city": ws.city, "join_code": ws.slug,
            "default_meeting_link": ws.default_meeting_link, "specialization": t.specialization,
            "experience": t.experience, "bio": t.bio}


@router.get("/settings")
def get_settings(ws: Workspace = Depends(_as_trainer), db: Session = Depends(get_db)):
    return _settings(db, ws)


@router.put("/settings")
def put_settings(data: CoachSettings, ws: Workspace = Depends(_as_trainer), db: Session = Depends(get_db)):
    values = data.model_dump(exclude_unset=True)
    if "default_meeting_link" in values:
        ws.default_meeting_link = svc.https_link(values.pop("default_meeting_link"))
    trainer = svc.me(db, ws.id)
    for key, value in values.items():
        setattr(trainer, key, (value or "").strip() or None)
    db.commit()
    return _settings(db, ws)


class Injuries(BaseModel):
    injuries: str = Field(default="", max_length=2000)


@router.get("/clients/{member_id}/injuries")
def get_injuries(member_id: str, tenant: TenantContext = Depends(get_current_tenant), ws: Workspace = Depends(_space),
                 db: Session = Depends(get_db)):
    return {"injuries": _client(db, ws, tenant, member_id).injuries}


@router.put("/clients/{member_id}/injuries")
def put_injuries(member_id: str, data: Injuries, tenant: TenantContext = Depends(get_current_tenant),
                 ws: Workspace = Depends(_space), db: Session = Depends(get_db)):
    """The trainer or the client can keep this up to date."""
    member = _client(db, ws, tenant, member_id)
    member.injuries = data.injuries.strip() or None
    # Health details stay out of the audit log; it only says that they changed and who changed them.
    record_audit(db, ws.id, tenant.user_id, "client.injuries_updated", resource_type="member", resource_id=member.id)
    db.commit()
    return {"injuries": member.injuries}


# ─── Form checks ───────────────────────────────────────────────────────────

class FormCheckIn(BaseModel):
    exercise: str = Field(min_length=2, max_length=120)
    video_url: str = Field(min_length=9, max_length=500)
    note: Optional[str] = Field(default=None, max_length=1000)


class FeedbackIn(BaseModel):
    feedback: str = Field(min_length=2, max_length=2000)


def _check(f: FormCheck, name: Optional[str] = None) -> dict:
    return {"id": f.id, "member_id": f.member_id, "member_name": name, "exercise": f.exercise, "video_url": f.video_url,
            "note": f.note, "feedback": f.feedback, "reviewed_at": f.reviewed_at, "created_at": f.created_at}


@router.get("/form-checks")
def list_form_checks(member_id: Optional[str] = None, tenant: TenantContext = Depends(get_current_tenant),
                     ws: Workspace = Depends(_space), db: Session = Depends(get_db)):
    q = db.query(FormCheck, Member).join(Member, Member.id == FormCheck.member_id).filter(FormCheck.workspace_id == ws.id)
    if tenant.role == "USER" or member_id:
        q = q.filter(FormCheck.member_id == _client(db, ws, tenant, member_id).id)
    return [_check(f, f"{m.first_name} {m.last_name or ''}".strip())
            for f, m in q.order_by(FormCheck.created_at.desc()).limit(200)]


@router.post("/form-checks", status_code=201)
def send_form_check(data: FormCheckIn, tenant: TenantContext = Depends(get_current_tenant),
                    ws: Workspace = Depends(_space), db: Session = Depends(get_db)):
    if tenant.role != "USER":
        raise HTTPException(status_code=403, detail="Clients send form checks; you answer them.")
    member = _client(db, ws, tenant, None)
    row = FormCheck(workspace_id=ws.id, member_id=member.id, exercise=data.exercise.strip(),
                    video_url=svc.https_link(data.video_url, "video link"), note=(data.note or "").strip() or None)
    db.add(row)
    db.flush()
    trainer = svc.me(db, ws.id)
    if trainer.user_id:
        db.add(Notification(workspace_id=ws.id, user_id=trainer.user_id, title=f"Form check from {member.first_name}"[:255],
                            message=f"{row.exercise}: watch it and reply with your feedback.",
                            action_url=f"/coach/form-checks/{row.id}", is_read=False))
    db.commit()
    return _check(row)


@router.post("/form-checks/{check_id}/feedback")
def answer_form_check(check_id: str, data: FeedbackIn, ws: Workspace = Depends(_as_trainer), db: Session = Depends(get_db)):
    row = db.query(FormCheck).filter(FormCheck.workspace_id == ws.id, FormCheck.id == check_id).first()
    if row is None:
        raise HTTPException(status_code=404, detail="Form check not found.")
    first_time = row.reviewed_at is None
    row.feedback, row.reviewed_at = data.feedback.strip(), datetime.now(timezone.utc)
    member = db.get(Member, row.member_id)
    if first_time and member and member.user_id:
        db.add(Notification(workspace_id=ws.id, user_id=member.user_id, title=f"Feedback on your {row.exercise}"[:255],
                            message=row.feedback[:500], action_url="/member/form-checks", is_read=False))
    db.commit()
    return _check(row)
