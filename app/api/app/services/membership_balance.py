"""What has been paid towards each membership. Every dues, balance and paid-label figure uses this."""
from __future__ import annotations

from typing import Iterable, Optional

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.finance import Payment, PaymentStatus
from app.models.member import Membership
from app.models.payment_settings import ManualPaymentSubmission


def membership_payments(db: Session, workspace_id: str,
                        member_ids: Optional[Iterable[str]] = None) -> tuple[dict[str, float], dict[str, float]]:
    """(paid, credit) per membership id.

    `paid` is everything that counts towards the membership. `credit` is the part of it that came from
    payments recorded at the desk without naming a membership: that money settles the member's oldest
    unpaid membership first (a cancelled one still takes its own share, so an old payment never clears
    a newer fee). Approved payment proofs are left out; they settle the bill they were sent for.
    """
    ids = None if member_ids is None else set(member_ids)
    scope = [Payment.workspace_id == workspace_id, Payment.status == PaymentStatus.SUCCESS]
    if ids is not None:
        scope.append(Payment.member_id.in_(ids))

    paid = {ms_id: round(float(total), 2) for ms_id, total in db.execute(
        select(Payment.membership_id, func.sum(Payment.amount))
        .where(*scope, Payment.membership_id.is_not(None)).group_by(Payment.membership_id)).all()}
    proofs = select(ManualPaymentSubmission.payment_id).where(
        ManualPaymentSubmission.workspace_id == workspace_id, ManualPaymentSubmission.payment_id.is_not(None))
    unnamed = {member_id: round(float(total), 2) for member_id, total in db.execute(
        select(Payment.member_id, func.sum(Payment.amount))
        .where(*scope, Payment.membership_id.is_(None), Payment.id.not_in(proofs)).group_by(Payment.member_id)).all()}

    credit: dict[str, float] = {}
    if unnamed:
        for ms_id, member_id, price in db.execute(
            select(Membership.id, Membership.member_id, Membership.price_paid)
            .where(Membership.workspace_id == workspace_id, Membership.member_id.in_(unnamed), Membership.price_paid > 0)
            .order_by(Membership.start_date, Membership.created_at)
        ).all():
            part = round(min(unnamed[member_id], max(0.0, price - paid.get(ms_id, 0.0))), 2)
            if part > 0:
                unnamed[member_id] = round(unnamed[member_id] - part, 2)
                credit[ms_id] = part
                paid[ms_id] = round(paid.get(ms_id, 0.0) + part, 2)
    return paid, credit
