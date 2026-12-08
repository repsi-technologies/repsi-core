"""
Platform communication: emails, in-app notifications and push sent by super admins.

Every message has a `PlatformCampaignRecipient` row, so delivery status is a fact, not a guess:
sent (the channel acknowledged it), failed, bounced (SMTP refused the address), or one of the
skipped_* reasons (provider not configured, no consent, unsubscribed, no contact).

Rules:
- Promotional messages need the recipient's explicit opt-in and are never sent after an unsubscribe.
  Announcements respect an unsubscribe. Warnings, renewal reminders and transactional messages do not
  need consent (they are about the recipient's account).
- Promotional and announcement emails carry a signed one-click unsubscribe link.
- Rate limit: an admin may queue at most MAX_RECIPIENTS_PER_HOUR recipients and MAX_CAMPAIGNS_PER_HOUR campaigns per hour.
"""
from __future__ import annotations

import hashlib
import hmac
import logging
import smtplib
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from email.message import EmailMessage
from typing import Optional

from fastapi import HTTPException
from sqlalchemy import distinct, func, or_, select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.auth import AuthSession
from app.models.billing import GymSubscription
from app.models.communication import DeviceToken
from app.models.platform_admin import (
    PlatformCampaign, PlatformCampaignRecipient, PlatformCommPreference, PlatformUserControl,
)
from app.models.system import Notification
from app.models.user import User, UserRole, Workspace, WorkspaceMember
from app.services import platform_analytics as pa
from app.services import platform_metrics

logger = logging.getLogger(__name__)

MAX_RECIPIENTS_PER_HOUR = 5000
MAX_CAMPAIGNS_PER_HOUR = 30
INLINE_SEND_LIMIT = 200  # larger sends are queued for the background job
CATEGORIES = ("announcement", "promotional", "warning", "renewal_reminder", "transactional")
NEEDS_CONSENT = {"promotional"}
HONOURS_UNSUBSCRIBE = {"promotional", "announcement"}
AUDIENCE_KINDS = ("all_users", "gym_owners", "individual_users", "active_users", "inactive_users",
                  "trial_owners", "expiring_subscriptions", "selected", "workspace", "segment")


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


# ─── Unsubscribe tokens ───────────────────────────────────────────────────

def unsubscribe_token(user_id: str) -> str:
    return hmac.new(settings.SECRET_KEY.encode(), f"unsub:{user_id}".encode(), hashlib.sha256).hexdigest()[:40]


def unsubscribe_link(user_id: str) -> str:
    return f"{settings.FRONTEND_URL.rstrip('/')}/unsubscribe?u={user_id}&t={unsubscribe_token(user_id)}"


# ─── Audience ─────────────────────────────────────────────────────────────

