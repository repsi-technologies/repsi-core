"""
A solo trainer's own space: a workspace with kind = "coaching", owned by the trainer, who is also its only
trainer. Clients are ordinary members of it, so plans, payments, workouts, diet plans, progress, chat and
reminders are the same code a gym uses. What is different lives here: the one-step set-up, online session
links, what needs the trainer's attention today, and form-check videos.
"""
from __future__ import annotations

from datetime import datetime, timedelta, timezone
from typing import Optional
from urllib.parse import urlsplit

from fastapi import HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.audit import record_audit
from app.core.currency import currency_for_country
from app.core.phone import require_phone
from app.models.member import Member, MemberStatus, Membership, MembershipPlan
from app.models.personal import GymJoinRequest
from app.models.system import Notification
from app.models.trainer import FormCheck, SessionStatus, Trainer, TrainerStatus, TrainingSession
from app.models.user import User, UserRole, Workspace, WorkspaceMember
from app.services.tool_access import COACHING

JOIN_EARLY = timedelta(minutes=15)  # "Join video call" appears this long before the start
SOON = timedelta(minutes=60)
DAY_BEFORE = timedelta(hours=24)


def https_link(raw: Optional[str], what: str = "meeting link") -> Optional[str]:
    """The link if it is a plain https address, None when empty, 422 otherwise."""
    link = (raw or "").strip()
    if not link:
        return None
    parts = urlsplit(link)
    if (parts.scheme != "https" or not parts.hostname or "." not in parts.hostname or parts.username
            or any(c.isspace() for c in link) or len(link) > 500):
        raise HTTPException(status_code=422, detail=f"Enter a {what} that starts with https://")
    return link


def session_link(db: Session, workspace_id: str, online: bool, link: Optional[str]) -> Optional[str]:
    """The meeting link to store on a session: the given one, else the trainer's saved one."""
    if not online:
        return None
    ws = db.get(Workspace, workspace_id)
    out = https_link(link) or (ws.default_meeting_link if ws else None)
    if not out:
        raise HTTPException(status_code=422, detail="Add a meeting link for the online session, or save one in your settings.")
    return out


def names(db: Session, workspace_id: str, trainer_ids: set, member_ids: set) -> dict:
    out = dict(db.execute(select(Trainer.id, Trainer.name).where(
        Trainer.workspace_id == workspace_id, Trainer.id.in_(trainer_ids - {None} or {"-"}))).all())
    for mid, first, last in db.execute(select(Member.id, Member.first_name, Member.last_name).where(
            Member.workspace_id == workspace_id, Member.id.in_(member_ids - {None} or {"-"}))):
        out[mid] = f"{first} {last or ''}".strip()
    return out


def owned(db: Session, user: User) -> Optional[Workspace]:
    return (
        db.query(Workspace).join(WorkspaceMember, WorkspaceMember.workspace_id == Workspace.id)
        .filter(Workspace.kind == COACHING, Workspace.is_active == True, WorkspaceMember.user_id == user.id,
                WorkspaceMember.role == UserRole.OWNER, WorkspaceMember.is_active == True).first())


