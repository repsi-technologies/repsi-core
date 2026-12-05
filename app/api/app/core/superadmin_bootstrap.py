"""Create or promote the platform super admin from SUPERADMIN_EMAIL / SUPERADMIN_PASSWORD.

The environment is the source of truth: when SUPERADMIN_PASSWORD is set (8+ chars) and the stored
hash does not match it, the stored password is replaced, so a lost or mistyped admin password is
fixed by editing the env file and restarting. The password is never logged."""
import logging
import uuid

from sqlalchemy import func

from app.core.config import settings
from app.core.database import SessionLocal
from app.core.security import get_password_hash, verify_password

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
        else:
            changed = False
            if not user.is_superadmin or not user.is_active:
                user.is_superadmin, user.is_active = True, True
                changed = True
                logger.info("Existing account promoted to super admin.")
            pw = settings.SUPERADMIN_PASSWORD or ""
            if len(pw) >= 8 and not (user.hashed_password and verify_password(pw, user.hashed_password)):
                user.hashed_password = get_password_hash(pw)
                changed = True
                logger.info("Super admin password synced from the environment.")
            if changed:
                db.commit()
    finally:
        db.close()
