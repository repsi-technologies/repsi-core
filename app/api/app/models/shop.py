"""
Sponsored partner shop (platform-wide, not tenant-owned).

REPSI does not sell or collect payment for these products. Each offer links out to a partner
store; revenue comes from the partner (sponsorship / affiliate commission). Clicks are counted
anonymously (no user_id) so partners can be reported aggregate numbers only.
"""
from sqlalchemy import Boolean, Column, DateTime, Float, ForeignKey, Index, Integer, String, Text

from app.core.database import Base
from app.models.base import TimestampMixin, generate_uuid


class SponsoredOffer(Base, TimestampMixin):
    __tablename__ = "sponsored_offers"
    __table_args__ = (Index("ix_sponsored_offers_active_rank", "is_active", "rank"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    partner_name = Column(String(120), nullable=False)
    title = Column(String(160), nullable=False)
    description = Column(Text, nullable=True)
    category = Column(String(40), nullable=False, default="supplements")  # supplements | gear | apparel | nutrition | apps
    image_url = Column(String(500), nullable=True)
    destination_url = Column(String(1000), nullable=False)  # https only, validated in the schema
    price_label = Column(String(60), nullable=True)  # display only, e.g. "From ₹1,999"
    coupon_code = Column(String(60), nullable=True)
    disclosure = Column(String(160), nullable=False, default="Sponsored · REPSI may earn a commission")
    rank = Column(Integer, nullable=False, default=100)
    merchant = Column(String(20), nullable=False, default="other", server_default="other")  # amazon | nutrabay | other
    is_featured = Column(Boolean, nullable=False, default=False, server_default="0")
    price_updated_at = Column(DateTime, nullable=True)  # when price_label was last checked
    is_active = Column(Boolean, nullable=False, default=True)
    rating = Column(Float, nullable=True)  # store rating shown on the partner page (0-5), display only
    rating_count = Column(Integer, nullable=True)
    goal_tags = Column(String(200), nullable=True)  # comma list: weight_loss,muscle_gain,endurance,general_fitness,...
    # Reported by the partner dashboards (Amazon Associates / Nutrabay) and entered by an admin.
    conversions = Column(Integer, nullable=False, default=0, server_default="0")
    commission_total = Column(Float, nullable=False, default=0, server_default="0")
    created_by_user_id = Column(String(64), nullable=True)
    # Products added by admins without `shop.approve` wait here; only "approved" offers reach users.
    approval_status = Column(String(20), nullable=False, default="approved", server_default="approved")
    submitted_by_user_id = Column(String(64), nullable=True)
    partner_id = Column(String(64), nullable=True)


class SponsoredOfferClick(Base, TimestampMixin):
    """Anonymous outbound-click counter row (one per click)."""

    __tablename__ = "sponsored_offer_clicks"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    offer_id = Column(String(64), ForeignKey("sponsored_offers.id", ondelete="CASCADE"), nullable=False, index=True)
    platform = Column(String(20), nullable=True)  # web | android | ios
    source = Column(String(40), nullable=True)  # page the click came from, e.g. shop_home, product, coach
