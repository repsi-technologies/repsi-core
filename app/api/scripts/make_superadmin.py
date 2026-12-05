"""
Create or promote a platform super admin (e.g. contact@repsi.app).

    docker compose -f docker-compose.production.yml exec -it api uv run --no-sync python -m scripts.make_superadmin contact@repsi.app

If the account does not exist it is created and the password is typed at a hidden prompt (never an
argument, never printed, never committed). If it exists it is promoted; pass --reset-password to
also set a new password (all its sessions are then signed out).
"""
import getpass
import sys
import uuid
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from sqlalchemy import func  # noqa: E402

from app.core.database import SessionLocal  # noqa: E402
from app.core.security import get_password_hash  # noqa: E402
import app.models  # noqa: E402,F401
from app.models.auth import AuthSession  # noqa: E402
from app.models.user import User  # noqa: E402

MIN_LEN = 12


def _ask_password() -> str | None:
    first = getpass.getpass(f"Password (min {MIN_LEN} characters): ")
    if len(first) < MIN_LEN:
        print("Too short.")
        return None
    if first != getpass.getpass("Repeat: "):
        print("Passwords do not match.")
        return None
    return first


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    reset = "--reset-password" in sys.argv
    if len(args) != 1 or "@" not in args[0]:
        print(__doc__)
        return 2
    email = args[0].strip().lower()
    db = SessionLocal()
    try:
        user = db.query(User).filter(func.lower(User.email) == email).first()
        if user is None:
            pw = _ask_password()
            if pw is None:
                return 1
            user = User(id=f"usr_{uuid.uuid4().hex[:16]}", email=email, full_name="REPSI Admin",
                        hashed_password=get_password_hash(pw), is_superadmin=True, is_active=True,
                        email_verified=True)
            db.add(user)
            db.commit()
            print(f"Created super admin {email}.")
            return 0
        user.is_superadmin = True
        user.is_active = True
        if reset:
            pw = _ask_password()
            if pw is None:
                return 1
            user.hashed_password = get_password_hash(pw)
            now = datetime.now(timezone.utc)
            for s in db.query(AuthSession).filter(AuthSession.user_id == user.id, AuthSession.revoked_at.is_(None)).all():
                s.revoked_at, s.revoked_reason = now, "password_set_cli"
        db.commit()
        print(f"{email} is a super admin." + (" Password updated." if reset else ""))
        return 0
    finally:
        db.close()


if __name__ == "__main__":
    raise SystemExit(main())
