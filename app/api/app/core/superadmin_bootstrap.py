"""Create or promote the platform super admin from SUPERADMIN_EMAIL / SUPERADMIN_PASSWORD.

An existing account is promoted and keeps its password (rotate it with scripts.set_password).
The password is only read from the environment and never logged."""
import logging
import uuid

from sqlalchemy import func

from app.core.config import settings
from app.core.database import SessionLocal
from app.core.security import get_password_hash

logger = logging.getLogger("repsi.startup")


def ensure_superadmin() -> None:
    email = (settings.SUPERADMIN_EMAIL or "").strip().lower()
    if not email:
        return
    import app.models  # noqa: F401
    from app.models.user import User

    db = SessionLocal()
    try:
        user = db.query(User).filter(func.lower(User.email) == email).first()
        if user is None:
            if len(settings.SUPERADMIN_PASSWORD or "") < 8:
                logger.warning("SUPERADMIN_EMAIL set but SUPERADMIN_PASSWORD missing or too short; not created.")
                return
            user = User(id=f"usr_{uuid.uuid4().hex[:16]}", email=email, full_name="REPSI Admin",
                        hashed_password=get_password_hash(settings.SUPERADMIN_PASSWORD),
                        is_superadmin=True, is_active=True, email_verified=True)
            db.add(user)
            db.commit()
            logger.info("Super admin account created.")
        elif not user.is_superadmin or not user.is_active:
            user.is_superadmin, user.is_active = True, True
            db.commit()
            logger.info("Existing account promoted to super admin.")
    finally:
        db.close()
