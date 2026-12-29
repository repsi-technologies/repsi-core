import logging
from datetime import datetime, timedelta, timezone
from typing import Any, Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlalchemy import case, func
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.database import get_db
from app.core.permissions import require_permission
from app.middleware.entitlements import require_feature
from app.middleware.tenant import TenantContext, get_current_tenant, require_roles
from app.models.ai import BILLABLE_STATUSES, AiUsageLog
from app.models.user import Workspace
from app.services import ai_age, ai_connection, ai_core, ai_features, ai_reports
from app.services.billing import BillingService
from app.services.superadmin_rbac import AdminContext, require

router = APIRouter(prefix="/ai", tags=["AI"])
logger = logging.getLogger(__name__)
ANALYTICS_ROLES = ("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")


def ai_context(tenant: TenantContext, db: Session) -> ai_core.AiContext:
    if tenant.workspace_id == "platform":
        raise HTTPException(status_code=400, detail="Open a gym workspace to use platform AI.")
    if not tenant.workspace_id:
        return ai_core.AiContext(workspace_id=None, user_id=tenant.user_id, role=tenant.role, plan_code="independent")
    plan_code = BillingService.entitlement_snapshot(db, tenant.workspace_id)["plan_code"]
    return ai_core.AiContext(workspace_id=tenant.workspace_id, user_id=tenant.user_id, role=tenant.role, plan_code=plan_code)


def _require_ai_if_workspace(feature_key: str, tenant: TenantContext, db: Session) -> None:
    if tenant.workspace_id:
        require_feature(feature_key)(tenant, db)


class AssistantRequest(BaseModel):
    question: str = Field(min_length=2, max_length=500)


class WorkoutRequest(BaseModel):
    answers: dict[str, Any]
    use_ai: bool = False


class DietRequest(BaseModel):
    answers: dict[str, Any]
    use_ai: bool = False


class CoachAskRequest(BaseModel):
    mode: Literal["general", "substitution", "progress_summary"] = "general"
    question: Optional[str] = Field(default=None, max_length=500)
    exercise_name: Optional[str] = Field(default=None, max_length=120)
    equipment: Optional[list[str]] = Field(default=None, max_length=20)
    days: int = Field(default=30, ge=7, le=180)


