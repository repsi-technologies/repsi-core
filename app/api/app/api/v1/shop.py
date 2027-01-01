"""Sponsored partner shop: signed-in users browse offers; super admins manage them."""
from datetime import datetime, timedelta, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from pydantic import BaseModel, Field, field_validator
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.middleware.tenant import TenantContext, get_current_tenant
from app.models.shop import SponsoredOffer, SponsoredOfferClick
from app.models.user import User

router = APIRouter(prefix="/shop", tags=["Sponsored Shop"])

CATEGORIES = ("supplements", "gear", "apparel", "nutrition", "apps", "protein", "creatine", "pre_workout", "smartwatches", "accessories", "equipment")
MERCHANTS = ("amazon", "nutrabay", "other")


def _require_superadmin(request: Request, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)) -> TenantContext:
    user = db.get(User, tenant.user_id)
    if tenant.role != "SUPER_ADMIN" or user is None or not user.is_superadmin:
        raise HTTPException(status_code=403, detail="Super admin access required.")
    from app.services.superadmin_rbac import enforce_legacy

    enforce_legacy(request, tenant, db)  # role-based permissions (shop.read / shop.write)
    return tenant


class OfferIn(BaseModel):
    partner_name: str = Field(min_length=1, max_length=120)
    title: str = Field(min_length=1, max_length=160)
    description: Optional[str] = Field(default=None, max_length=2000)
    category: str = Field(default="supplements", pattern=r"^[a-z0-9_]{2,30}$")  # built-in or admin-added (see _check_category)
    partner_id: Optional[str] = Field(default=None, max_length=64)
    merchant: Literal["amazon", "nutrabay", "other"] = "other"
    is_featured: bool = False
    image_url: Optional[str] = Field(default=None, max_length=500)
    destination_url: str = Field(max_length=1000)
    price_label: Optional[str] = Field(default=None, max_length=60)
    coupon_code: Optional[str] = Field(default=None, max_length=60)
    disclosure: str = Field(default="Sponsored · REPSI may earn a commission", min_length=5, max_length=160)
    rank: int = Field(default=100, ge=0, le=10000)
    is_active: bool = True
    rating: Optional[float] = Field(default=None, ge=0, le=5)
    rating_count: Optional[int] = Field(default=None, ge=0)
    goal_tags: Optional[str] = Field(default=None, max_length=200)
    conversions: int = Field(default=0, ge=0)
    commission_total: float = Field(default=0, ge=0)

    @field_validator("destination_url", "image_url")
    @classmethod
    def _https_only(cls, v: Optional[str]) -> Optional[str]:
        if v is None or v == "":
            return None
        v = v.strip()
        if not v.lower().startswith("https://"):
            raise ValueError("Links must start with https://")
        return v


class OffersIn(BaseModel):
    items: list[OfferIn] = Field(min_length=1, max_length=200)


class ClickIn(BaseModel):
    platform: Optional[Literal["web", "android", "ios"]] = None
    source: Optional[str] = Field(default=None, max_length=40)


def _check_category(db: Session, category: str) -> None:
    from app.api.v1.superadmin_commerce import custom_categories

    if category not in CATEGORIES and category not in custom_categories(db):
        raise HTTPException(status_code=422, detail="Unknown category. Add it under Shop categories first.")


def _is_approver(db: Session, tenant: TenantContext) -> bool:
    from app.services.superadmin_rbac import resolve_admin

    return resolve_admin(db, tenant).has("shop.approve")


def _out(o: SponsoredOffer, clicks: int | None = None) -> dict:
    data = {
        "approval_status": o.approval_status or "approved",
        "partner_id": o.partner_id,
        "id": o.id,
        "partner_name": o.partner_name,
        "title": o.title,
        "description": o.description,
        "category": o.category,
        "image_url": o.image_url,
        "destination_url": o.destination_url,
        "price_label": o.price_label,
        "coupon_code": o.coupon_code,
        "disclosure": o.disclosure,
        "rank": o.rank,
        "is_active": o.is_active,
        "merchant": o.merchant or "other",
        "is_featured": bool(o.is_featured),
        "price_updated_at": o.price_updated_at,
        "rating": o.rating,
        "rating_count": o.rating_count,
        "goal_tags": [t for t in (o.goal_tags or "").split(",") if t],
        # Amazon requires this exact statement wherever its links appear.
        "merchant_disclosure": "As an Amazon Associate REPSI earns from qualifying purchases." if o.merchant == "amazon" else None,
    }
    if clicks is not None:
        data["clicks"] = clicks
        data["conversions"] = o.conversions or 0
        data["commission_total"] = o.commission_total or 0
    return data


