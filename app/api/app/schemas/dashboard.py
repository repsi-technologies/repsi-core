from datetime import date
from typing import List, Optional
from pydantic import BaseModel


class ChartDataPoint(BaseModel):
    label: str
    value: float


class MemberBreakdown(BaseModel):
    """Active members by who they are. `senior` is 60 or older; `not_set` has no gender on file."""
    total: int = 0
    male: int = 0
    female: int = 0
    other: int = 0
    not_set: int = 0
    senior: int = 0
    personal_training: int = 0
    by_plan: List[ChartDataPoint] = []


class BirthdayPerson(BaseModel):
    member_id: str
    name: str
    phone: Optional[str] = None
    avatar_url: Optional[str] = None


class PlanEnding(BaseModel):
    member_id: str
    name: str
    plan_name: Optional[str] = None
    avatar_url: Optional[str] = None
    end_date: date


class DashboardMetricsResponse(BaseModel):
    active_members: int
    monthly_revenue: float
    today_attendance: int
    expiring_memberships: int
    revenue_growth_pct: float
    attendance_peak_hour: str
    recent_checkins_count: int
    revenue_chart: List[ChartDataPoint]
    attendance_chart: List[ChartDataPoint]
    # Added for the owner dashboard's "needs you" and week-over-week tiles (defaults keep old clients happy).
    pending_join_requests: int = 0
    inside_now: int = 0
    new_members_this_month: int = 0
    checkins_this_week: int = 0
    checkins_last_week: int = 0
    member_breakdown: MemberBreakdown = MemberBreakdown()
    birthdays_today: List[BirthdayPerson] = []
    # Check-ins today, one entry per hour of the day from the first to the last (label = hour, 0 to 23).
    checkins_by_hour: List[ChartDataPoint] = []
    plans_ending: List[PlanEnding] = []  # soonest first, same window as `expiring_memberships`
