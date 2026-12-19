import re
from typing import Annotated, Optional, List, Dict, Any, Literal
from datetime import date, datetime
from pydantic import AliasChoices, BaseModel, EmailStr, ConfigDict, Field, TypeAdapter, ValidationError, field_validator
from app.models.member import MemberStatus

_EMAIL_ADAPTER = TypeAdapter(EmailStr)

# Institution gyms (colleges): who the member is. Hostellers are fee-exempt unless set otherwise.
# A section key: built-in (general, hosteller, day_scholar, staff) or one the gym created
# (validated against the workspace in app/services/member_sections.py).
MemberCategory = Annotated[str, Field(pattern=r"^[a-z0-9_]{2,30}$")]
FEE_EXEMPT_BY_DEFAULT = {"hosteller"}


def _validate_member_first_name(v: Optional[str], required: bool = False) -> Optional[str]:
    if v is None:
        if required:
            raise ValueError("First name is required.")
        return None
    cleaned = v.strip()
    if not cleaned:
        raise ValueError("First name cannot be blank.")
    if len(cleaned) > 100:
        raise ValueError("First name must be 100 characters or fewer.")
    return cleaned


def _validate_member_email(v: Optional[str]) -> Optional[str]:
    if v is None:
        return None
    cleaned = v.strip()
    if not cleaned:
        return None
    try:
        return str(_EMAIL_ADAPTER.validate_python(cleaned))
    except ValidationError as exc:
        raise ValueError("Enter a valid email address.") from exc


def _validate_member_phone(v: Optional[str]) -> Optional[str]:
    if v is None:
        return None
    cleaned = v.strip()
    if not cleaned:
        return None
    digits = re.sub(r"\D", "", cleaned)
    if len(digits) < 7 or len(digits) > 15:
        raise ValueError("Phone number must contain 7 to 15 digits.")
    return cleaned


def _validate_member_dob(v: Optional[date]) -> Optional[date]:
    if v is None:
        return None
    today = date.today()
    if v > today:
        raise ValueError("Date of birth cannot be in the future.")
    if today.year - v.year - ((today.month, today.day) < (v.month, v.day)) > 120:
        raise ValueError("Enter a valid date of birth.")
    return v


class MemberCreate(BaseModel):
    first_name: str
    last_name: Optional[str] = ""
    email: Optional[str] = None
    phone: Optional[str] = None
    password: Optional[str] = None
    avatar_url: Optional[str] = None
    gender: Optional[str] = None
    date_of_birth: Optional[date] = None
    emergency_contact: Optional[str] = None
    plan_id: Optional[str] = None
    plan_name: Optional[str] = None
    start_date: Optional[date] = None
    trainer_id: Optional[str] = None
    notes: Optional[str] = None
    use_existing_user: Optional[bool] = False
    member_category: Optional[MemberCategory] = None
    # Omitted: hostellers default to fee-exempt, everyone else pays.
    fee_exempt: Optional[bool] = None
    roll_number: Optional[str] = Field(None, max_length=50)
    department: Optional[str] = Field(None, max_length=100)
    academic_year: Optional[str] = Field(None, max_length=20)
    hostel_name: Optional[str] = Field(None, max_length=100)

    @field_validator("first_name")
    @classmethod
    def check_first_name(cls, v: str) -> str:
        res = _validate_member_first_name(v, required=True)
        return res or ""

    @field_validator("email")
    @classmethod
    def check_email(cls, v: Optional[str]) -> Optional[str]:
        return _validate_member_email(v)

    @field_validator("phone")
    @classmethod
    def check_phone(cls, v: Optional[str]) -> Optional[str]:
        return _validate_member_phone(v)

    @field_validator("date_of_birth")
    @classmethod
    def check_dob(cls, v: Optional[date]) -> Optional[date]:
        return _validate_member_dob(v)