def resolve_audience(db: Session, audience: dict) -> list[User]:
    kind = audience.get("kind")
    if kind not in AUDIENCE_KINDS:
        raise HTTPException(status_code=422, detail=f"Unknown audience '{kind}'.")
    now = _now()
    q = select(User).where(User.is_active.is_(True), User.is_superadmin.is_(False))
    deleted = select(PlatformUserControl.user_id).where(PlatformUserControl.status.in_(("deleted", "blocked", "suspended")))
    q = q.where(~User.id.in_(deleted))
    if kind == "selected":
        ids = [i for i in (audience.get("user_ids") or []) if isinstance(i, str)][:5000]
        if not ids:
            raise HTTPException(status_code=422, detail="Select at least one user.")
        q = q.where(User.id.in_(ids))
    elif kind == "gym_owners":
        q = q.where(User.id.in_(select(WorkspaceMember.user_id).where(
            WorkspaceMember.role == UserRole.OWNER, WorkspaceMember.is_active.is_(True))))
    elif kind == "individual_users":
        q = q.where(User.fitness_mode == "independent")
    elif kind in ("active_users", "inactive_users"):
        days = int(audience.get("days") or 30)
        cutoff = now - timedelta(days=max(1, min(days, 365)))
        recent = select(AuthSession.user_id).where(AuthSession.last_used_at >= cutoff)
        q = q.where(User.id.in_(recent) if kind == "active_users" else ~User.id.in_(recent))
    elif kind == "trial_owners":
        q = q.where(User.id.in_(select(WorkspaceMember.user_id).join(
            GymSubscription, GymSubscription.workspace_id == WorkspaceMember.workspace_id).where(
            WorkspaceMember.role == UserRole.OWNER, GymSubscription.status == "trialing")))
    elif kind == "expiring_subscriptions":
        days = int(audience.get("days") or 7)
        until = now + timedelta(days=max(1, min(days, 90)))
        q = q.where(User.id.in_(select(WorkspaceMember.user_id).join(
            GymSubscription, GymSubscription.workspace_id == WorkspaceMember.workspace_id).where(
            WorkspaceMember.role == UserRole.OWNER, GymSubscription.status.in_(platform_metrics.PAID_STATUSES),
            GymSubscription.current_period_end.is_not(None), GymSubscription.current_period_end >= now,
            GymSubscription.current_period_end <= until)))
    elif kind == "workspace":
        ws = audience.get("workspace_id")
        if not ws:
            raise HTTPException(status_code=422, detail="Choose a gym.")
        q = q.where(User.id.in_(select(WorkspaceMember.user_id).where(
            WorkspaceMember.workspace_id == ws, WorkspaceMember.is_active.is_(True))))
    elif kind == "segment":
        key = audience.get("segment")
        if key not in pa.SEGMENTS:
            raise HTTPException(status_code=422, detail="Unknown segment.")
        q = q.where(User.id.in_(pa.segment_user_ids(db, key, 100000) or ["-"]))
    return list(db.scalars(q.order_by(User.created_at).limit(20000)).all())


def _consent_state(db: Session, user_ids: list[str]) -> dict[str, PlatformCommPreference]:
    if not user_ids:
        return {}
    return {p.user_id: p for p in db.scalars(select(PlatformCommPreference).where(
        PlatformCommPreference.user_id.in_(user_ids)))}


def preview(db: Session, audience: dict, category: str, kind: str) -> dict:
    users = resolve_audience(db, audience)
    prefs = _consent_state(db, [u.id for u in users])
    blocked = 0
    for u in users:
        p = prefs.get(u.id)
        if category in NEEDS_CONSENT and not (p and p.promotional_opt_in and not p.unsubscribed_at):
            blocked += 1
        elif category in HONOURS_UNSUBSCRIBE and p and p.unsubscribed_at:
            blocked += 1
    return {"matched": len(users), "will_be_skipped_for_consent": blocked,
            "sample": [{"id": u.id, "name": u.full_name, "email": u.email} for u in users[:5]]}


# ─── Rate limit ───────────────────────────────────────────────────────────

def enforce_rate_limit(db: Session, admin_id: str, adding: int) -> None:
    since = _now() - timedelta(hours=1)
    recipients, campaigns = db.execute(select(func.coalesce(func.sum(PlatformCampaign.recipient_count), 0),
                                              func.count(PlatformCampaign.id)).where(
        PlatformCampaign.created_by == admin_id, PlatformCampaign.created_at >= since,
        PlatformCampaign.status != "cancelled")).one()
    if campaigns >= MAX_CAMPAIGNS_PER_HOUR:
        raise HTTPException(status_code=429, detail="Campaign limit reached (30 per hour). Try again later.")
    if int(recipients) + adding > MAX_RECIPIENTS_PER_HOUR:
        raise HTTPException(status_code=429, detail=(
            f"Recipient limit reached: {MAX_RECIPIENTS_PER_HOUR} per hour per admin "
            f"({int(recipients)} already queued)."))


# ─── Rendering & transports ───────────────────────────────────────────────

def render(text: str, user: User) -> str:
    first = (user.full_name or "").split(" ")[0] or "there"
    return (text.replace("{{first_name}}", first).replace("{{full_name}}", user.full_name or first)
            .replace("{{email}}", user.email or ""))


