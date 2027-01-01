"""Counts the messages Repsi sends outside a gym: sign-in codes and account emails. See models/platform_usage.py."""
import logging
from typing import Optional

from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.models.platform_usage import MessageLog

logger = logging.getLogger(__name__)


def record(db: Session, channel: str, provider: str, purpose: str, status: str, error: Optional[str] = None) -> None:
    """Call it once the message is done with and the caller's own work is committed. Counting must never stop
    someone signing in, so a database problem is logged and forgotten."""
    try:
        db.add(MessageLog(channel=channel, provider=provider, purpose=purpose, status=status, error=(error or None) and error[:60]))
        db.commit()
    except SQLAlchemyError as exc:
        db.rollback()
        logger.warning("Could not count a %s message: %s", channel, type(exc).__name__)


def record_email(db: Session, purpose: str, sent: Optional[bool]) -> None:
    """`sent` is what the functions in core/email.py return; None means email isn't set up, so nothing went out."""
    if sent is not None:
        record(db, "email", "smtp", purpose, "sent" if sent else "failed", None if sent else "smtp")