@router.get("/status")
def ai_status(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """What the caller can use today: configuration, plan features and remaining Gemini calls."""
    ctx = ai_context(tenant, db)
    own = ai_connection.describe(ai_connection.active_connection(db, tenant.user_id))
    if not tenant.workspace_id:
        return {
            **ai_core.quota_status(db, ctx),
            "age_status": ai_age.age_status(db, tenant.user_id),
            "own_connection": own,
            "features": {"ai_assistant": True, "ai_insights": False, "ai_workouts": True},
        }
    features = BillingService.entitlement_snapshot(db, tenant.workspace_id)["features"]
    return {
        **ai_core.quota_status(db, ctx),
        "age_status": ai_age.age_status(db, tenant.user_id),
        "own_connection": own,
        "features": {k: bool(features.get(k)) for k in ("ai_assistant", "ai_insights", "ai_workouts")},
    }


class BirthMonth(BaseModel):
    year: int = Field(ge=1900, le=2200)
    month: int = Field(ge=1, le=12)


@router.get("/age")
def get_age_status(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    return {"age_status": ai_age.age_status(db, tenant.user_id)}


@router.put("/age")
def save_birth_month(data: BirthMonth, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """The caller's own birth month, kept once. AI is for adults; see services/ai_age.py."""
    return {"age_status": ai_age.save_birth_month(db, tenant.user_id, data.year, data.month)}


@router.post("/assistant")
def ask_assistant(data: AssistantRequest, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """In-app help and support: knowledge base first, Gemini only for unclear questions."""
    _require_ai_if_workspace("ai_assistant", tenant, db)
    return ai_features.assistant(db, ai_context(tenant, db), data.question)


@router.get("/insights", dependencies=[Depends(require_feature("ai_insights"))])
def business_insights(tenant: TenantContext = Depends(require_roles(*ANALYTICS_ROLES)), db: Session = Depends(get_db)):
    return ai_features.insights(db, ai_context(tenant, db))


@router.get("/reports/{report_type}/summary", dependencies=[Depends(require_feature("ai_insights"))])
def report_summary(
    report_type: Literal["overview", "revenue", "attendance", "memberships"],
    tenant: TenantContext = Depends(require_roles(*ANALYTICS_ROLES)),
    db: Session = Depends(get_db),
):
    return ai_features.report_summary(db, ai_context(tenant, db), report_type)


@router.get("/reminders")
def reminder_suggestions(tenant: TenantContext = Depends(require_permission("payments.view")), db: Session = Depends(get_db)):
    """Rule-based follow-up suggestions (dues, renewals, freezes, inactivity). No model calls."""
    return ai_features.smart_reminders(db, tenant.workspace_id)


@router.get("/workout/questions")
def workout_questions(tenant: TenantContext = Depends(get_current_tenant)):
    return {"questions": ai_features.QUESTIONS, "disclaimer": ai_features.DISCLAIMER}


@router.post("/workout/suggest")
def workout_suggest(data: WorkoutRequest, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """A rule-based plan instantly; `use_ai=true` asks Gemini to personalise it (counts toward the daily quota)."""
    if data.use_ai:
        _require_ai_if_workspace("ai_workouts", tenant, db)
    return ai_features.workout_suggestion(db, ai_context(tenant, db), data.answers, data.use_ai)


@router.get("/diet/questions")
def diet_questions(tenant: TenantContext = Depends(get_current_tenant)):
    return {"questions": ai_features.DIET_QUESTIONS, "disclaimer": ai_features.DISCLAIMER}


@router.post("/diet/suggest")
def diet_suggest(data: DietRequest, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """A rule-based meal plan instantly (shaped to save as a diet plan); `use_ai=true` personalises it.

    The calculated plan is available on every plan; only AI personalisation needs the AI feature."""
    if data.use_ai:
        _require_ai_if_workspace("ai_workouts", tenant, db)
    return ai_features.diet_suggestion(db, ai_context(tenant, db), data.answers, data.use_ai)


@router.post("/coach/ask")
def ask_coach(data: CoachAskRequest, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """Context-aware fitness AI coach for Q&A, exercise substitutions, and progress summaries."""
    _require_ai_if_workspace("ai_workouts", tenant, db)
    return ai_features.coach_ask(
        db,
        ai_context(tenant, db),
        mode=data.mode,
        question=data.question,
        exercise_name=data.exercise_name,
        equipment=data.equipment,
        days=data.days,
    )


class FoodPhotoRequest(BaseModel):
    # Base64 of a JPEG/PNG/WebP photo; the app downsizes to ~1024 px first (about 150-400 KB).
    image_base64: str = Field(min_length=100, max_length=6_000_000)
    mime_type: Literal["image/jpeg", "image/png", "image/webp"] = "image/jpeg"


@router.post("/food-photo")
def recognise_food_photo(data: FoodPhotoRequest, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """Snap a meal: dishes, estimated grams and macros, matched to the food catalog. Photo isn't stored."""
    import base64
    import binascii

    try:
        base64.b64decode(data.image_base64[:4096] + "=" * (-len(data.image_base64[:4096]) % 4), validate=True)
    except (binascii.Error, ValueError) as exc:
        raise HTTPException(status_code=400, detail="That photo couldn't be read.") from exc
    return ai_features.food_photo(db, ai_context(tenant, db), data.image_base64, data.mime_type)


# ─── Connect your own AI (bring your own key) ───────────────────────────


class AiConnectionIn(BaseModel):
    provider: Literal["gemini", "openai_compatible"] = "gemini"
    model: str = Field(min_length=2, max_length=120)
    # Omit to keep the saved key (e.g. when only switching the model).
    api_key: Optional[str] = Field(default=None, min_length=8, max_length=400)
    base_url: Optional[str] = Field(default=None, max_length=300)
    is_enabled: bool = True


@router.get("/connection")
def get_ai_connection(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """The caller's own AI provider, if any. The key itself is never returned."""
    return ai_connection.describe(ai_connection.get_connection(db, tenant.user_id))


@router.put("/connection")
def save_ai_connection(data: AiConnectionIn, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    ai_age.require_adult(db, tenant.user_id)
    row = ai_connection.save_connection(
        db, tenant.user_id, provider=data.provider, model=data.model, api_key=data.api_key,
        base_url=data.base_url, is_enabled=data.is_enabled,
    )
    return ai_connection.describe(row)


@router.post("/connection/test")
def test_ai_connection(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    ai_age.require_adult(db, tenant.user_id)
    row = ai_connection.get_connection(db, tenant.user_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Connect an AI provider first.")
    return ai_connection.test_connection(db, row)


@router.delete("/connection")
def delete_ai_connection(tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    ai_connection.delete_connection(db, tenant.user_id)
    return {"connected": False}


# ─── Reporting an AI answer ─────────────────────────────────────────────


class AnswerReportCreate(BaseModel):
    feature: Literal["coach", "workout", "diet", "meal_photo", "insights", "report_summary"]
    reason: Literal["wrong", "unsafe", "offensive", "other"]
    answer: str = Field(min_length=1, max_length=6000)
    details: Optional[str] = Field(default=None, max_length=1000)


class AnswerReportUpdate(BaseModel):
    status: Literal["open", "reviewed"]
    note: Optional[str] = Field(default=None, max_length=1000)


@router.post("/answer-reports", status_code=status.HTTP_201_CREATED)
def report_ai_answer(data: AnswerReportCreate, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """Anyone who can see an AI answer can report it, on every plan and in personal mode."""
    ai_reports.file_report(db, tenant, feature=data.feature, reason=data.reason, answer=data.answer, details=data.details)
    return {"received": True}


@router.get("/admin/answer-reports")
def list_answer_reports(
    status_filter: Optional[Literal["open", "reviewed"]] = Query(default=None, alias="status"),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    admin: AdminContext = Depends(require("support.read")),
    db: Session = Depends(get_db),
):
    return ai_reports.list_reports(db, status_filter, limit, offset)


@router.patch("/admin/answer-reports/{report_id}")
def update_answer_report(report_id: str, data: AnswerReportUpdate, admin: AdminContext = Depends(require("support.write")),
                         db: Session = Depends(get_db)):
    return ai_reports.review_report(db, report_id, admin.id, data.status, data.note)


# ─── Super admin: usage and cost visibility ─────────────────────────────


@router.get("/admin/usage")
def platform_ai_usage(
    days: int = 30,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    from app.api.v1.superadmin import check_superadmin

    check_superadmin(tenant, db)
    days = max(1, min(days, 90))
    since = (datetime.now(timezone.utc) - timedelta(days=days)).replace(tzinfo=None)
    today = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0, tzinfo=None)
    billable = case((AiUsageLog.status.in_(BILLABLE_STATUSES), 1), else_=0)

    def summary(start):
        row = db.query(
            func.count(AiUsageLog.id), func.coalesce(func.sum(billable), 0),
            func.coalesce(func.sum(AiUsageLog.input_tokens), 0), func.coalesce(func.sum(AiUsageLog.output_tokens), 0),
        ).filter(AiUsageLog.created_at >= start).one()
        return {"requests": row[0], "model_calls": int(row[1]), "input_tokens": int(row[2]), "output_tokens": int(row[3]),
                "free_answers": row[0] - int(row[1]), "cost_inr": ai_core.estimate_cost_inr(int(row[2]), int(row[3]))}

    by_feature = [
        {"feature": f, "status": s, "count": c}
        for f, s, c in db.query(AiUsageLog.feature, AiUsageLog.status, func.count(AiUsageLog.id))
        .filter(AiUsageLog.created_at >= since).group_by(AiUsageLog.feature, AiUsageLog.status).all()
    ]
    shared = AiUsageLog.status.in_(BILLABLE_STATUSES)  # REPSI's own key; a person's own key costs REPSI nothing
    feature_cost = sorted((
        {"feature": f, "model_calls": int(n), "input_tokens": int(i), "output_tokens": int(o),
         "cost_inr": ai_core.estimate_cost_inr(int(i), int(o))}
        for f, n, i, o in db.query(
            AiUsageLog.feature, func.count(AiUsageLog.id),
            func.coalesce(func.sum(AiUsageLog.input_tokens), 0), func.coalesce(func.sum(AiUsageLog.output_tokens), 0),
        ).filter(AiUsageLog.created_at >= since, shared).group_by(AiUsageLog.feature).all()
    ), key=lambda r: -r["cost_inr"])
    failed = db.query(func.count(AiUsageLog.id)).filter(
        AiUsageLog.created_at >= since, AiUsageLog.status.in_(("error", "invalid_output", "blocked", "own_error"))).scalar() or 0
    by_mode = {
        ("independent" if independent else "gym"): {"requests": int(r), "model_calls": int(n or 0)}
        for independent, r, n in db.query(
            AiUsageLog.workspace_id.is_(None), func.count(AiUsageLog.id), func.sum(billable),
        ).filter(AiUsageLog.created_at >= since).group_by(AiUsageLog.workspace_id.is_(None)).all()
    }
    active_users = db.query(func.count(func.distinct(AiUsageLog.user_id))).filter(
        AiUsageLog.created_at >= since, AiUsageLog.user_id.isnot(None)).scalar() or 0
    month_spend = ai_core.month_spend_inr(db)
    top = (
        db.query(AiUsageLog.workspace_id, func.sum(billable).label("calls"), func.count(AiUsageLog.id))
        .filter(AiUsageLog.created_at >= since, AiUsageLog.workspace_id.isnot(None))
        .group_by(AiUsageLog.workspace_id).order_by(func.sum(billable).desc()).limit(10).all()
    )
    names = dict(db.query(Workspace.id, Workspace.name).filter(Workspace.id.in_([t[0] for t in top] or ["-"])).all())
    return {
        "config": {
            "configured": ai_core.ai_configured(), "model": settings.GEMINI_MODEL,
            "fallback_providers": [p.name for p in ai_core.platform_providers()],
            "fallback_model": settings.GEMINI_FALLBACK_MODEL, "global_daily_calls": settings.AI_GLOBAL_DAILY_CALLS,
            "global_calls_per_minute": settings.AI_GLOBAL_CALLS_PER_MINUTE,
            "member_daily_calls": settings.AI_MEMBER_DAILY_CALLS, "staff_daily_calls": settings.AI_STAFF_DAILY_CALLS,
            "plan_daily_calls": ai_core.PLAN_DAILY_AI_CALLS,
            "free_monthly_credits": ai_core.credit_limits(db),
            "credit_labels": ai_core.CREDIT_LABELS,
            "monthly_budget_inr": ai_core.monthly_budget_inr(db),
            "pricing": {"input_usd_per_million": settings.AI_INPUT_USD_PER_MILLION,
                        "output_usd_per_million": settings.AI_OUTPUT_USD_PER_MILLION, "usd_to_inr": settings.AI_USD_TO_INR},
        },
        "today": summary(today),
        "period": {"days": days, **summary(since)},
        "month": {"spend_inr": month_spend, "budget_inr": ai_core.monthly_budget_inr(db)},
        "active_users": int(active_users),
        "cost_per_active_user_inr": round(summary(since)["cost_inr"] / active_users, 2) if active_users else 0.0,
        "failed_requests": int(failed),
        "by_mode": by_mode,
        "feature_cost": feature_cost,
        "by_feature": by_feature,
        "top_workspaces": [{"workspace_id": w, "name": names.get(w, w), "model_calls": int(c or 0), "requests": r} for w, c, r in top],
    }


class AiLimitsUpdate(BaseModel):
    # Only the keys sent change; credits per person per month by group (workout, meal_plan, chat, ...).
    free_monthly_credits: Optional[dict[str, int]] = None
    monthly_budget_inr: Optional[float] = Field(default=None, ge=0, le=10_000_000)


@router.put("/admin/limits")
def set_ai_limits(data: AiLimitsUpdate, tenant: TenantContext = Depends(get_current_tenant), db: Session = Depends(get_db)):
    """Super admin: free monthly AI credits per feature and REPSI's monthly AI spend cap."""
    from app.api.v1.superadmin import check_superadmin

    admin = check_superadmin(tenant, db)
    if data.free_monthly_credits is not None:
        known = set(settings.AI_FREE_MONTHLY_CREDITS)
        bad = [k for k, v in data.free_monthly_credits.items() if k not in known or not 0 <= v <= 10_000]
        if bad:
            raise HTTPException(status_code=422, detail=f"Unknown credit or out-of-range value: {', '.join(bad)}")
        ai_core.save_setting(db, "free_monthly_credits", {**ai_core.credit_limits(db), **data.free_monthly_credits})
    if data.monthly_budget_inr is not None:
        ai_core.save_setting(db, "monthly_budget_inr", data.monthly_budget_inr)
    logger.info("AI limits changed by %s: %s", admin.id, data.model_dump(exclude_none=True))
    return {"free_monthly_credits": ai_core.credit_limits(db), "monthly_budget_inr": ai_core.monthly_budget_inr(db)}


class AiBudgetUpdate(BaseModel):
    daily_calls: Optional[int] = Field(default=None, ge=0, le=100_000)  # null = back to the plan default


@router.put("/admin/workspaces/{workspace_id}/budget")
def set_workspace_ai_budget(
    workspace_id: str,
    data: AiBudgetUpdate,
    tenant: TenantContext = Depends(get_current_tenant),
    db: Session = Depends(get_db),
):
    """Super admin: cap (or raise) one gym's daily AI model calls; 0 turns model calls off for that gym."""
    from app.api.v1.superadmin import check_superadmin
    from app.core.audit import record_audit
    admin = check_superadmin(tenant, db)
    if db.get(Workspace, workspace_id) is None:
        raise HTTPException(status_code=404, detail="Workspace not found.")
    sub = BillingService.get_or_create_workspace_subscription(db, workspace_id)
    previous = sub.custom_ai_daily_calls
    sub.custom_ai_daily_calls = data.daily_calls
    record_audit(db, workspace_id, admin.id, "ai_budget_changed", resource_type="workspace", resource_id=workspace_id,
                 details={"previous": previous, "daily_calls": data.daily_calls})
    db.commit()
    plan_code = BillingService.entitlement_snapshot(db, workspace_id)["plan_code"]
    return {"workspace_id": workspace_id, "daily_calls": data.daily_calls,
            "effective_limit": ai_core.workspace_daily_limit(plan_code, data.daily_calls)}