@router.get("/offers")
def list_offers(
    category: Optional[str] = Query(default=None, max_length=40),
    merchant: Optional[str] = Query(default=None, max_length=20),
    search: Optional[str] = Query(default=None, max_length=80),
    featured: Optional[bool] = None,
    page: int = Query(default=1, ge=1, le=50),
    page_size: int = Query(default=40, ge=1, le=100),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    q = db.query(SponsoredOffer).filter(SponsoredOffer.is_active == True, SponsoredOffer.approval_status == "approved")  # noqa: E712
    if category:
        q = q.filter(SponsoredOffer.category == category)
    if merchant:
        q = q.filter(SponsoredOffer.merchant == merchant)
    if featured is not None:
        q = q.filter(SponsoredOffer.is_featured == featured)
    if search and search.strip():
        like = f"%{search.strip().lower()}%"
        q = q.filter(func.lower(SponsoredOffer.title).like(like) | func.lower(SponsoredOffer.partner_name).like(like)
                     | func.lower(func.coalesce(SponsoredOffer.description, "")).like(like))
    q = q.order_by(SponsoredOffer.is_featured.desc(), SponsoredOffer.rank.asc(), SponsoredOffer.created_at.desc(),
                   SponsoredOffer.id)  # products added together share a time; without this, pages could repeat or skip some
    return [_out(o) for o in q.offset((page - 1) * page_size).limit(page_size).all()]


@router.get("/filters")
def shop_filters(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """The categories and stores that have something to show, so the shop never offers an empty one."""
    live = (SponsoredOffer.is_active == True, SponsoredOffer.approval_status == "approved")  # noqa: E712
    return {
        "categories": dict(db.query(SponsoredOffer.category, func.count(SponsoredOffer.id)).filter(*live).group_by(SponsoredOffer.category).all()),
        "merchants": dict(db.query(SponsoredOffer.merchant, func.count(SponsoredOffer.id)).filter(*live).group_by(SponsoredOffer.merchant).all()),
    }


# What each fitness goal tends to need, used when an offer has no explicit goal_tags.
GOAL_CATEGORIES = {
    "muscle_gain": ("protein", "creatine", "supplements", "equipment", "pre_workout"),
    "build_muscle": ("protein", "creatine", "supplements", "equipment", "pre_workout"),
    "strength": ("creatine", "equipment", "protein", "accessories"),
    "weight_loss": ("smartwatches", "nutrition", "apparel", "accessories"),
    "fat_loss": ("smartwatches", "nutrition", "apparel", "accessories"),
    "endurance": ("smartwatches", "apparel", "nutrition", "supplements"),
    "general_fitness": ("protein", "smartwatches", "apparel", "accessories"),
}


@router.get("/recommended")
def recommended_offers(
    limit: int = Query(default=8, ge=1, le=20),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Offers matched to the user's own goal and preferred activities (personal profile, by user_id)."""
    from app.models.personal import PersonalFitnessProfile

    profile = db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == tenant.user_id).first()
    goal = (profile.goal if profile else None) or "general_fitness"
    acts = ((profile.preferred_activities or "") if profile else "").lower()
    cats = list(GOAL_CATEGORIES.get(goal, GOAL_CATEGORIES["general_fitness"]))
    if any(a in acts for a in ("running", "walking", "cycling", "swimming")) and "smartwatches" not in cats:
        cats.append("smartwatches")
    if "strength" in acts or "gym" in acts:
        cats.extend(c for c in ("protein", "creatine") if c not in cats)

    def score(o: SponsoredOffer) -> float:
        tags = [t for t in (o.goal_tags or "").split(",") if t]
        s = 0.0
        if goal in tags:
            s += 10
        if o.category in cats:
            s += 6 - cats.index(o.category) * 0.5
        if o.is_featured:
            s += 2
        s += (o.rating or 0) * 0.4
        return s

    offers = db.query(SponsoredOffer).filter(SponsoredOffer.is_active == True, SponsoredOffer.approval_status == "approved").all()  # noqa: E712
    ranked = sorted((o for o in offers if score(o) > 2.5), key=lambda o: (-score(o), o.rank))
    return {"goal": goal, "items": [_out(o) for o in ranked[:limit]]}


@router.post("/offers/{offer_id}/click")
def record_click(
    offer_id: str,
    body: ClickIn | None = None,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Counts an outbound click (anonymously) and returns the partner URL to open."""
    offer = db.get(SponsoredOffer, offer_id)
    if offer is None or not offer.is_active or offer.approval_status != "approved":
        raise HTTPException(status_code=404, detail="Offer not found.")
    db.add(SponsoredOfferClick(offer_id=offer.id, platform=body.platform if body else None,
                               source=(body.source or None) if body else None))
    db.commit()
    return {"destination_url": offer.destination_url}


# ─── Super admin management ──────────────────────────────────────────────


@router.get("/admin/offers")
def admin_list_offers(_: TenantContext = Depends(_require_superadmin), db: Session = Depends(get_db)):
    counts = dict(
        db.query(SponsoredOfferClick.offer_id, func.count(SponsoredOfferClick.id))
        .group_by(SponsoredOfferClick.offer_id)
        .all()
    )
    rows = db.query(SponsoredOffer).order_by(SponsoredOffer.rank.asc(), SponsoredOffer.created_at.desc()).all()
    return [_out(o, counts.get(o.id, 0)) for o in rows]


@router.post("/admin/offers", status_code=201)
def admin_create_offer(data: OfferIn, tenant: TenantContext = Depends(_require_superadmin), db: Session = Depends(get_db)):
    _check_category(db, data.category)
    approved = _is_approver(db, tenant)  # products from admins without shop.approve wait for review
    offer = SponsoredOffer(**data.model_dump(), created_by_user_id=tenant.user_id, submitted_by_user_id=tenant.user_id,
                           approval_status="approved" if approved else "pending",
                           price_updated_at=datetime.now(timezone.utc).replace(tzinfo=None) if data.price_label else None)
    db.add(offer)
    db.commit()
    db.refresh(offer)
    return _out(offer, 0)


@router.post("/admin/offers/bulk", status_code=201)
def admin_create_offers(body: OffersIn, tenant: TenantContext = Depends(_require_superadmin), db: Session = Depends(get_db)):
    """Adds many products at once. A link that is already in the shop is left as it is, so a list can be sent again."""
    for category in {i.category for i in body.items}:
        _check_category(db, category)
    links = {i.destination_url for i in body.items}
    seen = {u for (u,) in db.query(SponsoredOffer.destination_url).filter(SponsoredOffer.destination_url.in_(links))}
    status = "approved" if _is_approver(db, tenant) else "pending"
    now = datetime.now(timezone.utc).replace(tzinfo=None)
    added = 0
    for item in body.items:
        if item.destination_url in seen:
            continue
        seen.add(item.destination_url)
        db.add(SponsoredOffer(**item.model_dump(), created_by_user_id=tenant.user_id, submitted_by_user_id=tenant.user_id,
                              approval_status=status, price_updated_at=now if item.price_label else None))
        added += 1
    db.commit()
    return {"added": added, "already_there": len(body.items) - added, "approval_status": status}


@router.put("/admin/offers/{offer_id}")
def admin_update_offer(
    offer_id: str, data: OfferIn, tenant: TenantContext = Depends(_require_superadmin), db: Session = Depends(get_db)
):
    offer = db.get(SponsoredOffer, offer_id)
    if offer is None:
        raise HTTPException(status_code=404, detail="Offer not found.")
    _check_category(db, data.category)
    if not _is_approver(db, tenant):
        offer.approval_status, offer.submitted_by_user_id = "pending", tenant.user_id  # edits need review again
    if data.price_label != offer.price_label:
        offer.price_updated_at = datetime.now(timezone.utc).replace(tzinfo=None) if data.price_label else None
    for k, v in data.model_dump().items():
        setattr(offer, k, v)
    db.commit()
    db.refresh(offer)
    return _out(offer)


@router.delete("/admin/offers/{offer_id}")
def admin_deactivate_offer(offer_id: str, _: TenantContext = Depends(_require_superadmin), db: Session = Depends(get_db)):
    """Deactivates (never hard-deletes) so click history stays reportable."""
    offer = db.get(SponsoredOffer, offer_id)
    if offer is None:
        raise HTTPException(status_code=404, detail="Offer not found.")
    offer.is_active = False
    db.commit()
    return {"status": "deactivated"}


@router.get("/admin/stats")
def admin_shop_stats(days: int = Query(default=30, ge=1, le=365), _: TenantContext = Depends(_require_superadmin),
                     db: Session = Depends(get_db)):
    """Outbound clicks only. Orders and commissions come from the Amazon / Nutrabay dashboards."""
    since = datetime.now(timezone.utc).replace(tzinfo=None) - timedelta(days=days)
    base = (db.query(SponsoredOfferClick, SponsoredOffer)
            .join(SponsoredOffer, SponsoredOffer.id == SponsoredOfferClick.offer_id)
            .filter(SponsoredOfferClick.created_at >= since))
    by_merchant: dict[str, int] = {}
    by_category: dict[str, int] = {}
    by_offer: dict[str, dict] = {}
    total = 0
    for click, offer in base.all():
        total += 1
        by_merchant[offer.merchant or "other"] = by_merchant.get(offer.merchant or "other", 0) + 1
        by_category[offer.category] = by_category.get(offer.category, 0) + 1
        row = by_offer.setdefault(offer.id, {"id": offer.id, "title": offer.title, "merchant": offer.merchant, "clicks": 0})
        row["clicks"] += 1
    totals = db.query(func.coalesce(func.sum(SponsoredOffer.conversions), 0),
                      func.coalesce(func.sum(SponsoredOffer.commission_total), 0)).one()
    return {"days": days, "clicks": total, "conversions": int(totals[0] or 0),
            "commission_total": float(totals[1] or 0), "by_merchant": by_merchant, "by_category": by_category,
            "top_products": sorted(by_offer.values(), key=lambda r: -r["clicks"])[:10]}
