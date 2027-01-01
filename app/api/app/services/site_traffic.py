"""
Counts visits and button presses on repsi.app without cookies and without keeping who.

A visitor is told apart for one day by a keyed hash of the day, network address and browser. Only the hash is stored,
it is different the next day, and `forget_visitors` erases it the day after. What stays is the count.
"""
from __future__ import annotations

import hashlib
import hmac
import json
import re
from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import HTTPException
from sqlalchemy import case, func
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.rate_limit import enforce_rate_limit
from app.models.platform_usage import SiteEvent

CLICKS = {"start_free": "Start free", "sign_in": "Open the app or sign in", "download": "Download the app", "contact": "Contact us"}
MAX_BYTES = 2048
_PATH = re.compile(r"/[\w\-./%]{0,199}")
_SOURCE = re.compile(r"[a-z0-9][a-z0-9._-]{0,79}")
_BOT = re.compile(r"bot|crawl|spider|slurp|preview|headless|lighthouse|monitor|curl|wget|python|facebookexternalhit|whatsapp/", re.I)
_PHONE = re.compile(r"mobi|android|iphone|ipad", re.I)


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _day(at: datetime) -> datetime:
    return at.replace(hour=0, minute=0, second=0, microsecond=0)


def count(db: Session, raw: bytes, ip: str, agent: str) -> bool:
    """Saves one visit or press. Anything odd is dropped without an error: the page doesn't wait for an answer."""
    if len(raw) > MAX_BYTES or not agent or _BOT.search(agent):
        return False
    try:
        body = json.loads(raw)
    except ValueError:
        return False
    if not isinstance(body, dict):
        return False
    kind, path, name = body.get("kind"), body.get("path"), body.get("name")
    if kind not in ("view", "click") or not isinstance(path, str) or not _PATH.fullmatch(path):
        return False
    if kind == "click" and (not isinstance(name, str) or name not in CLICKS):
        return False
    source = str(body.get("source") or "").strip().lower().removeprefix("www.")
    try:
        enforce_rate_limit(f"site-event:{ip}", 60, 60)
    except HTTPException:
        return False
    now = _now()
    who = f"site-visitor:{now:%Y-%m-%d}:{ip}:{agent}".encode()
    visitor = hmac.new(settings.SECRET_KEY.encode(), who, hashlib.sha256).hexdigest()[:32]
    name = name if kind == "click" else None
    seen = db.query(SiteEvent.id).filter(SiteEvent.visitor == visitor, SiteEvent.kind == kind, SiteEvent.name == name,
                                         SiteEvent.created_at >= _day(now)).first()
    db.add(SiteEvent(kind=kind, path=path.rstrip("/") or "/", name=name, visitor=visitor, is_first=seen is None, created_at=now,
                     source=source if kind == "view" and _SOURCE.fullmatch(source) else None,
                     device="phone" if _PHONE.search(agent) else "computer"))
    db.commit()
    return True


def forget_visitors(db: Session) -> int:
    n = (db.query(SiteEvent).filter(SiteEvent.visitor.is_not(None), SiteEvent.created_at < _day(_now()))
         .update({SiteEvent.visitor: None, SiteEvent.updated_at: SiteEvent.updated_at}, synchronize_session=False))
    db.commit()
    return n


def counting_since(db: Session) -> Optional[datetime]:
    return db.query(func.min(SiteEvent.created_at)).scalar()


def totals(db: Session, start: datetime, end: datetime) -> dict:
    visits, visitors = db.query(func.count(SiteEvent.id), func.coalesce(func.sum(case((SiteEvent.is_first, 1), else_=0)), 0)).filter(
        SiteEvent.kind == "view", SiteEvent.created_at >= start, SiteEvent.created_at < end).one()
    return {"visits": int(visits), "visitors": int(visitors)}


def report(db: Session, start: datetime, end: datetime, top: int = 10) -> dict:
    first = func.coalesce(func.sum(case((SiteEvent.is_first, 1), else_=0)), 0)
    views = db.query(SiteEvent).filter(SiteEvent.kind == "view", SiteEvent.created_at >= start, SiteEvent.created_at < end)
    n = func.count(SiteEvent.id)
    by_day = {str(d)[:10]: (int(v), int(p)) for d, v, p in
              views.with_entities(func.date(SiteEvent.created_at), n, first).group_by(func.date(SiteEvent.created_at))}
    days = [(start + timedelta(days=i)).strftime("%Y-%m-%d") for i in range((end - start).days)]
    pressed = {name: (int(c), int(p)) for name, c, p in db.query(SiteEvent.name, n, first).filter(
        SiteEvent.kind == "click", SiteEvent.created_at >= start, SiteEvent.created_at < end).group_by(SiteEvent.name)}
    return {
        **totals(db, start, end),
        "since": counting_since(db),
        "days": [{"date": d, "visits": by_day.get(d, (0, 0))[0], "visitors": by_day.get(d, (0, 0))[1]} for d in days],
        "pages": [{"path": p, "visits": int(c)} for p, c in views.with_entities(SiteEvent.path, n).group_by(SiteEvent.path)
                  .order_by(n.desc(), SiteEvent.path).limit(top)],
        "sources": [{"source": s, "visits": int(c)} for s, c in views.filter(SiteEvent.source.is_not(None))
                    .with_entities(SiteEvent.source, n).group_by(SiteEvent.source).order_by(n.desc(), SiteEvent.source).limit(top)],
        "devices": {d: int(c) for d, c in views.with_entities(SiteEvent.device, first).group_by(SiteEvent.device)},
        "clicks": [{"name": k, "label": label, "presses": pressed.get(k, (0, 0))[0], "people": pressed.get(k, (0, 0))[1]}
                   for k, label in CLICKS.items()],
    }
