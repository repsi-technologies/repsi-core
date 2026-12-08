"""Super admin Email & Notification center, plus the user-facing consent, unsubscribe and click endpoints."""
from datetime import datetime, timedelta, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from pydantic import BaseModel, Field, field_validator
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.database import get_db
from app.core.rate_limit import client_ip, enforce_rate_limit
from app.middleware.tenant import TenantContext, get_current_tenant
from app.models.communication import PLATFORM_WORKSPACE_ID, MessageTemplate
from app.models.platform_admin import PlatformCampaign, PlatformCampaignRecipient, PlatformCommPreference
from app.models.user import User
from app.services import platform_analytics as pa
from app.services import platform_comms as comms
from app.services import superadmin_rbac as rbac
from app.services.superadmin_rbac import AdminContext, audit, require

router = APIRouter(prefix="/superadmin/comms", tags=["Super Admin · Communications"])
user_router = APIRouter(prefix="/platform-comms", tags=["Platform communications"])


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _naive(dt: Optional[datetime]) -> Optional[datetime]:
    if dt is None:
        return None
    return dt.astimezone(timezone.utc).replace(tzinfo=None) if dt.tzinfo else dt


@router.get("/meta")
def meta(ctx: AdminContext = Depends(require("comms.read"))):
    from app.core.push import push_configured

    return {"categories": comms.CATEGORIES, "audience_kinds": comms.AUDIENCE_KINDS, "segments": pa.SEGMENTS,
            "needs_consent": sorted(comms.NEEDS_CONSENT),
            "email_configured": comms.smtp_configured(), "push_configured": push_configured(),
            "limits": {"recipients_per_hour": comms.MAX_RECIPIENTS_PER_HOUR, "campaigns_per_hour": comms.MAX_CAMPAIGNS_PER_HOUR}}


# ─── Templates ────────────────────────────────────────────────────────────

