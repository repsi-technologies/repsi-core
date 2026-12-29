"""People flag an AI answer as wrong, unsafe or offensive; the REPSI team reviews it.

Google Play's AI-generated content policy asks for this inside the app. Reports go to super admins
only: a gym never learns what its members asked the AI or what they said about the answer.
"""
from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.audit import record_audit
from app.middleware.tenant import TenantContext
from app.models.ai import AiAnswerReport
from app.models.system import Notification
from app.models.user import User, Workspace

PLATFORM = "platform"
MAX_REPORTS_PER_DAY = 20
REVIEW_URL = "/superadmin/support"


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def file_report(db: Session, tenant: TenantContext, *, feature: str, reason: str, answer: str,
                details: Optional[str] = None) -> None:
    if not tenant.user_id:
        raise HTTPException(status_code=401, detail="Sign in to report an answer.")
    recent = db.scalar(select(func.count(AiAnswerReport.id)).where(
        AiAnswerReport.user_id == tenant.user_id, AiAnswerReport.created_at >= _now() - timedelta(days=1))) or 0
    if recent >= MAX_REPORTS_PER_DAY:
        raise HTTPException(status_code=429, detail="You've sent a lot of reports today. Please try again tomorrow.")
    db.add(AiAnswerReport(user_id=tenant.user_id, workspace_id=tenant.workspace_id, feature=feature, reason=reason,
                          details=(details or "").strip() or None, answer=answer.strip(), status="open"))
    _notify_team(db)
    db.commit()


def _notify_team(db: Session) -> None:
    """One unread notice per super admin is enough, however many reports are waiting."""
    waiting = set(db.scalars(select(Notification.user_id).where(
        Notification.workspace_id == PLATFORM, Notification.action_url == REVIEW_URL, Notification.is_read.is_(False))))
    for uid in db.scalars(select(User.id).where(User.is_superadmin.is_(True), User.is_active.is_(True))):
        if uid not in waiting:
            db.add(Notification(workspace_id=PLATFORM, user_id=uid, title="AI answer reported",
                                message="Someone reported an AI answer. Please review it.",
                                action_url=REVIEW_URL, is_read=False))


def _view(r: AiAnswerReport, workspace_name: Optional[str]) -> dict:
    # Who sent it is left out: reviewing the answer does not need the person.
    return {"id": r.id, "feature": r.feature, "reason": r.reason, "details": r.details, "answer": r.answer,
            "status": r.status, "note": r.note, "workspace_name": workspace_name, "created_at": r.created_at,
            "reviewed_at": r.reviewed_at}


def list_reports(db: Session, status: Optional[str], limit: int, offset: int) -> dict:
    q = select(AiAnswerReport, Workspace.name).outerjoin(Workspace, Workspace.id == AiAnswerReport.workspace_id)
    if status:
        q = q.where(AiAnswerReport.status == status)
    rows = db.execute(q.order_by(AiAnswerReport.created_at.desc(), AiAnswerReport.id).offset(offset).limit(limit)).all()
    waiting = db.scalar(select(func.count(AiAnswerReport.id)).where(AiAnswerReport.status == "open")) or 0
    return {"open": waiting, "items": [_view(r, name) for r, name in rows]}


def review_report(db: Session, report_id: str, admin_id: str, status: str, note: Optional[str]) -> dict:
    r = db.get(AiAnswerReport, report_id)
    if r is None:
        raise HTTPException(status_code=404, detail="Report not found.")
    before, r.status = r.status, status
    if note is not None:
        r.note = note.strip() or None
    r.reviewed_by_user_id, r.reviewed_at = (admin_id, _now()) if status == "reviewed" else (None, None)
    record_audit(db, r.workspace_id or PLATFORM, admin_id, "ai_answer_report_updated", resource_type="ai_answer_report",
                 resource_id=r.id, details={"from": before, "to": status})
    db.commit()
    ws = db.get(Workspace, r.workspace_id) if r.workspace_id else None
    return _view(r, ws.name if ws else None)
