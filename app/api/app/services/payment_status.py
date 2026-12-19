"""The paid / due / expired label staff see next to a member's photo. One place, so the member
list, the profile, the check-in desk and attendance can never disagree."""
from __future__ import annotations

from typing import Iterable

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.member import Member, Membership, MemberStatus
from app.services.finance_ops import outstanding_dues
from app.services.membership_lifecycle import workspace_today


def payment_labels(db: Session, workspace_id: str, member_ids: Iterable[str]) -> dict[str, dict]:
    """{member_id: {"status", "amount_due", "overdue"}} for members of this gym.

    status: exempt (pays no fee) | no_plan | expired | due (owes money on a current plan) | paid.
    """
    ids = {i for i in member_ids if i}
    if not ids:
        return {}
    today = workspace_today(db, workspace_id)
    owed: dict[str, dict] = {}
    for d in outstanding_dues(db, workspace_id, today, member_ids=ids):
        row = owed.setdefault(d["member_id"], {"amount_due": 0.0, "overdue": False})
        row["amount_due"] = round(row["amount_due"] + d["balance"], 2)
        row["overdue"] = row["overdue"] or d["days_overdue"] > 0

    has_plan: set[str] = set()
    current: set[str] = set()
    for member_id, status, end in db.execute(
        select(Membership.member_id, Membership.status, Membership.end_date)
        .where(Membership.workspace_id == workspace_id, Membership.member_id.in_(ids))
    ).all():
        has_plan.add(member_id)
        if status in (MemberStatus.ACTIVE, MemberStatus.FROZEN) and end >= today:
            current.add(member_id)

    out: dict[str, dict] = {}
    for member_id, exempt in db.execute(
        select(Member.id, Member.fee_exempt).where(Member.workspace_id == workspace_id, Member.id.in_(ids))
    ).all():
        money = owed.get(member_id, {"amount_due": 0, "overdue": False})
        if exempt:
            status = "exempt"
        elif member_id not in has_plan:
            status = "due" if money["amount_due"] else "no_plan"
        elif member_id not in current:
            status = "expired"
        else:
            status = "due" if money["amount_due"] else "paid"
        out[member_id] = {"status": status, **money}
    return out
