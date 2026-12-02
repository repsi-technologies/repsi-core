"""Sponsored partner shop: signed-in users browse offers; super admins manage them."""
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field, field_validator
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.middleware.tenant import TenantContext, get_current_tenant
from app.models.shop import SponsoredOffer, SponsoredOfferClick
from app.models.user import User

router = APIRouter(prefix="/shop", tags=["Sponsored Shop"])

CATEGORIES = ("supplements", "gear", "apparel", "nutrition", "apps")


def _require_superadmin(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)) -> TenantContext:
    user = db.get(User, tenant.user_id)
    if tenant.role != "SUPER_ADMIN" or user is None or not user.is_superadmin:
        raise HTTPException(status_code=403, detail="Super admin access required.")
    return tenant


class OfferIn(BaseModel):
    partner_name: str = Field(min_length=1, max_length=120)
    title: str = Field(min_length=1, max_length=160)
    description: Optional[str] = Field(default=None, max_length=2000)
    category: Literal["supplements", "gear", "apparel", "nutrition", "apps"] = "supplements"
    image_url: Optional[str] = Field(default=None, max_length=500)
    destination_url: str = Field(max_length=1000)
    price_label: Optional[str] = Field(default=None, max_length=60)
    coupon_code: Optional[str] = Field(default=None, max_length=60)
    disclosure: str = Field(default="Sponsored · REPSI may earn a commission", min_length=5, max_length=160)
    rank: int = Field(default=100, ge=0, le=10000)
    is_active: bool = True

    @field_validator("destination_url", "image_url")
    @classmethod
    def _https_only(cls, v: Optional[str]) -> Optional[str]:
        if v is None or v == "":
            return None
        v = v.strip()
        if not v.lower().startswith("https://"):
            raise ValueError("Links must start with https://")
        return v


class ClickIn(BaseModel):
    platform: Optional[Literal["web", "android", "ios"]] = None


def _out(o: SponsoredOffer, clicks: int | None = None) -> dict:
    data = {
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
    }
    if clicks is not None:
        data["clicks"] = clicks
    return data


@router.get("/offers")
def list_offers(
    category: Optional[str] = Query(default=None, max_length=40),
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    q = db.query(SponsoredOffer).filter(SponsoredOffer.is_active == True)  # noqa: E712
    if category:
        q = q.filter(SponsoredOffer.category == category)
    return [_out(o) for o in q.order_by(SponsoredOffer.rank.asc(), SponsoredOffer.created_at.desc()).limit(100).all()]


@router.post("/offers/{offer_id}/click")
def record_click(
    offer_id: str,
    body: ClickIn | None = None,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Counts an outbound click (anonymously) and returns the partner URL to open."""
    offer = db.get(SponsoredOffer, offer_id)
    if offer is None or not offer.is_active:
        raise HTTPException(status_code=404, detail="Offer not found.")
    db.add(SponsoredOfferClick(offer_id=offer.id, platform=body.platform if body else None))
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
    offer = SponsoredOffer(**data.model_dump(), created_by_user_id=tenant.user_id)
    db.add(offer)
    db.commit()
    db.refresh(offer)
    return _out(offer, 0)


@router.put("/admin/offers/{offer_id}")
def admin_update_offer(
    offer_id: str, data: OfferIn, _: TenantContext = Depends(_require_superadmin), db: Session = Depends(get_db)
):
    offer = db.get(SponsoredOffer, offer_id)
    if offer is None:
        raise HTTPException(status_code=404, detail="Offer not found.")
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
