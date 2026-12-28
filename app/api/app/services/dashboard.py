import time
import logging
from collections import Counter
from datetime import datetime, date, timedelta, timezone
from sqlalchemy.orm import Session
from sqlalchemy import func
from app.repositories.member import MemberRepository
from app.repositories.attendance import AttendanceRepository
from app.repositories.finance import FinanceRepository
from app.models.finance import Payment, PaymentStatus
from app.models.attendance import Attendance
from app.models.member import Member, MembershipPlan, Membership, MemberStatus
from app.models.trainer import TrainerClient, TrainerClientStatus
from app.models.personal import GymJoinRequest
from app.schemas.dashboard import BirthdayPerson, ChartDataPoint, DashboardMetricsResponse, MemberBreakdown, PlanEnding
from app.services.birthdays import members_with_birthday
from app.services.membership_lifecycle import gym_midnight_utc, to_gym_time, workspace_now, workspace_today

logger = logging.getLogger(__name__)

SENIOR_AGE = 60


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

        now = workspace_now(self.db, self.workspace_id)
        today = now.date()
        this_month_start = today.replace(day=1)
        six_months_start = _shift_month(this_month_start, -5)

        # 2. Batch query for 6-month Revenue Chart (1 single SQL query instead of 6)
        six_months_ago = gym_midnight_utc(now, six_months_start)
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

            d_start = gym_midnight_utc(now, start_m)
            d_end = gym_midnight_utc(now, end_m)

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
        thirty_days_ago = gym_midnight_utc(now, today - timedelta(days=29))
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
            d_start = gym_midnight_utc(now, d)
            d_end = gym_midnight_utc(now, d + timedelta(days=1))

            count_d = sum(
                1 for a in raw_attendance if a.check_in_time and d_start <= a.check_in_time < d_end
            )
            days_labels.append(ChartDataPoint(label=d_name, value=count_d))

        week_ago = gym_midnight_utc(now, today - timedelta(days=6))
        two_weeks_ago = gym_midnight_utc(now, today - timedelta(days=13))
        checkins_this_week = sum(1 for a in raw_attendance if a.check_in_time and a.check_in_time >= week_ago)
        checkins_last_week = sum(
            1 for a in raw_attendance if a.check_in_time and two_weeks_ago <= a.check_in_time < week_ago
        )
        pending_join = (
            self.db.query(func.count(GymJoinRequest.id))
            .filter(GymJoinRequest.workspace_id == self.workspace_id, GymJoinRequest.status == "pending")
            .scalar() or 0
        )
        since = datetime.now(timezone.utc) - timedelta(hours=16)  # visits left open overnight don't count as inside
        inside_now = (
            self.db.query(func.count(Attendance.id))
            .filter(Attendance.workspace_id == self.workspace_id, Attendance.check_out_time.is_(None),
                    Attendance.check_in_time >= since)
            .scalar() or 0
        )
        new_members = (
            self.db.query(func.count(Member.id))
            .filter(Member.workspace_id == self.workspace_id, Member.joined_date >= this_month_start)
            .scalar() or 0
        )

        hour_counts = Counter(to_gym_time(a.check_in_time, now).hour for a in raw_attendance if a.check_in_time)
        peak_hour = _format_hour_window(hour_counts.most_common(1)[0][0]) if hour_counts else "N/A"

        today_start = gym_midnight_utc(now, today)
        today_hours = Counter(
            to_gym_time(a.check_in_time, now).hour for a in raw_attendance if a.check_in_time and a.check_in_time >= today_start
        )
        by_hour = [
            ChartDataPoint(label=str(h), value=today_hours[h]) for h in range(min(today_hours), max(today_hours) + 1)
        ] if today_hours else []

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
            pending_join_requests=int(pending_join),
            inside_now=int(inside_now),
            new_members_this_month=int(new_members),
            checkins_this_week=checkins_this_week,
            checkins_last_week=checkins_last_week,
            member_breakdown=self._member_breakdown(),
            checkins_by_hour=by_hour,
            plans_ending=self._plans_ending(today),
            birthdays_today=[
                BirthdayPerson(member_id=m.id, name=f"{m.first_name} {m.last_name or ''}".strip(),
                               phone=m.phone, avatar_url=m.photo_url)
                for m in members_with_birthday(self.db, self.workspace_id, workspace_today(self.db, self.workspace_id))
            ],
        )

    def _plans_ending(self, today: date, days: int = 7, limit: int = 5) -> list[PlanEnding]:
        """Members whose last paid day is within the week. Someone who already renewed isn't one of them."""
        until = today + timedelta(days=days)
        renewed = self.db.query(Membership.member_id).filter(
            Membership.workspace_id == self.workspace_id, Membership.status == MemberStatus.ACTIVE, Membership.end_date > until)
        rows = (
            self.db.query(Member, MembershipPlan.name, Membership.end_date)
            .join(Membership, Membership.member_id == Member.id)
            .outerjoin(MembershipPlan, Membership.plan_id == MembershipPlan.id)
            .filter(Member.workspace_id == self.workspace_id, Membership.workspace_id == self.workspace_id,
                    Membership.status == MemberStatus.ACTIVE, Membership.end_date >= today,
                    Membership.end_date <= until, Member.id.notin_(renewed))
            .order_by(Membership.end_date, Member.first_name)
            .limit(limit * 3)
            .all()
        )
        seen: dict[str, PlanEnding] = {}
        for m, plan_name, end in rows:
            seen.setdefault(m.id, PlanEnding(
                member_id=m.id, name=f"{m.first_name} {m.last_name or ''}".strip(), plan_name=plan_name,
                avatar_url=m.photo_url, end_date=end))
        return list(seen.values())[:limit]

    def _member_breakdown(self) -> MemberBreakdown:
        today = workspace_today(self.db, self.workspace_id)
        rows = self.db.query(Member.id, Member.gender, Member.date_of_birth, Member.trainer_id).filter(
            Member.workspace_id == self.workspace_id, Member.status == MemberStatus.ACTIVE).all()
        coached = {cid for (cid,) in self.db.query(TrainerClient.client_id).filter(
            TrainerClient.workspace_id == self.workspace_id, TrainerClient.status == TrainerClientStatus.ACTIVE)}
        out = MemberBreakdown(total=len(rows))
        for member_id, gender, born, trainer_id in rows:
            g = (gender or "").strip().lower()
            if g in ("male", "m"):
                out.male += 1
            elif g in ("female", "f"):
                out.female += 1
            elif g:
                out.other += 1
            else:
                out.not_set += 1
            if born and today.year - born.year - ((today.month, today.day) < (born.month, born.day)) >= SENIOR_AGE:
                out.senior += 1
            if trainer_id or member_id in coached:
                out.personal_training += 1
        plans = (
            self.db.query(MembershipPlan.name, func.count(func.distinct(Membership.member_id)))
            .join(Membership, Membership.plan_id == MembershipPlan.id)
            .filter(Membership.workspace_id == self.workspace_id, Membership.status == MemberStatus.ACTIVE,
                    Membership.start_date <= today, Membership.end_date >= today)
            .group_by(MembershipPlan.id, MembershipPlan.name)
            .order_by(func.count(func.distinct(Membership.member_id)).desc(), MembershipPlan.name)
            .all()
        )
        out.by_plan = [ChartDataPoint(label=name, value=n) for name, n in plans]
        return out
