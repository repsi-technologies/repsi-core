"""
What a super admin can do to one gym from outside it: turn single tools off and on, block, restore or
launch its public website, and correct the people in it. Every change needs a reason and is in the audit log.
"""
from datetime import datetime, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field, field_validator
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.models.member import Member
from app.models.platform_admin import GymFeatureBlock
from app.models.saas import SaasOrder, SaasRefund
from app.models.trainer import Trainer
from app.models.user import User, Workspace
from app.models.website import Website
from app.services import superadmin_rbac as rbac
from app.services import tool_access
from app.services.superadmin_rbac import AdminContext, audit, require

router = APIRouter(prefix="/superadmin/gym-ops", tags=["Super Admin · Gym controls"])


def _now() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _gym(db: Session, gym_id: str) -> Workspace:
    ws = db.get(Workspace, gym_id)
    if ws is None:
        raise HTTPException(status_code=404, detail="Gym not found.")
    return ws


class Reason(BaseModel):
    reason: str = Field(min_length=3, max_length=500)

    @field_validator("reason")
    @classmethod
    def _words(cls, v: str) -> str:
        v = v.strip()
        if len(v) < 3:
            raise ValueError("Write a reason.")
        return v


# ─── Tools ────────────────────────────────────────────────────────────────

class ToolSwitch(Reason):
    enabled: bool


@router.get("/{gym_id}/tools")
def gym_tools(gym_id: str, ctx: AdminContext = Depends(require("gyms.read")), db: Session = Depends(get_db)):
    ws = _gym(db, gym_id)
    off = {t["key"]: t for t in tool_access.tools_off(db, ws, "SUPER_ADMIN")}
    blocks = tool_access.active_blocks(db, ws.id)
    past = (db.query(GymFeatureBlock).filter(GymFeatureBlock.workspace_id == ws.id)
            .order_by(GymFeatureBlock.created_at.desc()).limit(50).all())
    names = dict(db.query(User.id, User.full_name).filter(
        User.id.in_({i for b in past for i in (b.blocked_by, b.lifted_by) if i} or {"-"})).all())
    return {
        "kind": ws.kind or tool_access.GYM,
        "tools": [{"key": k, "label": tool_access.label(k), "on": k not in off, "why": off.get(k, {}).get("why"),
                   "reason": off.get(k, {}).get("reason"), "since": blocks[k].created_at if k in blocks else None}
                  for k in tool_access.TOOLS],
        "history": [{"tool": tool_access.label(b.tool) if b.tool in tool_access.TOOLS else b.tool, "reason": b.reason,
                     "turned_off_at": b.created_at, "turned_off_by": names.get(b.blocked_by),
                     "turned_on_at": b.lifted_at, "turned_on_by": names.get(b.lifted_by), "note": b.lifted_note} for b in past],
    }


@router.put("/{gym_id}/tools/{tool}")
def switch_tool(gym_id: str, tool: str, body: ToolSwitch, ctx: AdminContext = Depends(require("gyms.write")),
                db: Session = Depends(get_db)):
    ws = _gym(db, gym_id)
    if tool not in tool_access.TOOLS:
        raise HTTPException(status_code=404, detail="Unknown tool.")
    if tool in tool_access.GYM_ONLY and (ws.kind or tool_access.GYM) == tool_access.COACHING:
        raise HTTPException(status_code=409, detail="Coaching spaces never have this tool.")
    block = tool_access.active_blocks(db, ws.id).get(tool)
    if body.enabled == (block is None):
        raise HTTPException(status_code=409, detail=f"{tool_access.label(tool)} is already {'on' if body.enabled else 'off'}.")
    if body.enabled:
        # Close every open row, in case two admins turned it off at the same moment.
        db.query(GymFeatureBlock).filter_by(workspace_id=ws.id, tool=tool, lifted_at=None).update(
            {"lifted_at": _now(), "lifted_by": ctx.id, "lifted_note": body.reason}, synchronize_session=False)
    else:
        db.add(GymFeatureBlock(workspace_id=ws.id, tool=tool, reason=body.reason, blocked_by=ctx.id))
    audit(db, ctx, "GYM_TOOL_ON" if body.enabled else "GYM_TOOL_OFF", resource_type="gym", resource_id=ws.id,
          before={"tool": tool, "on": not body.enabled}, after={"tool": tool, "on": body.enabled}, note=body.reason)
    db.commit()
    db.expire_all()
    return gym_tools(gym_id, ctx, db)


