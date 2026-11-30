import time
import logging
from collections import Counter
from datetime import datetime, date, timedelta
from sqlalchemy.orm import Session
from sqlalchemy import func
from app.repositories.member import MemberRepository
from app.repositories.attendance import AttendanceRepository
from app.repositories.finance import FinanceRepository
from app.models.finance import Payment, PaymentStatus
from app.models.attendance import Attendance
from app.schemas.dashboard import DashboardMetricsResponse, ChartDataPoint

logger = logging.getLogger(__name__)


def _shift_month(first_of_month: date, delta_months: int) -> date:
    """Shift a first-of-month date by `delta_months` calendar months."""
    idx = (first_of_month.year * 12 + (first_of_month.month - 1)) + delta_months
    year, month_zero = divmod(idx, 12)
    return date(year, month_zero + 1, 1)


def _format_hour_window(hour: int) -> str:
    start = datetime(2000, 1, 1, hour).strftime("%I:%M %p").lstrip("0")
    end = datetime(2000, 1, 1, (hour + 1) % 24).strftime("%I:%M %p").lstrip("0")
    return f"{start} – {end}"


class DashboardService:
    def __init__(self, db: Session, workspace_id: str):
        self.db = db
        self.workspace_id = workspace_id
        self.member_repo = MemberRepository(db, workspace_id)
        self.attendance_repo = AttendanceRepository(db, workspace_id)
        self.finance_repo = FinanceRepository(db, workspace_id)

    def get_owner_metrics(self) -> DashboardMetricsResponse:
        t_start = time.perf_counter()

        # 1. Summary card metrics (Fast tenant-scoped COUNT/SUM queries)
        active_count = self.member_repo.count_active()
        today_attendance = self.attendance_repo.count_today()
        expiring = self.member_repo.count_expiring()
        monthly_rev = self.finance_repo.get_monthly_revenue()

        today = date.today()
        this_month_start = today.replace(day=1)
        six_months_start = _shift_month(this_month_start, -5)

        # 2. Batch query for 6-month Revenue Chart (1 single SQL query instead of 6)
        six_months_ago = datetime.combine(six_months_start, datetime.min.time())
        raw_payments = (
            self.db.query(Payment.paid_at, Payment.amount)
            .filter(
                Payment.workspace_id == self.workspace_id,
                Payment.status == PaymentStatus.SUCCESS,
                Payment.paid_at >= six_months_ago,
            )
            .all()
        )

        # Bucket payments by calendar month in memory
        months_labels = []
        month_totals: list[float] = []
        for i in range(5, -1, -1):
            start_m = _shift_month(this_month_start, -i)
            month_name = start_m.strftime("%b")
            end_m = _shift_month(start_m, 1)

            d_start = datetime.combine(start_m, datetime.min.time())
            d_end = datetime.combine(end_m, datetime.min.time())

            total_m = sum(
                p.amount for p in raw_payments if p.paid_at and d_start <= p.paid_at < d_end
            )
            val = float(total_m)
            month_totals.append(val)
            months_labels.append(ChartDataPoint(label=month_name, value=val))

        prev_month_rev = month_totals[-2] if len(month_totals) >= 2 else 0.0
        if prev_month_rev > 0:
            revenue_growth_pct = round(((monthly_rev - prev_month_rev) / prev_month_rev) * 100.0, 1)
        else:
            revenue_growth_pct = 0.0

        # 3. Batch query for 30-day Attendance (covers 7-day chart + real peak hour)
        thirty_days_ago = datetime.combine(today - timedelta(days=29), datetime.min.time())
        raw_attendance = (
            self.db.query(Attendance.check_in_time)
            .filter(
                Attendance.workspace_id == self.workspace_id,
                Attendance.check_in_time >= thirty_days_ago,
            )
            .all()
        )

        days_labels = []
        for i in range(6, -1, -1):
            d = today - timedelta(days=i)
            d_name = d.strftime("%a")
            d_start = datetime.combine(d, datetime.min.time())
            d_end = datetime.combine(d + timedelta(days=1), datetime.min.time())

            count_d = sum(
                1 for a in raw_attendance if a.check_in_time and d_start <= a.check_in_time < d_end
            )
            days_labels.append(ChartDataPoint(label=d_name, value=count_d))

        hour_counts = Counter(a.check_in_time.hour for a in raw_attendance if a.check_in_time)
        peak_hour = _format_hour_window(hour_counts.most_common(1)[0][0]) if hour_counts else "N/A"

        t_end = time.perf_counter()
        elapsed_ms = round((t_end - t_start) * 1000, 2)
        logger.info(f"⚡ [DashboardService] owner metrics compiled in {elapsed_ms}ms for workspace '{self.workspace_id}'")

        return DashboardMetricsResponse(
            active_members=active_count,
            monthly_revenue=monthly_rev,
            today_attendance=today_attendance,
            expiring_memberships=expiring,
            revenue_growth_pct=revenue_growth_pct,
            attendance_peak_hour=peak_hour,
            recent_checkins_count=today_attendance,
            revenue_chart=months_labels,
            attendance_chart=days_labels,
        )
