"""Member birthdays, by the gym's own calendar day."""
from __future__ import annotations

import calendar
from datetime import date

from sqlalchemy import extract, or_, select
from sqlalchemy.orm import Session

from app.models.member import Member, MemberStatus


def has_birthday_on(born: date, day: date) -> bool:
    """29 February birthdays are celebrated on 28 February in years without one."""
    if (born.month, born.day) == (2, 29) and not calendar.isleap(day.year):
        return (day.month, day.day) == (2, 28)
    return (born.month, born.day) == (day.month, day.day)


def members_with_birthday(db: Session, workspace_id: str, day: date) -> list[Member]:
    days = [day.day, 29] if (day.month, day.day) == (2, 28) else [day.day]
    rows = db.scalars(select(Member).where(
        Member.workspace_id == workspace_id, Member.status == MemberStatus.ACTIVE, Member.date_of_birth.is_not(None),
        extract("month", Member.date_of_birth) == day.month,
        or_(*[extract("day", Member.date_of_birth) == d for d in days]),
    ).order_by(Member.first_name)).all()
    return [m for m in rows if has_birthday_on(m.date_of_birth, day)]