# ─── Public website ───────────────────────────────────────────────────────

class WebsiteAction(Reason):
    action: Literal["block", "restore", "launch", "take_down"]


def _site_view(db: Session, ws: Workspace, site: Optional[Website]) -> dict:
    from app.middleware.entitlements import has_addon

    included = has_addon(db, ws.id, "gym_website")
    tool_off = tool_access.is_off(db, ws.id, "website")
    return {"exists": site is not None, "address": site.subdomain if site else ws.slug, "title": site.title if site else None,
            "published": bool(site and site.is_published), "published_at": site.published_at if site else None,
            "blocked": bool(site and site.blocked_at), "blocked_at": site.blocked_at if site else None,
            "blocked_reason": site.blocked_reason if site else None, "in_plan": included, "tool_off": tool_off,
            "live": bool(site and site.is_published and not site.blocked_at and included and not tool_off)}


@router.get("/{gym_id}/website")
def gym_website(gym_id: str, ctx: AdminContext = Depends(require("gyms.read")), db: Session = Depends(get_db)):
    ws = _gym(db, gym_id)
    return _site_view(db, ws, db.query(Website).filter_by(workspace_id=ws.id).first())


@router.post("/{gym_id}/website")
def change_website(gym_id: str, body: WebsiteAction, ctx: AdminContext = Depends(require("gyms.write")), db: Session = Depends(get_db)):
    """Block or restore the public site while the gym keeps working, or publish it for the owner."""
    from app.api.v1.websites import _get_or_create_website
    from app.middleware.entitlements import has_addon

    ws = _gym(db, gym_id)
    if body.action == "launch":
        if not has_addon(db, ws.id, "gym_website"):
            raise HTTPException(status_code=409, detail="This gym's plan doesn't include a website. Add it to the plan first.")
        if tool_access.is_off(db, ws.id, "website"):
            raise HTTPException(status_code=409, detail="The website tool is off for this gym. Turn it on first.")
    site = db.query(Website).filter_by(workspace_id=ws.id).first() or _get_or_create_website(db, ws.id)
    before = _site_view(db, ws, site)
    if body.action == "block":
        if site.blocked_at:
            raise HTTPException(status_code=409, detail="This website is already blocked.")
        site.blocked_at, site.blocked_reason = _now(), body.reason
    elif body.action == "restore":
        if not site.blocked_at:
            raise HTTPException(status_code=409, detail="This website isn't blocked.")
        site.blocked_at = site.blocked_reason = None
    elif body.action == "launch":
        if site.blocked_at:
            raise HTTPException(status_code=409, detail="This website is blocked. Restore it first.")
        if site.is_published:
            raise HTTPException(status_code=409, detail="This website is already live.")
        site.is_published, site.published_at = True, _now()
    else:
        if not site.is_published:
            raise HTTPException(status_code=409, detail="This website isn't live.")
        site.is_published = False
    db.flush()
    after = _site_view(db, ws, site)
    keep = ("published", "blocked", "live")
    audit(db, ctx, f"GYM_WEBSITE_{body.action.upper()}", resource_type="gym", resource_id=ws.id,
          before={k: before[k] for k in keep}, after={k: after[k] for k in keep}, note=body.reason)
    db.commit()
    return after


# ─── People ───────────────────────────────────────────────────────────────

