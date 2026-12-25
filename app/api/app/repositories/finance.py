from datetime import datetime, date
from sqlalchemy.orm import Session
from sqlalchemy import func
from app.models.finance import Payment, Expense, PaymentStatus
from app.repositories.base import BaseTenantRepository


class FinanceRepository:
    def __init__(self, db: Session, workspace_id: str):
        self.db = db
        self.workspace_id = workspace_id

    def get_monthly_revenue(self) -> float:
        from app.services.membership_lifecycle import gym_midnight_utc, workspace_now  # avoids an import cycle
        now = workspace_now(self.db, self.workspace_id)
        month_start = gym_midnight_utc(now, now.date().replace(day=1))
        res = (
            self.db.query(func.sum(Payment.amount))
            .filter(
                Payment.workspace_id == self.workspace_id,
                Payment.status == PaymentStatus.SUCCESS,
                Payment.paid_at >= month_start
            )
            .scalar()
        )
        return float(res) if res is not None else 0.0

    def get_monthly_expenses(self) -> float:
        from app.services.membership_lifecycle import workspace_today  # avoids an import cycle
        first_day_this_month = workspace_today(self.db, self.workspace_id).replace(day=1)
        res = (
            self.db.query(func.sum(Expense.amount))
            .filter(
                Expense.workspace_id == self.workspace_id,
                Expense.expense_date >= first_day_this_month
            )
            .scalar()
        )
        return float(res) if res is not None else 0.0
