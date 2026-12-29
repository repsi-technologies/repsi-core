"""
Coupon codes for a gym's own Repsi subscription. The server works the discount out; the browser only
ever sends the code.

- One payment only: renewals are charged at the normal price. A percentage counts on the whole payment, setup included.
- Once per gym, and (when set) a total number of uses. A use counts when the payment is confirmed.
- What is left to pay can't go below one rupee, the smallest order the payment provider takes.
"""
from __future__ import annotations

from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import func, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models.platform_admin import PlatformCoupon, PlatformCouponRedemption
from app.services.saas_billing import BillingError, audit

MIN_ORDER_MINOR = 100


def find(db: Session, code: str) -> Optional[PlatformCoupon]:
    return db.query(PlatformCoupon).filter(func.upper(PlatformCoupon.code) == code.strip().upper()).first()


def discount_minor(coupon: PlatformCoupon, amount_minor: int) -> int:
    if coupon.percent_off:
        off = int(round(amount_minor * coupon.percent_off / 100))
    else:
        off = int(round((coupon.amount_off_inr or 0) * 100))
    return max(0, min(off, amount_minor - MIN_ORDER_MINOR))


def problem(db: Session, coupon: Optional[PlatformCoupon], plan_code: str, workspace_id: Optional[str] = None,
            now: Optional[datetime] = None) -> Optional[str]:
    """Why this code can't be used, in words for the owner, or None."""
    now = (now or datetime.now(timezone.utc))
    now = now.astimezone(timezone.utc).replace(tzinfo=None) if now.tzinfo else now
    if coupon is None or not coupon.is_active:
        return "This coupon code isn't valid."
    if coupon.valid_from and coupon.valid_from > now:
        return "This coupon code hasn't started yet."
    if coupon.valid_until and coupon.valid_until < now:
        return "This coupon code has ended."
    if coupon.plan_codes and plan_code not in coupon.plan_codes:
        return "This coupon code isn't for this plan."
    if coupon.max_redemptions is not None and (coupon.redeemed_count or 0) >= coupon.max_redemptions:
        return "This coupon code has been used up."
    if workspace_id and db.query(PlatformCouponRedemption.id).filter_by(coupon_id=coupon.id, workspace_id=workspace_id).first():
        return "You've already used this coupon code."
    return None


def apply(db: Session, q: dict, code: Optional[str], workspace_id: str, now: Optional[datetime] = None) -> dict:
    """The quote with the coupon as a line of its own. Refuses a code that can't be used."""
    code = (code or "").strip().upper()
    if not code:
        return {**q, "coupon": None}
    if q["action"] != "pay":
        raise BillingError(400, "COUPON_NOT_NOW", "Nothing is due now, so there is nothing to take off. Use the code when you pay.")
    coupon = find(db, code)
    why = problem(db, coupon, q["plan_code"], workspace_id, now)
    if why:
        raise BillingError(400, "COUPON_INVALID", why)
    off = discount_minor(coupon, q["amount_minor"])
    if off <= 0:
        raise BillingError(400, "COUPON_INVALID", "This payment is already as low as it can be.")
    return {
        **q, "amount_minor": q["amount_minor"] - off,
        "line_items": [*q["line_items"], {"code": "coupon", "name": f"Coupon {coupon.code}", "qty": 1, "amount_minor": -off}],
        "coupon": {"code": coupon.code, "discount_minor": off, "before_minor": q["amount_minor"]},
    }


def redeem(db: Session, order, now: datetime) -> None:
    """Count the use, inside the transaction that marks the order paid. The payment stands either way:
    if the code ran out or was used by another order meanwhile, the order is flagged for a person to look at."""
    if not order.coupon_code:
        return
    coupon = find(db, order.coupon_code)
    if coupon is None:
        order.needs_review = True
        return
    try:
        with db.begin_nested():
            db.add(PlatformCouponRedemption(coupon_id=coupon.id, workspace_id=order.workspace_id, order_id=order.id,
                                            discount_minor=order.discount_minor or 0, redeemed_at=now))
    except IntegrityError:  # this gym paid two orders with the same code
        order.needs_review = True
        audit(db, "order", order, "coupon_used_twice", actor="payment", meta={"coupon": coupon.code})
        return
    db.execute(update(PlatformCoupon).where(PlatformCoupon.id == coupon.id)
               .values(redeemed_count=func.coalesce(PlatformCoupon.redeemed_count, 0) + 1))
    db.refresh(coupon)
    if coupon.max_redemptions is not None and coupon.redeemed_count > coupon.max_redemptions:
        order.needs_review = True
        audit(db, "order", order, "coupon_over_limit", actor="payment", meta={"coupon": coupon.code})