class PersonEdit(BaseModel):
    first_name: Optional[str] = Field(default=None, min_length=1, max_length=100)
    last_name: Optional[str] = Field(default=None, max_length=100)
    name: Optional[str] = Field(default=None, min_length=1, max_length=120)
    email: Optional[str] = Field(default=None, max_length=255, pattern=r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
    phone: Optional[str] = Field(default=None, max_length=24, pattern=r"^[0-9+ ()-]{6,24}$")
    specialization: Optional[str] = Field(default=None, max_length=200)
    reason: str = Field(min_length=3, max_length=500)


_FIELDS = {"members": ("first_name", "last_name", "email", "phone"), "trainers": ("name", "email", "phone", "specialization")}


@router.patch("/{gym_id}/people/{kind}/{person_id}")
def edit_person(gym_id: str, kind: Literal["members", "trainers"], person_id: str, body: PersonEdit,
                ctx: AdminContext = Depends(require("gyms.write")), db: Session = Depends(get_db)):
    """Correct a member's or trainer's details in this gym. Their own login (email, phone) is changed under Users."""
    ws = _gym(db, gym_id)
    model = Member if kind == "members" else Trainer
    person = db.query(model).filter_by(id=person_id, workspace_id=ws.id).first()
    if person is None:
        raise HTTPException(status_code=404, detail="Not found in this gym.")
    before, after = {}, {}
    for k, v in body.model_dump(exclude_unset=True, exclude={"reason"}).items():
        v = v.strip() if isinstance(v, str) else v
        if k in _FIELDS[kind] and v and v != getattr(person, k):
            before[k], after[k] = getattr(person, k), v
    if not after:
        raise HTTPException(status_code=422, detail="Nothing to change.")
    if "phone" in after and kind == "members":
        if db.query(Member.id).filter(Member.workspace_id == ws.id, Member.phone == after["phone"], Member.id != person.id).first():
            raise HTTPException(status_code=409, detail="Another member of this gym has this phone number.")
    for k, v in after.items():
        setattr(person, k, v)
    audit(db, ctx, f"{kind[:-1].upper()}_UPDATED", resource_type=kind[:-1], resource_id=person.id, before=before, after=after, note=body.reason)
    db.commit()
    return {"status": "updated", "changed": list(after)}


# ─── Subscription payments: correct, never erase ──────────────────────────

class RefundRecord(Reason):
    amount: float = Field(gt=0, le=10_000_000)
    reference: str = Field(min_length=3, max_length=90, pattern=r"^[A-Za-z0-9_\-:./ ]+$")


@router.get("/{gym_id}/orders")
def gym_orders(gym_id: str, limit: int = Query(20, ge=1, le=100), ctx: AdminContext = Depends(require("billing.read")),
               db: Session = Depends(get_db)):
    ws = _gym(db, gym_id)
    orders = db.query(SaasOrder).filter_by(workspace_id=ws.id).order_by(SaasOrder.created_at.desc()).limit(limit).all()
    back = dict(db.query(SaasRefund.order_id, func.sum(SaasRefund.amount_minor)).filter(
        SaasRefund.order_id.in_([o.id for o in orders] or ["-"]), SaasRefund.status.notin_(REFUND_DEAD)).group_by(SaasRefund.order_id).all())
    return [{"order_ref": o.order_ref, "kind": o.kind, "status": o.status, "amount_minor": o.amount_minor, "currency": o.currency,
             "coupon_code": o.coupon_code, "discount_minor": o.discount_minor, "line_items": o.line_items or [],
             "refunded_minor": int(back.get(o.id) or 0), "needs_review": o.needs_review, "paid_at": o.paid_at,
             "created_at": o.created_at} for o in orders]


REFUND_DEAD = ("failed", "cancelled", "rejected")


@router.post("/{gym_id}/orders/{order_ref}/refund", status_code=201)
def record_refund(gym_id: str, order_ref: str, body: RefundRecord, ctx: AdminContext = Depends(require("billing.write")),
                  db: Session = Depends(get_db)):
    """Write down money already given back (from the payment provider's dashboard or by bank transfer).
    This doesn't send money. The original payment stays as it is."""
    from app.services.payment_providers import to_minor

    ws = _gym(db, gym_id)
    order = db.query(SaasOrder).filter_by(order_ref=order_ref, workspace_id=ws.id).with_for_update().first()
    if order is None:
        raise HTTPException(status_code=404, detail="Payment not found.")
    if order.status != "paid":
        raise HTTPException(status_code=409, detail="Only a completed payment can be refunded.")
    amount = to_minor(body.amount)
    back = db.query(func.coalesce(func.sum(SaasRefund.amount_minor), 0)).filter(
        SaasRefund.order_id == order.id, SaasRefund.status.notin_(REFUND_DEAD)).scalar() or 0
    if amount + int(back) > order.amount_minor:
        raise HTTPException(status_code=422, detail="That is more than was paid.")
    ref = body.reference.strip()
    if db.query(SaasRefund.id).filter_by(provider_refund_id=ref).first():
        raise HTTPException(status_code=409, detail="A refund with this reference is already recorded.")
    row = SaasRefund(order_id=order.id, workspace_id=ws.id, provider="manual", provider_refund_id=ref, amount_minor=amount,
                     currency=order.currency, status="recorded")
    db.add(row)
    db.flush()
    audit(db, ctx, "PAYMENT_REFUND_RECORDED", resource_type="gym", resource_id=ws.id,
          after={"order": order.order_ref, "amount_minor": amount, "reference": ref}, note=body.reason)
    db.commit()
    return {"id": row.id, "amount_minor": amount, "refunded_minor": int(back) + amount}
