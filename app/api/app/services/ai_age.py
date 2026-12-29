"""Is this person old enough for AI?

The AI providers' terms (Gemini's among them) are for people aged 18 and over, while Repsi itself is for 13 and
over. So nothing is sent to an AI service, REPSI's or the person's own, unless they are known to be an adult.
Everyone else gets Repsi's built-in answers.

- "minor":   their own answer, their gym's record or their fitness profile says under 18 (any one is enough).
- "adult":   their own answer or their gym's record says 18 or over, and nothing says otherwise.
- "unknown": the app asks for the birth month before the first AI action.

Only the month and year are kept. The answer can't be changed in the app, so nobody can try again with an older
age; support clears a mistake with scripts/clear_birth_month.py.
"""
from __future__ import annotations

from datetime import date, datetime, timezone
from typing import Optional

from fastapi import HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.member import Member
from app.models.personal import PersonalFitnessProfile
from app.models.user import User

ADULT_AGE = 18
NOTICES = {
    "unknown": "AI needs your birth month first. Update Repsi if it doesn't ask. This is the standard answer.",
    "minor": "AI is for people aged 18 and over, so this is Repsi's standard answer.",
}
# For photos, where there is no standard answer to show.
PHOTO_REASONS = {
    "unknown": "AI needs your birth month first. Update Repsi if it doesn't ask.",
    "minor": "Reading photos uses AI, which is for people aged 18 and over.",
}


def _today() -> date:
    return datetime.now(timezone.utc).date()


def _is_adult(born: date, today: date) -> bool:
    return (today.year - born.year) - ((today.month, today.day) < (born.month, born.day)) >= ADULT_AGE


def _birth_month_is_adult(first_of_month: date, today: date) -> bool:
    """The day isn't known, so the person counts as under 18 until their birthday month is over."""
    months = (today.year - first_of_month.year) * 12 + today.month - first_of_month.month
    return months > ADULT_AGE * 12


def age_status(db: Session, user_id: Optional[str]) -> str:
    if not user_id:
        return "unknown"
    today = _today()
    signals: list[bool] = []
    birth_month = db.scalar(select(User.birth_month).where(User.id == user_id))
    if birth_month:
        signals.append(_birth_month_is_adult(birth_month, today))
    # Every gym's record of this person, whichever gym is open: the answer is about the person.
    for dob in db.scalars(select(Member.date_of_birth).where(Member.user_id == user_id, Member.date_of_birth.is_not(None))):
        signals.append(_is_adult(dob, today))
    # A profile age is a rough number typed for the calorie estimate, so it can only rule AI out.
    profile_age = db.scalar(select(PersonalFitnessProfile.age).where(PersonalFitnessProfile.user_id == user_id))
    if profile_age is not None and profile_age < ADULT_AGE:
        signals.append(False)
    if not signals:
        return "unknown"
    return "adult" if all(signals) else "minor"


def save_birth_month(db: Session, user_id: str, year: int, month: int) -> str:
    today = _today()
    if (year, month) > (today.year, today.month):
        raise HTTPException(status_code=422, detail="Choose the month and year you were born.")
    # Written once, in one statement, so two requests at the same time can't replace an answer.
    db.query(User).filter(User.id == user_id, User.birth_month.is_(None)).update(
        {User.birth_month: date(year, month, 1)}, synchronize_session=False)
    db.commit()
    return age_status(db, user_id)


def require_adult(db: Session, user_id: Optional[str]) -> None:
    status = age_status(db, user_id)
    if status == "minor":
        raise HTTPException(status_code=403, detail="AI is for people aged 18 and over.")
    if status != "adult":
        raise HTTPException(status_code=403, detail="Tell Repsi your birth month before connecting an AI service.")
