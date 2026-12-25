import enum
from sqlalchemy import Column, String, Integer, Float, Boolean, Enum, ForeignKey, Date, Text, Index
from sqlalchemy.orm import relationship
from app.core.database import Base
from app.models.base import TimestampMixin, TenantMixin, generate_uuid


class MemberStatus(str, enum.Enum):
    # Shared by Member (account status) and Membership (period status).
    # Account statuses: ACTIVE, INACTIVE, SUSPENDED, ARCHIVED.
    # Period statuses: ACTIVE, FROZEN, EXPIRED, CANCELLED (EXPIRING is legacy/display only).
    ACTIVE = "active"
    EXPIRING = "expiring"
    EXPIRED = "expired"
    FROZEN = "frozen"
    CANCELLED = "cancelled"
    SUSPENDED = "suspended"
    INACTIVE = "inactive"
    ARCHIVED = "archived"


class MembershipPlan(Base, TimestampMixin, TenantMixin):
    __tablename__ = "membership_plans"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    name = Column(String(150), nullable=False)  # Monthly, Quarterly, Half-Yearly, Annual
    description = Column(Text, nullable=True)
    duration_months = Column(Integer, default=1, nullable=False)
    price = Column(Float, nullable=False)
    features = Column(Text, nullable=True)  # JSON or comma-separated list of amenities
    is_active = Column(Boolean, default=True, nullable=False)
    # Structured access rules checked at check-in (JSON): {"branch_ids": [...], "weekdays": [0-6],
    # "start_time": "06:00", "end_time": "11:00", "max_visits_per_week": 3}. NULL = unrestricted.
    access_rules = Column(Text, nullable=True)
    # Group-class bookings included per membership period; NULL = unlimited, 0 = none.
    class_credits = Column(Integer, nullable=True)
    guest_passes = Column(Integer, nullable=True)

    # Relationships
    memberships = relationship("Membership", back_populates="plan")


class Member(Base, TimestampMixin, TenantMixin):
    __tablename__ = "members"
    __table_args__ = (
        Index("ix_members_ws_status", "workspace_id", "status"),
        Index("ix_members_ws_joined", "workspace_id", "joined_date"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True)
    first_name = Column(String(100), nullable=False)
    last_name = Column(String(100), nullable=True, default="")
    email = Column(String(255), nullable=True, index=True)
    phone = Column(String(50), nullable=True, index=True)
    avatar_url = Column(String(512), nullable=True)
    gender = Column(String(20), nullable=True)
    date_of_birth = Column(Date, nullable=True)
    emergency_contact = Column(String(100), nullable=True)
    injuries = Column(Text, nullable=True)  # what a solo trainer must work around; the client sees it too
    status = Column(Enum(MemberStatus), default=MemberStatus.ACTIVE, nullable=False, index=True)
    joined_date = Column(Date, nullable=False)
    notes = Column(Text, nullable=True)

    # Assigned Personal Trainer (optional)
    trainer_id = Column(String(64), nullable=True)

    # Institution gyms (college/company): who the member is and whether they pay at all.
    # member_category: general | hosteller | day_scholar | staff (see MEMBER_CATEGORIES).
    member_category = Column(String(30), nullable=True, index=True)
    # Fee-exempt members (e.g. hostellers whose fee is covered) never get dues, invoices or payment reminders.
    fee_exempt = Column(Boolean, default=False, nullable=False)
    roll_number = Column(String(50), nullable=True, index=True)
    department = Column(String(100), nullable=True)
    academic_year = Column(String(20), nullable=True)
    hostel_name = Column(String(100), nullable=True)

    @property
    def photo_url(self):
        """The photo the gym took, else the one the member put on their own REPSI account."""
        return self.avatar_url or (self.user.avatar_url if self.user else None)

    @property
    def repsi_access(self) -> str:
        return "Connected" if self.user_id else "Not connected"

    @property
    def plan_name(self):
        if self.memberships:
            active = [m for m in self.memberships if m.status == MemberStatus.ACTIVE]
            if active and active[0].plan:
                return active[0].plan.name
            if self.memberships[0].plan:
                return self.memberships[0].plan.name
        return None

    @property
    def membership_end_date(self):
        """End date of the latest active/frozen period, else of the most recent period."""
        if not self.memberships:
            return None
        current = [m for m in self.memberships if m.status in (MemberStatus.ACTIVE, MemberStatus.FROZEN)]
        pool = current or self.memberships
        return max(m.end_date for m in pool)

    # Relationships
    memberships = relationship("Membership", back_populates="member", cascade="all, delete-orphan")
    user = relationship("User", viewonly=True)


class Membership(Base, TimestampMixin, TenantMixin):
    __tablename__ = "memberships"
    __table_args__ = (
        Index("ix_memberships_ws_member_status", "workspace_id", "member_id", "status"),
        Index("ix_memberships_ws_status_end", "workspace_id", "status", "end_date"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    member_id = Column(String(64), ForeignKey("members.id", ondelete="CASCADE"), nullable=False, index=True)
    plan_id = Column(String(64), ForeignKey("membership_plans.id"), nullable=False, index=True)
    start_date = Column(Date, nullable=False)
    end_date = Column(Date, nullable=False, index=True)
    status = Column(Enum(MemberStatus), default=MemberStatus.ACTIVE, nullable=False)
    price_paid = Column(Float, nullable=False)
    auto_renew = Column(Boolean, default=False, nullable=False)

    # Relationships
    member = relationship("Member", back_populates="memberships")
    plan = relationship("MembershipPlan", back_populates="memberships")
