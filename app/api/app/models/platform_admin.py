"""
Platform (super admin) control-center tables. Platform-owned: none of these carry a workspace_id.

- PlatformAdminProfile: RBAC for super admins (root flag, permission list, TOTP 2FA).
- PlatformUserControl: moderation state for any user (suspended / blocked / soft-deleted / verified).
- PlatformGymState: registration approval state for a gym (absent row = approved).
- PlatformCampaign / PlatformCampaignRecipient: emails and in-app/push notifications sent by admins,
  with one row per recipient so delivery, failure and click status are real.
- PlatformCommPreference: per-user consent and unsubscribe for promotional messages.
- PlatformFeatureFlag / Override / Change: gradual rollout, per-subject overrides and rollback history.
- PlatformSetting: key/value configuration; secret values are write-only.
- PlatformCoupon, AffiliatePartner: platform discounts and shop partners.
"""
from datetime import datetime, timezone

from sqlalchemy import JSON, Boolean, Column, DateTime, Float, ForeignKey, Index, Integer, String, Text, UniqueConstraint

from app.core.database import Base
from app.models.base import TimestampMixin, generate_uuid


def _now() -> datetime:
    return datetime.now(timezone.utc)


class PlatformAdminProfile(Base, TimestampMixin):
    __tablename__ = "platform_admin_profiles"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True, index=True)
    is_root = Column(Boolean, nullable=False, default=False)
    role_label = Column(String(40), nullable=False, default="custom")
    permissions = Column(JSON, nullable=False, default=list)
    created_by = Column(String(64), nullable=True)
    deactivated_at = Column(DateTime, nullable=True)
    totp_secret = Column(String(64), nullable=True)  # base32; never returned by the API
    totp_enabled = Column(Boolean, nullable=False, default=False)
    last_login_ip = Column(String(64), nullable=True)
    last_login_agent = Column(String(255), nullable=True)


class PlatformUserControl(Base, TimestampMixin):
    __tablename__ = "platform_user_controls"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True, index=True)
    status = Column(String(20), nullable=False, default="active")  # active | suspended | blocked | deleted
    status_reason = Column(Text, nullable=True)
    status_changed_by = Column(String(64), nullable=True)
    status_changed_at = Column(DateTime, nullable=True)
    admin_verified = Column(Boolean, nullable=False, default=False)
    deleted_at = Column(DateTime, nullable=True)


class PlatformGymState(Base, TimestampMixin):
    __tablename__ = "platform_gym_states"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    workspace_id = Column(String(64), ForeignKey("workspaces.id", ondelete="CASCADE"), nullable=False, unique=True, index=True)
    approval_status = Column(String(20), nullable=False, default="approved")  # pending | approved | rejected
    reason = Column(Text, nullable=True)
    decided_by = Column(String(64), nullable=True)
    decided_at = Column(DateTime, nullable=True)


