"""Owner-defined member sections (e.g. "Day scholar 18-21", "Morning batch").

Built-in sections (general, hosteller, day_scholar, staff) always exist; a row with a built-in key
only carries that section's monthly fee. A member's section is the `members.member_category` key. Sections are archived, never deleted,
so members already in one keep a readable label.
"""
from sqlalchemy import Boolean, Column, Float, Integer, String, UniqueConstraint

from app.core.database import Base
from app.models.base import TenantMixin, TimestampMixin, generate_uuid


class MemberSection(Base, TimestampMixin, TenantMixin):
    __tablename__ = "member_sections"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    key = Column(String(30), nullable=False)
    label = Column(String(60), nullable=False)
    # Members put in this section default to no fee (never billed or reminded).
    fee_exempt = Column(Boolean, default=False, nullable=False)
    # Monthly fee for members of this section, used instead of the plan price when a join request is
    # approved (scaled by the plan's months). NULL = the plan price applies.
    fee_amount = Column(Float, nullable=True)
    is_active = Column(Boolean, default=True, nullable=False)
    sort_order = Column(Integer, default=0, nullable=False)

    __table_args__ = (UniqueConstraint("workspace_id", "key", name="uq_member_sections_ws_key"),)
