"""
Which tools a workspace may open. One place answers it, for three separate reasons a tool can be off:

- the workspace is a solo trainer's coaching space and the tool only makes sense in a gym,
- a super admin turned the tool off for this workspace (GymFeatureBlock, with a reason),
- a super admin is releasing the tool gradually (a feature switch whose key is the tool's key) and this
  workspace isn't in the release yet.

`enforce` runs inside `get_current_tenant`, so it covers reading as well as writing on every route of the
tool, whatever the plan says. `is_off` is for code that isn't behind a signed-in request (the public
website, the check-in tablet) and for the plan checks in app/middleware/entitlements.py.
"""
from __future__ import annotations

import re
from typing import Optional

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.core.config import settings

GYM = "gym"
COACHING = "coaching"
SUPPORT_EMAIL = "contact@repsi.app"

# key -> (name shown to people, route patterns below the API prefix)
TOOLS: dict[str, tuple[str, tuple[str, ...]]] = {
    "payments": ("Member payments", (r"^/payments(/|$)",)),
    "attendance": ("Attendance", (r"^/attendance(?!/(kiosks|biometric))(/|$)",)),
    "kiosk": ("Check-in tablet", (r"^/attendance/kiosks(/|$)",)),
    "turnstile": ("Turnstiles and biometric devices", (r"^/attendance/biometric(/|$)",)),
    "staff_attendance": ("Staff attendance", (r"^/staff-attendance(/|$)",)),
    # Everyone may read their own permissions; the app asks for them on every start.
    "team": ("Staff accounts", (r"^/team(?!/me/permissions)(/|$)",)),
    "branches": ("Branches", (r"^/branches(/|$)",)),
    "machines": ("Machines", (r"^/machines(/|$)",)),
    "member_sections": ("Member sections", (r"^/member-sections(/|$)",)),
    "classes": ("Classes and batches", (r"^/classes(/|$)",)),
    "sessions": ("Training sessions", (r"^/appointments(/|$)", r"^/trainer/sessions(/|$)")),
    "workouts": ("Workout plans", (r"^/workouts(/|$)", r"^/fitness/(programs|templates|assignments)(/|$)")),
    "diet_plans": ("Diet plans", (r"^/nutrition/(plans|assignments|members)(/|$)",)),
    "messages": ("Messages", (r"^/chat(/|$)",)),
    "broadcasts": ("Broadcast messages", (r"^/broadcasts(/|$)",)),
    "crm": ("CRM and leads", (r"^/crm(/|$)",)),
    "website": ("Website builder", (r"^/websites/my-website(/|$)",)),
    "offers": ("Offers", (r"^/offers(/|$)",)),
    "events": ("Events", (r"^/events(/|$)",)),
    "expenses": ("Expenses and profit", (r"^/expenses(/|$)",)),
    "reports": ("Reports", (r"^/reports(/|$)",)),
    "ai": ("AI tools", (r"^/ai(/|$)",)),
    "shop": ("Shop", (r"^/shop(?!/admin)(/|$)",)),
}
_COMPILED = [(key, re.compile(p)) for key, (_, patterns) in TOOLS.items() for p in patterns]

# A solo trainer has no staff, branches, machines or doors to manage.
GYM_ONLY = frozenset({"kiosk", "turnstile", "staff_attendance", "team", "branches", "machines", "member_sections"})
# Adding or removing trainers is gym-only too, but reading the trainer list isn't.
_TRAINER_WRITES = re.compile(r"^/trainers(/?|/(?!me(/|$))[^/]+)$")

# Plan features (app/core/saas_catalog.py) that are the same thing as a tool here.
FEATURE_TOOLS = {
    "sales_crm": "crm", "gym_website": "website", "expense_tracking": "expenses", "member_broadcasts": "broadcasts",
    "classes": "classes", "diet_plans": "diet_plans", "structured_workouts": "workouts", "basic_workouts": "workouts",
    "ai_assistant": "ai", "ai_workouts": "ai", "ai_insights": "ai", "qr_attendance": "attendance",
    "payment_records": "payments", "advanced_analytics": "reports", "growth_analytics": "reports",
}


def label(tool: str) -> str:
    return TOOLS[tool][0]


def tool_for_path(path: str) -> Optional[str]:
    prefix = settings.API_V1_STR.rstrip("/")
    if prefix and path.startswith(prefix):
        path = path[len(prefix):]
    return next((key for key, pattern in _COMPILED if pattern.match(path)), None)