def smtp_configured() -> bool:
    return bool(settings.SMTP_USER and settings.SMTP_PASSWORD and settings.EMAIL_FROM)


@contextmanager
def _smtp():
    server = smtplib.SMTP(settings.SMTP_HOST, settings.SMTP_PORT, timeout=20)
    try:
        server.starttls()
        server.login(settings.SMTP_USER, settings.SMTP_PASSWORD)
        yield server
    finally:
        try:
            server.quit()
        except Exception:
            pass


def _send_one(server, to: str, subject: str, body: str) -> tuple[str, Optional[str]]:
    msg = EmailMessage()
    msg["Subject"] = subject
    msg["From"] = f"REPSI <{settings.EMAIL_FROM}>" if "<" not in settings.EMAIL_FROM else settings.EMAIL_FROM
    msg["To"] = to
    msg.set_content(body)
    try:
        server.send_message(msg)
    except smtplib.SMTPRecipientsRefused:
        return "bounced", "The mail server refused this address"
    except (OSError, smtplib.SMTPException) as exc:
        return "failed", f"SMTP error: {type(exc).__name__}"
    return "sent", None


def _notification_workspace(db: Session, user_id: str) -> str:
    row = db.execute(select(WorkspaceMember.workspace_id).where(
        WorkspaceMember.user_id == user_id, WorkspaceMember.is_active.is_(True)).order_by(
        WorkspaceMember.created_at).limit(1)).first()
    return row[0] if row else "platform"


# ─── Dispatch ─────────────────────────────────────────────────────────────

def queue_recipients(db: Session, campaign: PlatformCampaign) -> int:
    users = resolve_audience(db, campaign.audience)
    prefs = _consent_state(db, [u.id for u in users])
    existing = {(r.user_id, r.channel) for r in db.execute(select(
        PlatformCampaignRecipient.user_id, PlatformCampaignRecipient.channel).where(
        PlatformCampaignRecipient.campaign_id == campaign.id))}
    count = 0
    for u in users:
        p = prefs.get(u.id)
        skip = None
        if campaign.category in NEEDS_CONSENT and not (p and p.promotional_opt_in and not p.unsubscribed_at):
            skip = "skipped_no_consent"
        elif campaign.category in HONOURS_UNSUBSCRIBE and p and p.unsubscribed_at:
            skip = "skipped_unsubscribed"
        for ch in campaign.channels:
            if (u.id, ch) in existing:
                continue
            db.add(PlatformCampaignRecipient(campaign_id=campaign.id, user_id=u.id, email=u.email, channel=ch,
                                             status=skip or "queued"))
            count += 1
    db.flush()
    return count


