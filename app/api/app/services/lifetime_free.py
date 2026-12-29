"""
Lifetime-free gyms: partner/pilot gyms (e.g. a college gym) that REPSI serves at no charge, forever,
until a super admin revokes it.

"Lifetime free" = permanent complimentary access (no end date) on the top plan, applied to both the
legacy `gym_subscriptions` row and, when it exists, the central `saas_subscription` row. Payment
history is never touched; every grant and revoke is written to both billing audit trails.
"""
from __future__ import annotations

from datetime import datetime, timezone
from typing import Optional

from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.models.billing import GymSubscription, SubscriptionPlan
from app.models.saas import SaasPlan, SaasSubscription

LEGACY_TOP_PLAN = "enterprise"


def is_lifetime_free(sub: Optional[GymSubscription]) -> bool:
    return bool(sub is not None and sub.is_complimentary and sub.complimentary_until is None)


def _top_legacy_plan(db: Session) -> Optional[SubscriptionPlan]:
    plan = db.query(SubscriptionPlan).filter(SubscriptionPlan.code == LEGACY_TOP_PLAN).first()
    if plan is None:
        plan = db.query(SubscriptionPlan).order_by(SubscriptionPlan.display_order.desc()).first()
    return plan


def _top_saas_plan(db: Session) -> Optional[SaasPlan]:
    return db.query(SaasPlan).filter(SaasPlan.is_active.is_(True)).order_by(SaasPlan.rank.desc()).first()


def grant(db: Session, workspace_id: str, actor_user_id: Optional[str], reason: str) -> dict:
    from app.services import saas_billing
    from app.services.billing import BillingService, invalidate_entitlements

    reason = (reason or "").strip()
    if not reason:
        raise HTTPException(status_code=422, detail="Give a reason (for example: partner college gym pilot).")

    saas = saas_billing.saas_subscription_if_enabled(db, workspace_id)  # created now if it has none yet
    if saas is not None and saas.status == "suspended":
        raise HTTPException(status_code=409, detail="This business is suspended. Restore it before giving it free access.")
    sub = BillingService.get_or_create_workspace_subscription(db, workspace_id)
    top = _top_legacy_plan(db)
    if top is not None and sub.plan_id != top.id:
        BillingService.change_gym_plan(db, workspace_id, top.code, "annual", actor_user_id,
                                       f"Lifetime free: moved to {top.name}. {reason}")
    BillingService.grant_complimentary_access(db, workspace_id, is_indefinite=True, actor_user_id=actor_user_id,
                                              reason=f"Lifetime free: {reason}")

    saas = db.query(SaasSubscription).filter_by(workspace_id=workspace_id).first()
    if saas is not None:
        before = {"status": saas.status, "plan_id": saas.plan_id, "complimentary": saas.is_complimentary}
        plan = _top_saas_plan(db)
        if plan is not None:
            saas.plan_id = plan.id
        saas.is_complimentary = True
        saas.paid_until = None  # no end date: the lifecycle job never moves it to grace or read-only
        saas.cancel_at_period_end = False
        saas.pending_plan_id = saas.pending_billing_cycle = saas.pending_addons = None
        if saas.status != "active":
            saas_billing.transition(db, "subscription", saas, "active", actor=actor_user_id or "superadmin",
                                    reason=f"Lifetime free: {reason}")
            saas.read_only_since = None
            saas.grace_ends_at = None
        saas_billing.audit(db, "subscription", saas, "lifetime_free_granted", actor=actor_user_id or "superadmin",
                           reason=reason, meta={"before": before, "plan_id": saas.plan_id})
        db.commit()
    invalidate_entitlements(workspace_id)
    return status(db, workspace_id)


def revoke(db: Session, workspace_id: str, actor_user_id: Optional[str], reason: str) -> dict:
    """Ends lifetime-free access. The gym keeps its plan until the normal billing rules apply:
    the legacy subscription gets a fresh 30-day paid-through window and the SaaS subscription enters
    its period end now (grace first, then read-only), so nobody is locked out without notice."""
    from datetime import timedelta

    from app.services import saas_billing
    from app.services.billing import BillingService, invalidate_entitlements

    reason = (reason or "").strip()
    if not reason:
        raise HTTPException(status_code=422, detail="Give a reason for ending lifetime-free access.")
    sub = BillingService.get_or_create_workspace_subscription(db, workspace_id)
    if not is_lifetime_free(sub):
        raise HTTPException(status_code=409, detail="This gym does not have lifetime-free access.")

    now = datetime.now(timezone.utc)
    old_val = f"is_comp=True, until=indefinite, period_end={sub.current_period_end}"
    sub.is_complimentary = False
    sub.complimentary_until = None
    sub.current_period_end = now + timedelta(days=30)
    db.commit()
    BillingService.log_subscription_audit(db, workspace_id, actor_user_id, "complimentary_revoked", old_val,
                                          f"is_comp=False, period_end={sub.current_period_end.isoformat()}",
                                          f"Lifetime free ended: {reason}")

    saas = db.query(SaasSubscription).filter_by(workspace_id=workspace_id).first()
    if saas is not None and saas.is_complimentary:
        saas.is_complimentary = False
        saas.paid_until = now
        saas_billing.audit(db, "subscription", saas, "lifetime_free_revoked", actor=actor_user_id or "superadmin",
                           reason=reason)
        db.commit()
    invalidate_entitlements(workspace_id)
    return status(db, workspace_id)


def status(db: Session, workspace_id: str) -> dict:
    sub = db.query(GymSubscription).filter_by(workspace_id=workspace_id).first()
    saas = db.query(SaasSubscription).filter_by(workspace_id=workspace_id).first()
    return {
        "lifetime_free": is_lifetime_free(sub),
        "plan": sub.plan.name if sub is not None and sub.plan else None,
        "saas_complimentary": bool(saas.is_complimentary) if saas is not None else None,
    }