class GymFeatureBlock(Base, TimestampMixin):
    """A tool a super admin turned off for one gym. Lifting a block closes the row, so the history stays."""
    __tablename__ = "gym_feature_blocks"
    __table_args__ = (Index("ix_gym_feature_blocks_ws_lifted", "workspace_id", "lifted_at"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    workspace_id = Column(String(64), ForeignKey("workspaces.id", ondelete="CASCADE"), nullable=False, index=True)
    tool = Column(String(40), nullable=False)  # a key of app/services/tool_access.py TOOLS
    reason = Column(String(500), nullable=False)
    blocked_by = Column(String(64), nullable=True)
    lifted_at = Column(DateTime, nullable=True)
    lifted_by = Column(String(64), nullable=True)
    lifted_note = Column(String(500), nullable=True)


class PlatformCampaign(Base, TimestampMixin):
    __tablename__ = "platform_campaigns"
    __table_args__ = (Index("ix_platform_campaigns_status_sched", "status", "scheduled_at"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    kind = Column(String(20), nullable=False)  # email | notification
    category = Column(String(30), nullable=False, default="announcement")
    # announcement | promotional | warning | renewal_reminder | transactional
    title = Column(String(200), nullable=False)  # email subject / notification title
    body = Column(Text, nullable=False)
    channels = Column(JSON, nullable=False, default=list)  # notification: in_app, push; email: email
    icon = Column(String(40), nullable=True)
    action_url = Column(String(512), nullable=True)
    audience = Column(JSON, nullable=False, default=dict)
    template_id = Column(String(64), nullable=True)
    status = Column(String(20), nullable=False, default="draft")
    # draft | scheduled | sending | completed | completed_with_errors | failed | cancelled
    scheduled_at = Column(DateTime, nullable=True)
    started_at = Column(DateTime, nullable=True)
    completed_at = Column(DateTime, nullable=True)
    recipient_count = Column(Integer, nullable=False, default=0)
    sent_count = Column(Integer, nullable=False, default=0)
    failed_count = Column(Integer, nullable=False, default=0)
    skipped_count = Column(Integer, nullable=False, default=0)
    click_count = Column(Integer, nullable=False, default=0)
    created_by = Column(String(64), nullable=True)


class PlatformCampaignRecipient(Base, TimestampMixin):
    __tablename__ = "platform_campaign_recipients"
    __table_args__ = (
        UniqueConstraint("campaign_id", "user_id", "channel", name="uq_campaign_recipient"),
        Index("ix_campaign_recipient_status", "campaign_id", "status"),
    )

    id = Column(String(64), primary_key=True, default=generate_uuid)
    campaign_id = Column(String(64), ForeignKey("platform_campaigns.id", ondelete="CASCADE"), nullable=False, index=True)
    user_id = Column(String(64), nullable=True, index=True)
    email = Column(String(255), nullable=True)
    channel = Column(String(20), nullable=False)  # email | in_app | push
    status = Column(String(30), nullable=False, default="queued")
    # queued | sent | failed | bounced | skipped_not_configured | skipped_no_consent | skipped_unsubscribed | skipped_no_contact
    error = Column(String(500), nullable=True)
    sent_at = Column(DateTime, nullable=True)
    clicked_at = Column(DateTime, nullable=True)
    notification_id = Column(String(64), nullable=True)


class PlatformCommPreference(Base, TimestampMixin):
    __tablename__ = "platform_comm_preferences"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    user_id = Column(String(64), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, unique=True, index=True)
    promotional_opt_in = Column(Boolean, nullable=False, default=False)
    consent_at = Column(DateTime, nullable=True)
    unsubscribed_at = Column(DateTime, nullable=True)  # blocks promotional email and push


class PlatformFeatureFlag(Base, TimestampMixin):
    __tablename__ = "platform_feature_flags"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    key = Column(String(80), nullable=False, unique=True, index=True)
    name = Column(String(120), nullable=False)
    description = Column(Text, nullable=True)
    enabled = Column(Boolean, nullable=False, default=False)
    audience = Column(String(20), nullable=False, default="all")  # all | gyms | individuals
    rollout_percent = Column(Integer, nullable=False, default=100)
    version = Column(Integer, nullable=False, default=1)
    updated_by = Column(String(64), nullable=True)


class PlatformFeatureOverride(Base, TimestampMixin):
    __tablename__ = "platform_feature_overrides"
    __table_args__ = (UniqueConstraint("flag_id", "subject_type", "subject_id", name="uq_feature_override"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    flag_id = Column(String(64), ForeignKey("platform_feature_flags.id", ondelete="CASCADE"), nullable=False, index=True)
    subject_type = Column(String(20), nullable=False)  # user | workspace
    subject_id = Column(String(64), nullable=False, index=True)
    enabled = Column(Boolean, nullable=False)


class PlatformFeatureChange(Base, TimestampMixin):
    """Snapshot of a flag before each change. Rolling back re-applies a snapshot as a new version."""
    __tablename__ = "platform_feature_changes"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    flag_id = Column(String(64), ForeignKey("platform_feature_flags.id", ondelete="CASCADE"), nullable=False, index=True)
    version = Column(Integer, nullable=False)
    before = Column(JSON, nullable=False)
    after = Column(JSON, nullable=False)
    changed_by = Column(String(64), nullable=True)


class PlatformSetting(Base, TimestampMixin):
    __tablename__ = "platform_settings"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    key = Column(String(80), nullable=False, unique=True, index=True)
    value = Column(Text, nullable=True)
    is_secret = Column(Boolean, nullable=False, default=False)
    updated_by = Column(String(64), nullable=True)


class PlatformCoupon(Base, TimestampMixin):
    __tablename__ = "platform_coupons"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    code = Column(String(40), nullable=False, unique=True, index=True)
    description = Column(String(255), nullable=True)
    percent_off = Column(Float, nullable=True)
    amount_off_inr = Column(Float, nullable=True)
    plan_codes = Column(JSON, nullable=True)  # null = every plan
    max_redemptions = Column(Integer, nullable=True)
    redeemed_count = Column(Integer, nullable=False, default=0)
    valid_from = Column(DateTime, nullable=True)
    valid_until = Column(DateTime, nullable=True)
    is_active = Column(Boolean, nullable=False, default=True)
    created_by = Column(String(64), nullable=True)


class PlatformCouponRedemption(Base, TimestampMixin):
    """One confirmed use of a coupon. A gym can use each coupon once."""
    __tablename__ = "platform_coupon_redemptions"
    __table_args__ = (UniqueConstraint("coupon_id", "workspace_id", name="uq_platform_coupon_once_per_gym"),)

    id = Column(String(64), primary_key=True, default=generate_uuid)
    coupon_id = Column(String(64), ForeignKey("platform_coupons.id", ondelete="CASCADE"), nullable=False, index=True)
    workspace_id = Column(String(64), ForeignKey("workspaces.id", ondelete="CASCADE"), nullable=False, index=True)
    order_id = Column(String(36), nullable=False, unique=True)
    discount_minor = Column(Integer, nullable=False)
    redeemed_at = Column(DateTime(timezone=True), nullable=False)


class AffiliatePartner(Base, TimestampMixin):
    __tablename__ = "affiliate_partners"

    id = Column(String(64), primary_key=True, default=generate_uuid)
    name = Column(String(120), nullable=False, unique=True)
    merchant = Column(String(20), nullable=False, default="other")  # amazon | nutrabay | other
    website_url = Column(String(500), nullable=True)
    tracking_tag = Column(String(120), nullable=True)
    commission_rate_pct = Column(Float, nullable=True)
    contact_email = Column(String(255), nullable=True)
    is_active = Column(Boolean, nullable=False, default=True)
    notes = Column(Text, nullable=True)