def create(db: Session, user: User, name: Optional[str], phone: str, phone_country: str, city: Optional[str],
           specialization: Optional[str], experience: Optional[str], bio: Optional[str],
           meeting_link: Optional[str], tz: str) -> tuple[Workspace, bool]:
    """The trainer's space, ready to use. One per person: asking again returns the one they have."""
    from app.services.auth import AuthService, real_email
    from app.services.billing import BillingService
    from app.services.organization import OrganizationService

    db.query(User).filter(User.id == user.id).with_for_update().first()  # two taps on "Finish" make one space
    existing = owned(db, user)
    if existing is not None:
        return existing, False
    number = require_phone(phone, phone_country, "phone")
    link = https_link(meeting_link)
    title = (name or "").strip() or f"{user.full_name.strip()} Coaching"
    svc = OrganizationService(db)
    title = svc._validate_name(None, title, "OWNER")
    ws = Workspace(
        name=title, slug=AuthService(db).unique_slug(title), kind=COACHING, gym_type="Personal Training", phone=number,
        email=real_email(user.email), city=(city or "").strip() or None, country_code=phone_country, country="India" if phone_country == "IN" else None,
        timezone=tz, currency=currency_for_country(phone_country), locale="en-IN" if phone_country == "IN" else "en", default_language=user.preferred_language or "en",
        default_meeting_link=link, trainers_needed=1, is_active=True, onboarding_completed=True, onboarding_step=5)
    db.add(ws)
    db.flush()
    db.add(WorkspaceMember(workspace_id=ws.id, user_id=user.id, role=UserRole.OWNER, is_active=True))
    db.add(Trainer(workspace_id=ws.id, user_id=user.id, name=user.full_name, email=real_email(user.email), phone=number,
                   specialization=(specialization or "").strip() or "Personal Training",
                   experience=(experience or "").strip() or None, bio=(bio or "").strip() or None,
                   status=TrainerStatus.ACTIVE, is_active=True))
    svc._ensure_primary_branch(ws)  # attendance and payments expect a place to belong to
    record_audit(db, ws.id, user.id, "coaching_space.created", resource_type="workspace", resource_id=ws.id)
    db.commit()
    BillingService.get_or_create_workspace_subscription(db, ws.id)
    db.refresh(ws)
    return ws, True


def me(db: Session, workspace_id: str) -> Trainer:
    row = db.query(Trainer).filter(Trainer.workspace_id == workspace_id).order_by(Trainer.created_at).first()
    if row is None:
        raise HTTPException(status_code=404, detail="Trainer profile not found.")
    return row


def _session(a: TrainingSession, member: Optional[Member]) -> dict:
    from app.services.booking import aware

    start = aware(a.scheduled_at)
    return {"id": a.id, "title": a.title, "starts_at": start, "duration_minutes": a.duration_minutes,
            "status": a.status.value, "location": a.location, "online": bool(a.meeting_link), "meeting_link": a.meeting_link,
            "join_opens_at": start - JOIN_EARLY if a.meeting_link else None, "member_id": a.client_id,
            "member_name": f"{member.first_name} {member.last_name or ''}".strip() if member else None,
            "member_phone": member.phone if member else None}


