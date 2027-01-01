from app.core.database import Base
from app.models.attendance import (
    Attendance,
    AttendanceMethod,
    ClassAttendance,
    AttendanceQR,
    AttendanceSettings,
    GymLocation,
    BranchAssignment,
    CheckoutType,
    AttendanceStatus,
    AttendanceCorrection,
    MemberPassRedemption,
    StaffCorrectionRequest,
    KioskDevice,
)
from app.models.auth import AuthIdentity, AuthSession, EmailOtpChallenge, LoginHandoffToken, PasswordResetToken, PendingRegistration, PhoneOtpChallenge
from app.models.base import TenantMixin, TimestampMixin
from app.models.finance import CashReconciliation, Expense, Invoice, Payment, PaymentMethod, PaymentStatus, Refund, WorkspaceCounter
from app.models.payment_settings import BusinessPaymentSettings, ManualPaymentSubmission, SubmissionStatus
from app.models.invitation import GymInvitation, InvitationRole, InvitationStatus
from app.models.event import GymEvent, GymEventRsvp
from app.models.health import HealthDailyActivity
from app.models.machine import GymMachine
from app.models.member import Member, Membership, MembershipPlan, MemberStatus
from app.models.member_section import MemberSection
from app.models.member_records import MemberDocument, MemberEvent, MemberNote, MembershipEvent, MembershipFreeze
from app.models.system import Activity, AuditLog, Notification, Report, SavedReport
from app.models.trainer import (
    GymClass,
    Trainer,
    TrainerStatus,
    TrainerClient,
    TrainerClientStatus,
    TrainingSession,
    SessionStatus,
    ClientNote,
)
from app.models.user import User, UserRole, Workspace, WorkspaceMember
from app.models.workout import Workout, WorkoutPlan, WorkoutStatus
from app.models.coaching import MemberGoal, TrainerRequest
from app.models.nutrition import (ChatMessage, ChatReport, ChatReportEvent, Conversation, DietAssignment, DietPlan, DietPreference,
                                  DietPlanVersion, MealLog, WaterLog)
from app.models.fitness import (
    BodyMeasurement,
    Exercise,
    FitnessAssessment,
    MeasurementType,
    WorkoutAssignment,
    WorkoutAssignmentEvent,
    WorkoutDay,
    WorkoutItem,
    WorkoutProgram,
    WorkoutProgramVersion,
    WorkoutSession,
    WorkoutSetLog,
)
from app.models.crm import Lead, LeadActivity, LeadFollowUp, LeadStatus, LeadPriority, FollowUpType, FollowUpStatus
from app.models.website import Website
from app.models.billing import (
    SubscriptionPlan,
    GymSubscription,
    SubscriptionAuditLog,
    SubscriptionPayment,
    BillingInvoice,
    BillingWebhookEvent,
    SubscriptionStatus,
    BillingCycle,
    PaymentStatus as BillingPaymentStatus,
)
from app.models.biometric import BiometricDevice, BiometricDeviceStatus
from app.models.ai import AiAnswerReport, AiPlatformSetting, AiResponseCache, AiUsageLog, UserAiConnection
from app.models.communication import Broadcast, DeviceToken, MessageTemplate, NotificationDelivery, NotificationPreference
from app.models.personal import (
    BarcodeProduct,
    GymJoinRequest,
    PersonalActivitySession,
    PersonalActivityStream,
    PersonalFitnessProfile,
    PersonalPhysiqueGoal,
    PersonalProgressPhoto,
    PersonalFoodItem,
    PersonalFoodLog,
    PersonalMealTemplate,
    PersonalMeasurement,
    PersonalShoe,
    PersonalWaterLog,
    PersonalWorkoutPlan,
)

__all__ = [
    "AiResponseCache",
    "AiUsageLog",
    "AiAnswerReport",
    "UserAiConnection",
    "Broadcast",
    "MessageTemplate",
    "NotificationDelivery",
    "NotificationPreference",
    "Activity",
    "Attendance",
    "AttendanceMethod",
    "AuditLog",
    "Base",
    "ClassAttendance",
    "ClientNote",
    "Expense",
    "GymClass",
    "GymInvitation",
    "GymMachine",
    "InvitationRole",
    "InvitationStatus",
    "Invoice",
    "Member",
    "AttendanceCorrection",
    "MemberPassRedemption",
    "MemberEvent",
    "MemberNote",
    "MembershipEvent",
    "MembershipFreeze",
    "MemberStatus",
    "Membership",
    "MembershipPlan",
    "Notification",
    "Payment",
    "PaymentMethod",
    "PaymentStatus",
    "PendingRegistration",
    "Report",
    "SessionStatus",
    "TenantMixin",
    "TimestampMixin",
    "Trainer",
    "TrainerClient",
    "TrainerClientStatus",
    "TrainerStatus",
    "TrainingSession",
    "User",
    "UserRole",
    "Workout",
    "WorkoutPlan",
    "WorkoutStatus",
    "BodyMeasurement",
    "Exercise",
    "FitnessAssessment",
    "MeasurementType",
    "WorkoutAssignment",
    "WorkoutAssignmentEvent",
    "WorkoutDay",
    "WorkoutItem",
    "WorkoutProgram",
    "WorkoutProgramVersion",
    "WorkoutSession",
    "WorkoutSetLog",
    "Workspace",
    "WorkspaceMember",
    "Lead",
    "LeadActivity",
    "LeadFollowUp",
    "LeadStatus",
    "LeadPriority",
    "FollowUpType",
    "FollowUpStatus",
    "Website",
    "SubscriptionPlan",
    "GymSubscription",
    "SubscriptionPayment",
    "BillingInvoice",
    "BillingWebhookEvent",
    "SubscriptionStatus",
    "BillingCycle",
    "BillingPaymentStatus",
    "BiometricDevice",
    "BiometricDeviceStatus",
    "BusinessPaymentSettings",
    "ManualPaymentSubmission",
    "SubmissionStatus",
]



from app.models.booking import ClassBooking, ClassSession, TrainerAvailability, TrainerTimeOff
from app.models.offers import Coupon, CouponRedemption
from app.models.support import SupportMessage, SupportTicket
from app.models.jobs import JobRun
from app.models.saas import (
    SaasAudit,
    SaasEntitlement,
    SaasHandoffToken,
    SaasInvoice,
    SaasInvoiceCounter,
    SaasOrder,
    SaasPaymentAttempt,
    SaasPlan,
    SaasPlanPrice,
    SaasRefund,
    SaasSubscription,
    SaasWebhookEvent,
)

from app.models.meta_leads import MetaConnectSession, MetaLeadPage, MetaLeadRecord  # noqa: E402,F401
from app.models.shop import SponsoredOffer, SponsoredOfferClick  # noqa: E402,F401
from app.models.site_content import BlogPost, SiteMessage  # noqa: E402,F401
from app.models.platform_usage import MessageLog, SiteEvent, WalletReading  # noqa: E402,F401

from app.models.platform_admin import (  # noqa: E402,F401
    AffiliatePartner, PlatformAdminProfile, PlatformCampaign, PlatformCampaignRecipient, PlatformCommPreference,
    PlatformCoupon, PlatformFeatureChange, PlatformFeatureFlag, PlatformFeatureOverride, PlatformGymState,
    PlatformSetting, PlatformUserControl,
)