class MemberUpdate(BaseModel):
    first_name: Optional[str] = None
    last_name: Optional[str] = None
    email: Optional[str] = None
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    gender: Optional[str] = None
    date_of_birth: Optional[date] = None
    emergency_contact: Optional[str] = None
    status: Optional[MemberStatus] = None
    trainer_id: Optional[str] = None
    notes: Optional[str] = None
    user_id: Optional[str] = None
    member_category: Optional[MemberCategory] = None
    fee_exempt: Optional[bool] = None
    roll_number: Optional[str] = Field(None, max_length=50)
    department: Optional[str] = Field(None, max_length=100)
    academic_year: Optional[str] = Field(None, max_length=20)
    hostel_name: Optional[str] = Field(None, max_length=100)

    @field_validator("first_name")
    @classmethod
    def check_first_name(cls, v: Optional[str]) -> Optional[str]:
        return _validate_member_first_name(v, required=False)

    @field_validator("email")
    @classmethod
    def check_email(cls, v: Optional[str]) -> Optional[str]:
        return _validate_member_email(v)

    @field_validator("phone")
    @classmethod
    def check_phone(cls, v: Optional[str]) -> Optional[str]:
        return _validate_member_phone(v)

    @field_validator("date_of_birth")
    @classmethod
    def check_dob(cls, v: Optional[date]) -> Optional[date]:
        return _validate_member_dob(v)


class PaymentLabel(BaseModel):
    """Paid status shown next to a member's photo (services/payment_status.py)."""
    status: str  # paid | due | expired | no_plan | exempt
    amount_due: float = 0
    overdue: bool = False


class MemberResponse(BaseModel):
    id: str
    workspace_id: str
    user_id: Optional[str] = None
    first_name: str
    last_name: Optional[str] = ""
    email: Optional[str] = None
    phone: Optional[str] = None
    avatar_url: Optional[str] = Field(None, validation_alias=AliasChoices("photo_url", "avatar_url"))
    status: MemberStatus
    repsi_access: str
    joined_date: date
    trainer_id: Optional[str] = None
    gender: Optional[str] = None
    emergency_contact: Optional[str] = None
    plan_name: Optional[str] = None
    membership_end_date: Optional[date] = None
    date_of_birth: Optional[date] = None
    member_category: Optional[str] = None
    fee_exempt: bool = False
    roll_number: Optional[str] = None
    department: Optional[str] = None
    academic_year: Optional[str] = None
    hostel_name: Optional[str] = None
    payment: Optional[PaymentLabel] = None  # only for staff who may see payments

    model_config = ConfigDict(from_attributes=True)


class MemberListResponse(BaseModel):
    items: List[MemberResponse]
    total: int
    page: int
    page_size: int


class CheckContactRequest(BaseModel):
    email: Optional[str] = None
    phone: Optional[str] = None


class CheckContactResponse(BaseModel):
    exists: bool
    user_id: Optional[str] = None
    full_name: Optional[str] = None
    email: Optional[str] = None
    phone: Optional[str] = None



class MemberStatusChangeRequest(BaseModel):
    status: MemberStatus
    reason: Optional[str] = Field(None, max_length=1000)


class MemberNoteCreate(BaseModel):
    body: str = Field(..., min_length=1, max_length=5000)


class MemberNoteResponse(BaseModel):
    id: str
    member_id: str
    author_user_id: Optional[str] = None
    author_name: Optional[str] = None
    body: str
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class MemberHistoryItem(BaseModel):
    id: str
    source: str  # member | membership
    event_type: str
    membership_id: Optional[str] = None
    actor_user_id: Optional[str] = None
    actor_name: Optional[str] = None
    from_status: Optional[str] = None
    to_status: Optional[str] = None
    previous_end_date: Optional[date] = None
    new_end_date: Optional[date] = None
    reason: Optional[str] = None
    details: Optional[Dict[str, Any]] = None
    created_at: datetime


class SelfMembershipItem(BaseModel):
    id: str
    plan_name: Optional[str] = None
    start_date: date
    end_date: date
    status: str
    price_paid: float
    amount_paid: float


class SelfPaymentItem(BaseModel):
    id: str
    amount: float
    currency: str
    method: str
    status: str
    paid_at: datetime
    membership_id: Optional[str] = None


class MemberSelfResponse(BaseModel):
    """Member-facing profile. Never includes staff notes or internal history."""
    id: str
    first_name: str
    last_name: Optional[str] = ""
    email: Optional[str] = None
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    gender: Optional[str] = None
    date_of_birth: Optional[date] = None
    emergency_contact: Optional[str] = None
    status: MemberStatus
    joined_date: date
    memberships: List[SelfMembershipItem] = []
    payments: List[SelfPaymentItem] = []


class MemberSelfUpdate(BaseModel):
    gender: Optional[str] = Field(None, max_length=20)
    date_of_birth: Optional[date] = None
    emergency_contact: Optional[str] = Field(None, max_length=100)