class TemplateIn(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    channel: Literal["email", "in_app", "push"] = "email"
    category: Literal["announcement", "promotional", "warning", "renewal_reminder", "transactional"] = "announcement"
    subject: Optional[str] = Field(default=None, max_length=255)
    body: str = Field(min_length=2, max_length=10000)


def _tpl(t: MessageTemplate) -> dict:
    return {"id": t.id, "name": t.name, "channel": t.channel, "category": t.category, "subject": t.subject, "body": t.body,
            "is_active": t.is_active, "created_at": t.created_at, "updated_at": t.updated_at}


@router.get("/templates")
def list_templates(ctx: AdminContext = Depends(require("comms.read")), db: Session = Depends(get_db)):
    rows = db.scalars(select(MessageTemplate).where(MessageTemplate.workspace_id == PLATFORM_WORKSPACE_ID,
                                                    MessageTemplate.is_active.is_(True)).order_by(MessageTemplate.name))
    return [_tpl(t) for t in rows]


@router.post("/templates", status_code=201)
def create_template(data: TemplateIn, ctx: AdminContext = Depends(require("comms.send")), db: Session = Depends(get_db)):
    if db.query(MessageTemplate).filter_by(workspace_id=PLATFORM_WORKSPACE_ID, name=data.name.strip()).first():
        raise HTTPException(status_code=409, detail="A template with this name already exists.")
    t = MessageTemplate(workspace_id=PLATFORM_WORKSPACE_ID, created_by=ctx.id, **{**data.model_dump(), "name": data.name.strip()})
    db.add(t)
    db.flush()
    audit(db, ctx, "COMM_TEMPLATE_CREATED", resource_type="template", resource_id=t.id, after={"name": t.name})
    db.commit()
    return _tpl(t)


@router.put("/templates/{template_id}")
def update_template(template_id: str, data: TemplateIn, ctx: AdminContext = Depends(require("comms.send")), db: Session = Depends(get_db)):
    t = db.get(MessageTemplate, template_id)
    if t is None or t.workspace_id != PLATFORM_WORKSPACE_ID:
        raise HTTPException(status_code=404, detail="Template not found.")
    before = _tpl(t)
    for k, v in data.model_dump().items():
        setattr(t, k, v.strip() if k == "name" else v)
    audit(db, ctx, "COMM_TEMPLATE_UPDATED", resource_type="template", resource_id=t.id, before={"name": before["name"], "body": before["body"]},
          after={"name": t.name, "body": t.body})
    db.commit()
    return _tpl(t)


@router.delete("/templates/{template_id}")
def delete_template(template_id: str, ctx: AdminContext = Depends(require("comms.send")), db: Session = Depends(get_db)):
    t = db.get(MessageTemplate, template_id)
    if t is None or t.workspace_id != PLATFORM_WORKSPACE_ID:
        raise HTTPException(status_code=404, detail="Template not found.")
    t.is_active = False
    audit(db, ctx, "COMM_TEMPLATE_DELETED", resource_type="template", resource_id=t.id)
    db.commit()
    return {"status": "deleted"}


# ─── Campaigns ────────────────────────────────────────────────────────────

class CampaignIn(BaseModel):
    kind: Literal["email", "notification"]
    category: Literal["announcement", "promotional", "warning", "renewal_reminder", "transactional"] = "announcement"
    title: str = Field(min_length=2, max_length=200)
    body: str = Field(min_length=2, max_length=10000)
    channels: Optional[list[Literal["email", "in_app", "push"]]] = None
    audience: dict
    action_url: Optional[str] = Field(default=None, max_length=512)
    icon: Optional[str] = Field(default=None, max_length=40)
    template_id: Optional[str] = None
    send: Literal["now", "schedule", "draft"] = "now"
    scheduled_at: Optional[datetime] = None

    @field_validator("action_url")
    @classmethod
    def _url(cls, v):
        if v and not (v.startswith("https://") or (v.startswith("/") and not v.startswith("//"))):
            raise ValueError("Action link must be https:// or an in-app path starting with /")
        return v or None


def _camp(c: PlatformCampaign, sender: Optional[User] = None) -> dict:
    return {"id": c.id, "kind": c.kind, "category": c.category, "title": c.title, "body": c.body, "channels": c.channels,
            "icon": c.icon, "action_url": c.action_url, "audience": c.audience, "status": c.status, "scheduled_at": c.scheduled_at,
            "started_at": c.started_at, "completed_at": c.completed_at, "created_at": c.created_at,
            "recipient_count": c.recipient_count, "sent_count": c.sent_count, "failed_count": c.failed_count,
            "skipped_count": c.skipped_count, "click_count": c.click_count, "created_by": c.created_by,
            "sender": sender.full_name if sender else None}


@router.post("/audience/preview")
def audience_preview(body: dict, ctx: AdminContext = Depends(require("comms.read")), db: Session = Depends(get_db)):
    return comms.preview(db, body.get("audience") or {}, body.get("category", "announcement"), body.get("kind", "email"))


@router.post("/campaigns", status_code=201)
def create_campaign(data: CampaignIn, ctx: AdminContext = Depends(require("comms.send")), db: Session = Depends(get_db)):
    channels = data.channels or (["email"] if data.kind == "email" else ["in_app"])
    if data.kind == "email" and channels != ["email"]:
        raise HTTPException(status_code=422, detail="Email campaigns use the email channel only.")
    if data.kind == "notification" and ("email" in channels or not channels):
        raise HTTPException(status_code=422, detail="Notifications use in_app and/or push.")
    users = comms.resolve_audience(db, data.audience)
    if not users:
        raise HTTPException(status_code=422, detail="No users match this audience.")
    if data.send == "schedule":
        when = _naive(data.scheduled_at)
        if when is None or when <= _now() + timedelta(seconds=30):
            raise HTTPException(status_code=422, detail="Choose a time in the future.")
    comms.enforce_rate_limit(db, ctx.id, len(users))
    camp = PlatformCampaign(kind=data.kind, category=data.category, title=data.title.strip(), body=data.body, channels=list(dict.fromkeys(channels)),
                            icon=data.icon, action_url=data.action_url, audience=data.audience, template_id=data.template_id,
                            status="draft", recipient_count=len(users), created_by=ctx.id)
    if data.send == "schedule":
        camp.status, camp.scheduled_at = "scheduled", _naive(data.scheduled_at)
    elif data.send == "now" and len(users) > comms.INLINE_SEND_LIMIT:
        camp.status, camp.scheduled_at = "scheduled", _now()  # the background job delivers large sends
    db.add(camp)
    db.flush()
    audit(db, ctx, "CAMPAIGN_CREATED", resource_type="campaign", resource_id=camp.id,
          after={"kind": camp.kind, "category": camp.category, "title": camp.title, "audience": camp.audience,
                 "recipients": len(users), "mode": data.send})
    db.commit()
    if data.send == "now" and camp.status == "draft":
        comms.run_campaign(db, camp)
        audit(db, ctx, "CAMPAIGN_SENT", resource_type="campaign", resource_id=camp.id,
              note=f"sent={camp.sent_count} failed={camp.failed_count} skipped={camp.skipped_count}")
        db.commit()
    return _camp(camp, ctx.user)


@router.get("/campaigns")
def list_campaigns(response: Response, kind: Optional[Literal["email", "notification"]] = None, status: Optional[str] = None,
                   limit: int = Query(25, ge=1, le=100), offset: int = Query(0, ge=0),
                   ctx: AdminContext = Depends(require("comms.read")), db: Session = Depends(get_db)):
    stmt = select(PlatformCampaign)
    if kind:
        stmt = stmt.where(PlatformCampaign.kind == kind)
    if status:
        stmt = stmt.where(PlatformCampaign.status == status)
    response.headers["X-Total-Count"] = str(db.scalar(select(func.count()).select_from(stmt.subquery())) or 0)
    rows = db.scalars(stmt.order_by(PlatformCampaign.created_at.desc()).offset(offset).limit(limit)).all()
    senders = {u.id: u for u in db.scalars(select(User).where(User.id.in_({r.created_by for r in rows if r.created_by} or {"-"})))}
    return [_camp(c, senders.get(c.created_by)) for c in rows]


@router.get("/campaigns/{campaign_id}")
def get_campaign(campaign_id: str, status: Optional[str] = None, limit: int = Query(50, ge=1, le=200), offset: int = Query(0, ge=0),
                 ctx: AdminContext = Depends(require("comms.read")), db: Session = Depends(get_db)):
    c = db.get(PlatformCampaign, campaign_id)
    if c is None:
        raise HTTPException(status_code=404, detail="Campaign not found.")
    breakdown = dict(db.execute(select(PlatformCampaignRecipient.status, func.count(PlatformCampaignRecipient.id)).where(
        PlatformCampaignRecipient.campaign_id == c.id).group_by(PlatformCampaignRecipient.status)).all())
    stmt = select(PlatformCampaignRecipient).where(PlatformCampaignRecipient.campaign_id == c.id)
    if status:
        stmt = stmt.where(PlatformCampaignRecipient.status == status)
    recips = db.scalars(stmt.order_by(PlatformCampaignRecipient.created_at).offset(offset).limit(limit)).all()
    return {**_camp(c, db.get(User, c.created_by) if c.created_by else None), "breakdown": breakdown,
            "recipients": [{"id": r.id, "user_id": r.user_id, "email": r.email, "channel": r.channel, "status": r.status,
                            "error": r.error, "sent_at": r.sent_at, "clicked_at": r.clicked_at} for r in recips]}


@router.post("/campaigns/{campaign_id}/send")
def send_draft(campaign_id: str, ctx: AdminContext = Depends(require("comms.send")), db: Session = Depends(get_db)):
    c = db.get(PlatformCampaign, campaign_id)
    if c is None:
        raise HTTPException(status_code=404, detail="Campaign not found.")
    if c.status not in ("draft", "scheduled"):
        raise HTTPException(status_code=409, detail=f"A {c.status} campaign cannot be sent.")
    comms.run_campaign(db, c)
    audit(db, ctx, "CAMPAIGN_SENT", resource_type="campaign", resource_id=c.id, note=f"sent={c.sent_count} failed={c.failed_count}")
    db.commit()
    return _camp(c, ctx.user)


@router.post("/campaigns/{campaign_id}/cancel")
def cancel_campaign(campaign_id: str, ctx: AdminContext = Depends(require("comms.send")), db: Session = Depends(get_db)):
    c = db.get(PlatformCampaign, campaign_id)
    if c is None:
        raise HTTPException(status_code=404, detail="Campaign not found.")
    if c.status not in ("draft", "scheduled", "sending"):
        raise HTTPException(status_code=409, detail="Only unsent campaigns can be cancelled.")
    c.status = "cancelled"
    db.query(PlatformCampaignRecipient).filter(PlatformCampaignRecipient.campaign_id == c.id,
                                               PlatformCampaignRecipient.status == "queued").delete()
    audit(db, ctx, "CAMPAIGN_CANCELLED", resource_type="campaign", resource_id=c.id)
    db.commit()
    return _camp(c, ctx.user)


@router.post("/campaigns/{campaign_id}/retry")
def retry_failed(campaign_id: str, ctx: AdminContext = Depends(require("comms.send")), db: Session = Depends(get_db)):
    """Re-queues failed and bounced... failed only (bounced addresses stay bounced) and resends them."""
    c = db.get(PlatformCampaign, campaign_id)
    if c is None:
        raise HTTPException(status_code=404, detail="Campaign not found.")
    n = db.query(PlatformCampaignRecipient).filter(PlatformCampaignRecipient.campaign_id == c.id,
                                                   PlatformCampaignRecipient.status == "failed").update(
        {"status": "queued", "error": None}, synchronize_session=False)
    if n == 0:
        raise HTTPException(status_code=409, detail="There are no failed deliveries to retry.")
    c.status = "sending"
    db.commit()
    comms.run_campaign(db, c)
    audit(db, ctx, "CAMPAIGN_RETRIED", resource_type="campaign", resource_id=c.id, note=f"{n} retried")
    db.commit()
    return _camp(c, ctx.user)


# ─── Email history ────────────────────────────────────────────────────────

@router.get("/history")
def email_history(response: Response, status: Optional[str] = None, q: Optional[str] = Query(None, max_length=100),
                  start: Optional[str] = None, end: Optional[str] = None, channel: Literal["email", "in_app", "push"] = "email",
                  limit: int = Query(50, ge=1, le=200), offset: int = Query(0, ge=0),
                  ctx: AdminContext = Depends(require("comms.read")), db: Session = Depends(get_db)):
    stmt = (select(PlatformCampaignRecipient, PlatformCampaign).join(PlatformCampaign, PlatformCampaign.id == PlatformCampaignRecipient.campaign_id)
            .where(PlatformCampaignRecipient.channel == channel))
    if status:
        stmt = stmt.where(PlatformCampaignRecipient.status == status)
    if q:
        like = f"%{q.strip().lower()}%"
        stmt = stmt.where(or_(func.lower(func.coalesce(PlatformCampaignRecipient.email, "")).like(like), func.lower(PlatformCampaign.title).like(like)))
    if start:
        stmt = stmt.where(PlatformCampaignRecipient.created_at >= pa.parse_day(start, _now()))
    if end:
        stmt = stmt.where(PlatformCampaignRecipient.created_at < pa.parse_day(end, _now()) + timedelta(days=1))
    response.headers["X-Total-Count"] = str(db.scalar(select(func.count()).select_from(stmt.subquery())) or 0)
    rows = db.execute(stmt.order_by(PlatformCampaignRecipient.created_at.desc()).offset(offset).limit(limit)).all()
    senders = {u.id: u for u in db.scalars(select(User).where(User.id.in_({c.created_by for _, c in rows if c.created_by} or {"-"})))}
    return [{"id": r.id, "campaign_id": c.id, "recipient": r.email, "user_id": r.user_id, "subject": c.title, "category": c.category,
             "status": r.status, "error": r.error, "sent_at": r.sent_at, "queued_at": r.created_at, "clicked_at": r.clicked_at,
             "sender": senders[c.created_by].full_name if c.created_by in senders else None} for r, c in rows]


@router.get("/history/summary")
def history_summary(days: int = Query(30, ge=1, le=365), ctx: AdminContext = Depends(require("comms.read")), db: Session = Depends(get_db)):
    since = _now() - timedelta(days=days)
    out = {}
    for ch in ("email", "in_app", "push"):
        out[ch] = dict(db.execute(select(PlatformCampaignRecipient.status, func.count(PlatformCampaignRecipient.id)).where(
            PlatformCampaignRecipient.channel == ch, PlatformCampaignRecipient.created_at >= since)
            .group_by(PlatformCampaignRecipient.status)).all())
    clicks = db.scalar(select(func.count(PlatformCampaignRecipient.id)).where(
        PlatformCampaignRecipient.clicked_at.is_not(None), PlatformCampaignRecipient.created_at >= since)) or 0
    return {"days": days, "by_channel": out, "clicks": clicks}


# ─── User-facing: consent, unsubscribe, clicks ────────────────────────────

class PrefIn(BaseModel):
    promotional_opt_in: bool


@user_router.get("/preferences")
def get_prefs(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    p = db.query(PlatformCommPreference).filter_by(user_id=tenant.user_id).first()
    return {"promotional_opt_in": bool(p and p.promotional_opt_in and not p.unsubscribed_at),
            "unsubscribed": bool(p and p.unsubscribed_at), "consent_at": p.consent_at if p else None}


@user_router.put("/preferences")
def set_prefs(body: PrefIn, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    p = db.query(PlatformCommPreference).filter_by(user_id=tenant.user_id).first()
    if p is None:
        p = PlatformCommPreference(user_id=tenant.user_id)
        db.add(p)
    p.promotional_opt_in = body.promotional_opt_in
    if body.promotional_opt_in:
        p.consent_at, p.unsubscribed_at = _now(), None
    db.commit()
    return get_prefs(tenant, db)


class UnsubscribeIn(BaseModel):
    user_id: str = Field(max_length=64)
    token: str = Field(max_length=80)


@user_router.post("/unsubscribe")
def unsubscribe(body: UnsubscribeIn, request: Request, db: Session = Depends(get_db)):
    """One-click unsubscribe from the signed link in announcement and promotional emails (no sign-in needed)."""
    enforce_rate_limit(f"unsub:{client_ip(request)}", 30, 600)
    import hmac

    if not hmac.compare_digest(comms.unsubscribe_token(body.user_id), body.token):
        raise HTTPException(status_code=400, detail="This unsubscribe link is not valid.")
    if db.get(User, body.user_id) is None:
        raise HTTPException(status_code=404, detail="Account not found.")
    p = db.query(PlatformCommPreference).filter_by(user_id=body.user_id).first()
    if p is None:
        p = PlatformCommPreference(user_id=body.user_id)
        db.add(p)
    p.promotional_opt_in, p.unsubscribed_at = False, _now()
    db.commit()
    return {"status": "unsubscribed"}


@user_router.post("/clicks/{notification_id}")
def track_click(notification_id: str, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """Records that the signed-in user opened a platform notification's action link (counted once)."""
    r = db.query(PlatformCampaignRecipient).filter(PlatformCampaignRecipient.notification_id == notification_id,
                                                   PlatformCampaignRecipient.user_id == tenant.user_id).first()
    if r is None:
        return {"status": "ignored"}
    if r.clicked_at is None:
        r.clicked_at = _now()
        db.query(PlatformCampaign).filter(PlatformCampaign.id == r.campaign_id).update(
            {"click_count": PlatformCampaign.click_count + 1}, synchronize_session=False)
        db.commit()
    return {"status": "recorded"}