def run_campaign(db: Session, campaign: PlatformCampaign) -> dict:
    """Queues recipients (once) and delivers everything still queued. Safe to call again to resume."""
    if campaign.status in ("cancelled", "completed", "completed_with_errors"):
        return {"status": campaign.status}
    campaign.status, campaign.started_at = "sending", campaign.started_at or _now()
    if db.scalar(select(func.count(PlatformCampaignRecipient.id)).where(
            PlatformCampaignRecipient.campaign_id == campaign.id)) == 0:
        queue_recipients(db, campaign)
    db.commit()

    queued = list(db.scalars(select(PlatformCampaignRecipient).where(
        PlatformCampaignRecipient.campaign_id == campaign.id, PlatformCampaignRecipient.status == "queued")))
    users = {u.id: u for u in db.scalars(select(User).where(User.id.in_([r.user_id for r in queued] or ["-"])))}
    emails = [r for r in queued if r.channel == "email"]
    if emails:
        if not smtp_configured():
            for r in emails:
                r.status, r.error = "skipped_not_configured", "SMTP is not configured"
        else:
            try:
                with _smtp() as server:
                    for r in emails:
                        u = users.get(r.user_id)
                        if u is None or not u.email:
                            r.status = "skipped_no_contact"
                            continue
                        body = render(campaign.body, u)
                        if campaign.category in HONOURS_UNSUBSCRIBE:
                            body += f"\n\n--\nYou receive this because you have a REPSI account. Unsubscribe: {unsubscribe_link(u.id)}"
                        r.status, r.error = _send_one(server, u.email, render(campaign.title, u), body)
                        if r.status == "sent":
                            r.sent_at = _now()
            except (OSError, smtplib.SMTPException) as exc:
                for r in emails:
                    if r.status == "queued":
                        r.status, r.error = "failed", f"SMTP connection failed: {type(exc).__name__}"
    for r in queued:
        u = users.get(r.user_id)
        if r.channel == "in_app" and r.status == "queued":
            if u is None:
                r.status = "skipped_no_contact"
                continue
            note = Notification(workspace_id=_notification_workspace(db, u.id), user_id=u.id,
                                title=render(campaign.title, u)[:255], message=render(campaign.body, u),
                                action_url=campaign.action_url, is_read=False)
            db.add(note)
            db.flush()
            r.notification_id, r.status, r.sent_at = note.id, "sent", _now()
        elif r.channel == "push" and r.status == "queued":
            from app.core.push import push_configured, send_push

            if u is None:
                r.status = "skipped_no_contact"
                continue
            if not push_configured():
                r.status, r.error = "skipped_not_configured", "Push notifications are not configured"
                continue
            tokens = [t for (t,) in db.execute(select(DeviceToken.token).where(
                DeviceToken.user_id == u.id, DeviceToken.revoked_at.is_(None)))]
            if not tokens:
                r.status = "skipped_no_contact"
                continue
            ok = False
            for tok in tokens[:5]:
                st, _, err = send_push(tok, render(campaign.title, u), render(campaign.body, u),
                                       {"url": campaign.action_url or "", "campaign": campaign.id})
                if st == "sent":
                    ok = True
                elif st == "unregistered":
                    db.query(DeviceToken).filter(DeviceToken.token == tok).update({"revoked_at": _now()})
                r.error = err
            r.status, r.sent_at = ("sent", _now()) if ok else ("failed", None)
    db.flush()
    return finalize(db, campaign)


def finalize(db: Session, campaign: PlatformCampaign) -> dict:
    counts = dict(db.execute(select(PlatformCampaignRecipient.status, func.count(PlatformCampaignRecipient.id))
                             .where(PlatformCampaignRecipient.campaign_id == campaign.id)
                             .group_by(PlatformCampaignRecipient.status)).all())
    campaign.sent_count = int(counts.get("sent", 0))
    campaign.failed_count = int(counts.get("failed", 0) + counts.get("bounced", 0))
    campaign.skipped_count = int(sum(v for k, v in counts.items() if k.startswith("skipped")))
    campaign.recipient_count = int(sum(counts.values()))
    if counts.get("queued"):
        campaign.status = "sending"
    else:
        campaign.status = "completed_with_errors" if campaign.failed_count else "completed"
        campaign.completed_at = _now()
    db.commit()
    return {"status": campaign.status, "sent": campaign.sent_count, "failed": campaign.failed_count,
            "skipped": campaign.skipped_count}


def run_due_campaigns(db: Session) -> dict:
    """Background job: start scheduled campaigns whose time has come, resume interrupted ones."""
    due = list(db.scalars(select(PlatformCampaign).where(
        or_(PlatformCampaign.status == "sending",
            (PlatformCampaign.status == "scheduled") & (PlatformCampaign.scheduled_at <= _now())))
        .order_by(PlatformCampaign.created_at).limit(5)))
    results = {}
    for c in due:
        try:
            results[c.id] = run_campaign(db, c)
        except Exception as exc:  # one bad campaign must not stop the others
            logger.exception("Campaign %s failed", c.id)
            db.rollback()
            c = db.get(PlatformCampaign, c.id)
            c.status = "failed"
            db.commit()
            results[c.id] = {"status": "failed", "error": type(exc).__name__}
    return {"campaigns": len(due), "results": results}
