from typing import List
from pydantic import BaseModel


class ChartDataPoint(BaseModel):
    label: str
    value: float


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