def active_blocks(db: Session, workspace_id: str) -> dict:
    """{tool: GymFeatureBlock} of the tools a super admin has turned off."""
    from app.models.platform_admin import GymFeatureBlock

    rows = db.query(GymFeatureBlock).filter(
        GymFeatureBlock.workspace_id == workspace_id, GymFeatureBlock.lifted_at.is_(None)).all()
    return {r.tool: r for r in rows if r.tool in TOOLS}


def _held_back(db: Session, workspace_id: str, tools: Optional[list[str]] = None) -> set[str]:
    """Tools with a feature switch that isn't on for this workspace yet."""
    from app.api.v1.superadmin_platform import evaluate_flag
    from app.models.platform_admin import PlatformFeatureFlag, PlatformFeatureOverride

    flags = db.query(PlatformFeatureFlag).filter(PlatformFeatureFlag.key.in_(tools or list(TOOLS))).all()
    if not flags:
        return set()
    overrides: dict = {}
    for o in db.query(PlatformFeatureOverride).filter(
            PlatformFeatureOverride.flag_id.in_([f.id for f in flags]),
            PlatformFeatureOverride.subject_type == "workspace", PlatformFeatureOverride.subject_id == workspace_id):
        overrides.setdefault(o.flag_id, {})[("workspace", workspace_id)] = o.enabled
    # The whole gym gets a tool together, so the person signed in plays no part here.
    return {f.key for f in flags if not evaluate_flag(f, overrides.get(f.id, {}), "", workspace_id, False)}


def tools_off(db: Session, ws, role: Optional[str]) -> list[dict]:
    """What the app should hide or mark as off. Only the people running the workspace see the reason."""
    out = {}
    if (ws.kind or GYM) == COACHING:
        out.update({t: {"key": t, "label": label(t), "why": "gym_only", "reason": None} for t in GYM_ONLY})
    out.update({t: {"key": t, "label": label(t), "why": "not_released", "reason": None} for t in _held_back(db, ws.id)})
    manages = role in ("OWNER", "ADMIN", "MANAGER", "SUPER_ADMIN")
    for t, block in active_blocks(db, ws.id).items():
        out[t] = {"key": t, "label": label(t), "why": "blocked", "reason": block.reason if manages else None}
    return [out[t] for t in TOOLS if t in out]


def refusal(db: Session, ws, tool: str, role: Optional[str] = None) -> Optional[dict]:
    """The 403 body when `tool` is off for this workspace, else None."""
    name = label(tool)
    if tool in GYM_ONLY and (ws.kind or GYM) == COACHING:
        return {"error_code": "GYM_ONLY_TOOL", "tool": tool, "message": f"{name} is only available to gyms."}
    block = active_blocks(db, ws.id).get(tool)
    if block is not None:
        if role in ("OWNER", "ADMIN", "MANAGER"):
            message = (f"{name}: turned off by Repsi. {block.reason.rstrip('.')}. "
                       f"Write to {SUPPORT_EMAIL} if you have a question.")
        else:
            message = f"{name} isn't available right now. Please ask {ws.name}."
        return {"error_code": "TOOL_TURNED_OFF", "tool": tool, "message": message}
    if tool in _held_back(db, ws.id, [tool]):
        return {"error_code": "TOOL_NOT_RELEASED", "tool": tool, "message": f"{name} isn't available for your account yet."}
    return None


def is_off(db: Session, workspace_id: Optional[str], tool: str) -> bool:
    from app.models.user import Workspace

    ws = db.get(Workspace, workspace_id) if workspace_id else None
    return ws is not None and refusal(db, ws, tool) is not None


def enforce(db: Session, ws, request, role: str) -> None:
    """Refuse a signed-in request to a tool that is off for this workspace."""
    if ws is None or request is None:
        return
    path = request.url.path
    tool = tool_for_path(path)
    detail = refusal(db, ws, tool, role) if tool else None
    if detail is None and (ws.kind or GYM) == COACHING and request.method in ("POST", "DELETE"):
        rel = path[len(settings.API_V1_STR.rstrip("/")):] if path.startswith(settings.API_V1_STR) else path
        if _TRAINER_WRITES.match(rel):
            detail = {"error_code": "GYM_ONLY_TOOL", "tool": "trainers",
                      "message": "A coaching space has one trainer: you."}
    if detail is not None:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail=detail)


def require_gym(ws) -> None:
    """For staff and trainer invitations, which share routes with inviting clients."""
    if ws is not None and (ws.kind or GYM) == COACHING:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail={
            "error_code": "GYM_ONLY_TOOL", "tool": "team", "message": "A coaching space has one trainer: you."})