def today(db: Session, workspace_id: str) -> dict:
    """Everything that needs the trainer today, from the same records the other screens use."""
    from app.repositories.finance import FinanceRepository
    from app.services.finance_ops import outstanding_dues
    from app.services.membership_lifecycle import gym_midnight_utc, workspace_now

    now = workspace_now(db, workspace_id)
    day = now.date()
    lo, hi = gym_midnight_utc(now, day), gym_midnight_utc(now, day + timedelta(days=1))
    rows = db.execute(
        select(TrainingSession, Member).outerjoin(Member, Member.id == TrainingSession.client_id)
        .where(TrainingSession.workspace_id == workspace_id, TrainingSession.scheduled_at >= lo,
               TrainingSession.scheduled_at < hi, TrainingSession.status != SessionStatus.CANCELLED)
        .order_by(TrainingSession.scheduled_at)).all()

    ending = []
    for ms, member, plan in db.execute(
            select(Membership, Member, MembershipPlan).join(Member, Member.id == Membership.member_id)
            .join(MembershipPlan, MembershipPlan.id == Membership.plan_id)
            .where(Membership.workspace_id == workspace_id, Membership.status == MemberStatus.ACTIVE,
                   Membership.end_date >= day, Membership.end_date <= day + timedelta(days=7))
            .order_by(Membership.end_date)):
        renewed = db.scalar(select(Membership.id).where(
            Membership.workspace_id == workspace_id, Membership.member_id == member.id, Membership.id != ms.id,
            Membership.status == MemberStatus.ACTIVE, Membership.end_date > ms.end_date))
        if not renewed:
            ending.append({"member_id": member.id, "name": f"{member.first_name} {member.last_name or ''}".strip(),
                           "phone": member.phone, "plan_name": plan.name, "end_date": ms.end_date,
                           "days_left": (ms.end_date - day).days})
    dues = outstanding_dues(db, workspace_id, day)
    clients = db.scalar(select(func.count(Member.id)).where(
        Member.workspace_id == workspace_id, Member.status == MemberStatus.ACTIVE)) or 0
    return {
        "date": day, "sessions": [_session(a, m) for a, m in rows], "active_clients": clients,
        "plans_ending": ending,
        "fees_due": [{"member_id": d["member_id"], "name": d["member_name"], "phone": d["phone"],
                      "amount": d["balance"], "due_date": d["due_date"], "days_overdue": d["days_overdue"]} for d in dues],
        "fees_due_total": round(sum(d["balance"] for d in dues), 2),
        "collected_this_month": FinanceRepository(db, workspace_id).get_monthly_revenue(),
        "join_requests": db.scalar(select(func.count(GymJoinRequest.id)).where(
            GymJoinRequest.workspace_id == workspace_id, GymJoinRequest.status == "pending",
            GymJoinRequest.direction == "request")) or 0,
        "form_checks": db.scalar(select(func.count(FormCheck.id)).where(
            FormCheck.workspace_id == workspace_id, FormCheck.reviewed_at.is_(None))) or 0,
    }


# ─── Reminders ─────────────────────────────────────────────────────────────

def send_session_reminders(db: Session, now: Optional[datetime] = None) -> dict:
    """A day before and an hour before, to the client; an hour before, to the trainer. Safe to run often:
    each reminder is keyed by the session and its start time, so moving a session reminds again."""
    from app.services.booking import aware, describe_when
    from app.services.notify import safe_notify

    now = now or datetime.now(timezone.utc)
    sent = {"day_before": 0, "soon": 0}
    rows = db.execute(
        select(TrainingSession, Trainer).join(Workspace, Workspace.id == TrainingSession.workspace_id)
        .join(Trainer, Trainer.id == TrainingSession.trainer_id)
        .where(Workspace.kind == COACHING, Workspace.is_active.is_(True), TrainingSession.status == SessionStatus.SCHEDULED,
               TrainingSession.scheduled_at > now, TrainingSession.scheduled_at <= now + DAY_BEFORE)).all()
    for appt, trainer in rows:
        start = aware(appt.scheduled_at)
        soon = start - now <= SOON
        # Booked less than a day ahead: the booking message already told them.
        if not soon and aware(appt.created_at) > start - DAY_BEFORE:
            continue
        kind, key = ("soon" if soon else "day_before"), f"{appt.id}:{start.isoformat()}:{'soon' if soon else 'day'}"
        when = describe_when(db, appt.workspace_id, start)
        member = db.get(Member, appt.client_id) if appt.client_id else None
        if member is not None and member.status == MemberStatus.ACTIVE:
            if safe_notify(db, member, "session_reminder", key, action_url="/member/sessions",
                           variables={"trainer_name": trainer.name, "when": when}):
                sent[kind] += 1
        if soon and trainer.user_id:
            url = f"/coach/sessions/{appt.id}?at={int(start.timestamp())}"
            if not db.scalar(select(Notification.id).where(
                    Notification.workspace_id == appt.workspace_id, Notification.user_id == trainer.user_id,
                    Notification.action_url == url)):
                who = f"{member.first_name} {member.last_name or ''}".strip() if member else appt.title
                db.add(Notification(workspace_id=appt.workspace_id, user_id=trainer.user_id, title=f"Session soon: {who}"[:255],
                                    message=f"{appt.title}, {when}.", action_url=url, is_read=False))
        db.commit()
    return sent
