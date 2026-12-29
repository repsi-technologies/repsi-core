"""
Clear the birth month someone gave for AI, so the app asks again (they chose the wrong one by mistake).

    docker compose -f docker-compose.production.yml exec api uv run --no-sync python -m scripts.clear_birth_month you@example.com

Only do this when the person has explained the mistake: the app doesn't let people change it themselves, so that
someone under 18 can't simply try again. A gym's date of birth and a profile age are not changed.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from sqlalchemy import func  # noqa: E402

import app.models  # noqa: E402,F401
from app.core.database import SessionLocal  # noqa: E402
from app.models.user import User  # noqa: E402


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    db = SessionLocal()
    try:
        user = db.query(User).filter(func.lower(User.email) == argv[1].strip().lower()).first()
        if user is None:
            print("No user with that email.")
            return 1
        user.birth_month = None
        db.commit()
        print("Cleared. The app will ask for the birth month again.")
        return 0
    finally:
        db.close()


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
