"""The "six-pack" goal: is the plan working, what to change, and a week that fits runs and lifts.

Everything is the user's own (`user_id`). Progress photos are private files: they are only ever
streamed back to their owner, are never sent to an AI provider, and are erased with the account.
"""
from __future__ import annotations

import itertools
import json
import logging
import uuid
from datetime import date, timedelta
from functools import lru_cache
from typing import Any, Optional

from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.core.images import validate_image
from app.core.storage import StorageNotConfigured, get_storage
from app.middleware.request_context import user_today
from app.models.personal import (
    PersonalActivitySession,
    PersonalFitnessProfile,
    PersonalFoodLog,
    PersonalMeasurement,
    PersonalPhysiqueGoal,
    PersonalProgressPhoto,
)
from app.schemas.physique import PhysiqueGoalIn, WeekPlanIn
from app.services.personal import PROTEIN_FOCUSED_GOALS, PersonalFitnessService, _utcnow_naive, compute_bmi

logger = logging.getLogger(__name__)

WEIGHT_METRICS = ("weight", "body_weight", "weight_kg")
WAIST_METRICS = ("waist", "waist_cm")
RUN_TYPES = ("running", "jogging")
LIFT_TYPES = ("strength",)
LEG_LIFTS = ("legs", "lower", "full")
HARD_RUNS = ("intervals", "tempo", "long")

TREND_DAYS = 28
CALORIE_STEP = 150
WAIT_AFTER_CHANGE_DAYS = 14
PHOTO_MAX_BYTES = 8 * 1024 * 1024
MAX_PHOTOS = 200

RUN_SPLITS: dict[int, dict[int, str]] = {
    0: {},
    1: {7: "easy"},
    2: {4: "easy", 7: "long"},
    3: {2: "intervals", 5: "easy", 7: "long"},
    4: {2: "intervals", 3: "easy", 5: "easy", 7: "long"},
    5: {1: "easy", 2: "intervals", 4: "tempo", 5: "easy", 7: "long"},
    6: {1: "easy", 2: "intervals", 3: "easy", 4: "tempo", 5: "easy", 7: "long"},
    7: {1: "easy", 2: "intervals", 3: "easy", 4: "tempo", 5: "easy", 6: "easy", 7: "long"},
}
LIFT_SPLITS: dict[int, tuple[str, ...]] = {
    0: (),
    1: ("full",),
    2: ("upper", "lower"),
    3: ("push", "pull", "legs"),
    4: ("upper", "lower", "upper", "lower"),
    5: ("push", "pull", "legs", "upper", "lower"),
    6: ("push", "pull", "legs", "push", "pull", "legs"),
}
_UPPER = {"push": {"push"}, "pull": {"pull"}, "upper": {"push", "pull"}, "full": {"push", "pull"}}
_DAYS = ("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")


# ── Weekly plan ──────────────────────────────────────────────────────────────


@lru_cache(maxsize=64)
def _best_week(runs: int, lifts: int) -> tuple[tuple[Optional[str], Optional[str], bool], ...]:
    """The (run, lift, core) of each weekday that keeps heavy legs away from hard runs."""
    run_days = RUN_SPLITS[runs]
    best: Optional[tuple[float, dict[int, str]]] = None
    for days in itertools.combinations(range(1, 8), lifts):
        for order in sorted(set(itertools.permutations(LIFT_SPLITS[lifts]))):
            week = dict(zip(days, order))
            cost = 0.0
            for d, lift in week.items():
                nxt = d % 7 + 1
                if lift in LEG_LIFTS:
                    if run_days.get(nxt) in HARD_RUNS:
                        cost += 100
                    if run_days.get(d) in HARD_RUNS:
                        cost += 4
                    if week.get(nxt) in LEG_LIFTS:
                        cost += 30
                    if week.get(nxt % 7 + 1) in LEG_LIFTS:
                        cost += 3
                if _UPPER.get(lift, set()) & _UPPER.get(week.get(nxt, ""), set()):
                    cost += 5
                if run_days.get(d) == "long":
                    cost += 12
                cost += d * 0.01  # earlier in the week when it makes no other difference
            if all(d in week or d in run_days for d in range(1, 8)):
                cost += 8  # no full rest day
            if best is None or cost < best[0]:
                best = (cost, week)
    week = best[1] if best else {}
    active = [d for d in range(1, 8) if (d in week or d in run_days) and run_days.get(d) != "long"]

    def spread(days: tuple[int, ...]) -> tuple[int, int, int]:
        gaps = [(b - a) % 7 or 7 for a, b in zip(days, days[1:] + days[:1])]
        return min(gaps, default=0), sum(1 for d in days if d in week), sum(1 for d in days if week.get(d) not in LEG_LIFTS)

    core = max(itertools.combinations(active, min(3, len(active))), key=spread, default=())
    return tuple((run_days.get(d), week.get(d), d in core) for d in range(1, 8))


def suggest_week(runs: int, lifts: int) -> list[dict[str, Any]]:
    return [{"weekday": i + 1, "run": r, "lift": lift, "core": c} for i, (r, lift, c) in enumerate(_best_week(runs, lifts))]


def week_warnings(days: list[dict[str, Any]]) -> list[str]:
    by_day = {d["weekday"]: d for d in days}
    out = []
    for n in range(1, 8):
        nxt = by_day[n % 7 + 1]
        if by_day[n]["lift"] in LEG_LIFTS and nxt["run"] in HARD_RUNS:
            what = {"intervals": "intervals", "tempo": "tempo run", "long": "long run"}[nxt["run"]]
            out.append(f"Leg work on {_DAYS[n - 1]} can leave you heavy for {_DAYS[n % 7]}'s {what}.")
    if all(d["run"] or d["lift"] for d in days):
        out.append("There is no full rest day. Your body needs at least one a week.")
    return out


# ── Is it working? ───────────────────────────────────────────────────────────


def _slope_per_day(points: list[tuple[date, float]]) -> float:
    xs = [(d - points[0][0]).days for d, _ in points]
    ys = [v for _, v in points]
    mx, my = sum(xs) / len(xs), sum(ys) / len(ys)
    var = sum((x - mx) ** 2 for x in xs)
    return sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / var if var else 0.0


def _daily(points: list[tuple[date, float]]) -> list[tuple[date, float]]:
    days: dict[date, list[float]] = {}
    for d, v in points:
        days.setdefault(d, []).append(v)
    return [(d, sum(v) / len(v)) for d, v in sorted(days.items())]


def judge(
    *,
    weights: list[tuple[date, float]],
    waists: list[tuple[date, float]],
    today: date,
    calorie_goal: int,
    gender: Optional[str],
    bmi: Optional[float],
    target_weight: Optional[float],
    days_logged: int,
    changed_on: Optional[date],
) -> dict[str, Any]:
    """A plain answer from the last four weeks of weigh-ins, and at most one small calorie change."""
    since = today - timedelta(days=TREND_DAYS)
    w = [p for p in _daily(weights) if p[0] >= since]
    waist = [p for p in _daily(waists) if p[0] >= since - timedelta(days=14)]
    out: dict[str, Any] = {"status": "not_enough", "title": "", "detail": "", "weekly_change_kg": None,
                           "weekly_change_pct": None, "waist_change_cm": None, "suggested_calories": None}
    if len(waist) >= 2:
        out["waist_change_cm"] = round(waist[-1][1] - waist[0][1], 1)
    waist_falling = (out["waist_change_cm"] or 0) <= -0.5

    if len(w) < 3 or (w[-1][0] - w[0][0]).days < 10:
        out.update(title="Not enough weigh-ins yet",
                   detail="Weigh yourself 2 or 3 mornings a week. After 10 days we can tell you if it is working.")
        return out

    per_week = _slope_per_day(w) * 7
    pct = per_week / (sum(v for _, v in w) / len(w)) * 100
    out["weekly_change_kg"], out["weekly_change_pct"] = round(per_week, 2), round(pct, 2)
    floor = 1500 if gender == "male" else 1200
    latest = sum(v for _, v in w[-3:]) / len(w[-3:])
    change = 0

    if bmi is not None and bmi < 18.5:
        out.update(status="too_light", title="Eat more, don't cut",
                   detail="Your weight is already low for your height. Muscle will show your abs better than losing more weight.")
        change = CALORIE_STEP
    elif pct < -1.0:
        out.update(status="too_fast", title="Losing too fast, eat more",
                   detail=f"You are losing {abs(per_week):.1f} kg a week. Over 1% of your weight a week costs muscle.")
        change = CALORIE_STEP
    elif target_weight and latest <= target_weight:
        out.update(status="reached", title="You reached your target weight",
                   detail="Eat at your usual level now and keep lifting.")
    elif pct <= -0.25:
        out.update(status="on_track", title="On track",
                   detail=f"You are losing {abs(per_week):.1f} kg a week. That is fast enough to see and slow enough to keep muscle.")
    elif waist_falling:
        out.update(status="on_track", title="On track",
                   detail=f"Your weight is steady but your waist is down {abs(out['waist_change_cm']):.1f} cm. You are losing fat and keeping muscle.")
    elif pct <= -0.1:
        out.update(status="slow", title="Slow, but going down",
                   detail="Keep going for two more weeks before changing anything.")
    elif pct < 0.1:
        out.update(status="stalled", title="Stalled", detail="Your weight has not moved in the last four weeks.")
        change = -CALORIE_STEP
    else:
        out.update(status="gaining", title="Weight is going up", detail=f"You are gaining {per_week:.1f} kg a week.")
        change = -CALORIE_STEP

    if change < 0 and days_logged < 5:
        out["detail"] += f" You logged food on {days_logged} of the last 7 days, so log every day for a week before eating less."
        return out
    if change and changed_on and (today - changed_on).days < WAIT_AFTER_CHANGE_DAYS:
        out["detail"] += " You changed your calories less than two weeks ago, so give it time to show."
        return out
    if change < 0 and calorie_goal + change < floor:
        out["detail"] += f" Don't go below {floor} kcal. Add a daily walk instead."
        return out
    if change:
        out["suggested_calories"] = calorie_goal + change
    return out


# ── Service ──────────────────────────────────────────────────────────────────


class PhysiqueService:
    def __init__(self, db: Session, user_id: str):
        self.db = db
        self.user_id = user_id
        self.personal = PersonalFitnessService(db, user_id)

    def _goal(self) -> Optional[PersonalPhysiqueGoal]:
        return (
            self.db.query(PersonalPhysiqueGoal)
            .filter(PersonalPhysiqueGoal.user_id == self.user_id, PersonalPhysiqueGoal.ended_at.is_(None))
            .order_by(PersonalPhysiqueGoal.created_at.desc())
            .first()
        )

    def _require_goal(self) -> PersonalPhysiqueGoal:
        goal = self._goal()
        if not goal:
            raise HTTPException(status_code=404, detail="Start your goal first.")
        return goal

    def _require_adult(self) -> dict[str, Any]:
        profile = self.personal.get_or_default_profile()
        if not profile.get("age"):
            raise HTTPException(status_code=409, detail="Add your age to your profile first.")
        if profile["age"] < 18:
            raise HTTPException(status_code=403, detail="This goal is for people aged 18 and over.")
        return profile

    def _series(self, metrics: tuple[str, ...], since: date) -> list[tuple[date, float]]:
        rows = (
            self.db.query(PersonalMeasurement.measured_on, PersonalMeasurement.value, PersonalMeasurement.unit)
            .filter(
                PersonalMeasurement.user_id == self.user_id,
                PersonalMeasurement.metric.in_(metrics),
                PersonalMeasurement.voided_at.is_(None),
                PersonalMeasurement.measured_on >= since,
            )
            .order_by(PersonalMeasurement.measured_on)
            .all()
        )
        factor = {"lb": 0.45359237, "lbs": 0.45359237, "in": 2.54, "inch": 2.54, "inches": 2.54}
        return [(d, v * factor.get((u or "").strip().lower(), 1.0)) for d, v, u in rows]

    def overview(self) -> dict[str, Any]:
        today = user_today()
        profile = self.personal.get_or_default_profile()
        age = profile.get("age")
        out: dict[str, Any] = {
            "eligibility": "age_missing" if not age else "under_18" if age < 18 else "ok",
            "weight_kg": profile.get("weight_kg"),
            "height_cm": profile.get("height_cm"),
            "bmi": compute_bmi(profile.get("weight_kg"), profile.get("height_cm")),
            "goal": None,
        }
        goal = self._goal()
        if not goal or out["eligibility"] != "ok":
            return out

        since = min(goal.started_on, today) - timedelta(days=TREND_DAYS)
        weights, waists = self._series(WEIGHT_METRICS, since), self._series(WAIST_METRICS, since)
        monday = today - timedelta(days=today.weekday())
        sessions = (
            self.db.query(PersonalActivitySession.activity_type, PersonalActivitySession.performed_on)
            .filter(PersonalActivitySession.user_id == self.user_id, PersonalActivitySession.performed_on >= monday,
                    PersonalActivitySession.performed_on <= today)
            .all()
        )
        food = (
            self.db.query(PersonalFoodLog.logged_on, PersonalFoodLog.protein_g)
            .filter(PersonalFoodLog.user_id == self.user_id, PersonalFoodLog.logged_on >= today - timedelta(days=7),
                    PersonalFoodLog.logged_on <= today)
            .all()
        )
        protein: dict[date, float] = {}
        for d, g in food:
            protein[d] = protein.get(d, 0.0) + (g or 0.0)
        protein_target = round((profile.get("weight_kg") or 68.0) * (1.8 if profile.get("goal") in PROTEIN_FOCUSED_GOALS else 1.4))
        calorie_goal = int(profile.get("daily_calorie_goal") or profile.get("recommended_calories") or 2000)
        week = json.loads(goal.week_plan_json)
        day = next(d for d in week if d["weekday"] == today.isoweekday())
        done = {t for t, on in sessions if on == today}
        out["goal"] = {
            "started_on": goal.started_on.isoformat(),
            "target_date": goal.target_date.isoformat(),
            "weeks_left": max(0, ((goal.target_date - today).days + 6) // 7),
            "progress": round(min(1.0, max(0.0, (today - goal.started_on).days / max(1, (goal.target_date - goal.started_on).days))), 3),
            "start_weight_kg": goal.start_weight_kg,
            "start_waist_cm": goal.start_waist_cm,
            "target_weight_kg": goal.target_weight_kg,
            "runs_per_week": goal.runs_per_week,
            "lifts_per_week": goal.lifts_per_week,
        }
        out["verdict"] = judge(
            weights=weights, waists=waists, today=today, calorie_goal=calorie_goal, gender=profile.get("gender"),
            bmi=(out["bmi"] or {}).get("bmi"), target_weight=goal.target_weight_kg,
            days_logged=sum(1 for d in protein if d < today), changed_on=goal.calories_changed_on,
        )
        out["calorie_goal"] = calorie_goal
        out["weights"] = [{"date": d.isoformat(), "value": round(v, 1)} for d, v in _daily(weights)]
        out["waists"] = [{"date": d.isoformat(), "value": round(v, 1)} for d, v in _daily(waists)]
        out["week"] = {
            "runs": sum(1 for t, _ in sessions if t in RUN_TYPES),
            "lifts": sum(1 for t, _ in sessions if t in LIFT_TYPES),
            "protein_days": sum(1 for d, g in protein.items() if d >= monday and g >= 0.9 * protein_target),
            "days_so_far": today.weekday() + 1,
            "protein_target_g": protein_target,
        }
        out["today"] = {**day, "run_done": bool(done & set(RUN_TYPES)), "lift_done": bool(done & set(LIFT_TYPES))}
        out["week_plan"] = week
        out["week_warnings"] = week_warnings(week)
        photos = self._photos()
        out["photos"] = [self._photo_out(p) for p in photos]
        last = max((p.taken_on for p in photos), default=None)
        out["photo_due"] = last is None or (today - last).days >= 28
        return out

    def save_goal(self, data: PhysiqueGoalIn) -> dict[str, Any]:
        profile = self._require_adult()
        today = user_today()
        if data.target_date <= today + timedelta(days=27):
            raise HTTPException(status_code=422, detail="Pick a date at least 4 weeks away.")
        if data.target_date > today + timedelta(days=1100):
            raise HTTPException(status_code=422, detail="Pick a date within 3 years.")
        lowest = compute_bmi(data.target_weight_kg or profile.get("weight_kg"), profile.get("height_cm"))
        if data.target_weight_kg and lowest and data.target_weight_kg < lowest["healthy_weight_min_kg"]:
            raise HTTPException(status_code=422, detail=f"For your height, a healthy weight starts at {lowest['healthy_weight_min_kg']} kg.")
        goal = self._goal()
        if goal is None:
            since = today - timedelta(days=TREND_DAYS)
            weights, waists = self._series(WEIGHT_METRICS, since), self._series(WAIST_METRICS, since)
            goal = PersonalPhysiqueGoal(
                user_id=self.user_id, started_on=today,
                start_weight_kg=round(weights[-1][1], 1) if weights else profile.get("weight_kg"),
                start_waist_cm=round(waists[-1][1], 1) if waists else None,
                week_plan_json=json.dumps(suggest_week(data.runs_per_week, data.lifts_per_week)),
            )
            self.db.add(goal)
            # Protein and calories follow the profile's goal, so a "general fitness" one must change with it.
            row = self.db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == self.user_id).first()
            if row and row.goal not in PROTEIN_FOCUSED_GOALS:
                bmi = compute_bmi(row.weight_kg, row.height_cm)
                row.goal = "muscle_building" if bmi and bmi["bmi"] < 18.5 else "fat_loss"
        elif (goal.runs_per_week, goal.lifts_per_week) != (data.runs_per_week, data.lifts_per_week):
            goal.week_plan_json = json.dumps(suggest_week(data.runs_per_week, data.lifts_per_week))
        goal.target_date = data.target_date
        goal.target_weight_kg = data.target_weight_kg
        goal.runs_per_week = data.runs_per_week
        goal.lifts_per_week = data.lifts_per_week
        self.db.commit()
        return self.overview()

    def end_goal(self) -> dict[str, str]:
        """Stops the goal. Weigh-ins, workouts and photos stay."""
        self._require_goal().ended_at = _utcnow_naive()
        self.db.commit()
        return {"status": "ended"}

    def save_week(self, data: WeekPlanIn) -> dict[str, Any]:
        goal = self._require_goal()
        days = [d.model_dump() for d in sorted(data.days, key=lambda d: d.weekday)]
        goal.week_plan_json = json.dumps(days)
        goal.runs_per_week = sum(1 for d in days if d["run"])
        goal.lifts_per_week = min(6, sum(1 for d in days if d["lift"]))
        self.db.commit()
        return self.overview()

    def apply_suggestion(self) -> dict[str, Any]:
        """Sets the calorie goal the verdict suggests right now; the app never sends the number."""
        self._require_adult()
        goal = self._require_goal()
        suggested = self.overview()["verdict"]["suggested_calories"]
        if suggested is None:
            raise HTTPException(status_code=409, detail="There is no change to make right now.")
        row = self.db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == self.user_id).first()
        if not row:
            raise HTTPException(status_code=409, detail="Fill in your profile first.")
        row.daily_calorie_goal = suggested
        goal.calories_changed_on = user_today()
        self.db.commit()
        return self.overview()

    # ── Photos ───────────────────────────────────────────────────────────

    def _photos(self) -> list[PersonalProgressPhoto]:
        return (
            self.db.query(PersonalProgressPhoto)
            .filter(PersonalProgressPhoto.user_id == self.user_id)
            .order_by(PersonalProgressPhoto.taken_on, PersonalProgressPhoto.created_at)
            .all()
        )

    @staticmethod
    def _photo_out(p: PersonalProgressPhoto) -> dict[str, Any]:
        return {"id": p.id, "taken_on": p.taken_on.isoformat(), "weight_kg": p.weight_kg}

    def _photo(self, photo_id: str) -> PersonalProgressPhoto:
        row = (
            self.db.query(PersonalProgressPhoto)
            .filter(PersonalProgressPhoto.id == photo_id, PersonalProgressPhoto.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Photo not found.")
        return row

    def add_photo(self, data: bytes, taken_on: Optional[date]) -> dict[str, Any]:
        profile = self._require_adult()
        today = user_today()
        taken_on = taken_on or today
        if taken_on > today:
            raise HTTPException(status_code=422, detail="The photo date can't be in the future.")
        mime = validate_image(data, PHOTO_MAX_BYTES, "Photos")
        if self.db.query(PersonalProgressPhoto).filter(PersonalProgressPhoto.user_id == self.user_id).count() >= MAX_PHOTOS:
            raise HTTPException(status_code=409, detail=f"You have {MAX_PHOTOS} photos. Delete some to add more.")
        key = f"personal-photos/{self.user_id}/{uuid.uuid4().hex}"
        try:
            get_storage().put(key, data, mime)
        except StorageNotConfigured:
            raise HTTPException(status_code=503, detail="Photos can't be saved right now. Please try again later.")
        near = [v for d, v in self._series(WEIGHT_METRICS, taken_on - timedelta(days=7)) if d <= taken_on]
        row = PersonalProgressPhoto(user_id=self.user_id, taken_on=taken_on, storage_key=key, content_type=mime, size_bytes=len(data),
                                    weight_kg=round(near[-1], 1) if near else profile.get("weight_kg") if taken_on == today else None)
        self.db.add(row)
        try:
            self.db.commit()
        except Exception:
            self.db.rollback()
            get_storage().delete(key)  # never keep a body photo nothing points to
            raise
        return self._photo_out(row)

    def photo_file(self, photo_id: str) -> tuple[bytes, str]:
        row = self._photo(photo_id)
        try:
            data = get_storage().get(row.storage_key)
        except StorageNotConfigured:
            raise HTTPException(status_code=503, detail="Photos can't be opened right now. Please try again later.")
        if data is None:
            raise HTTPException(status_code=404, detail="The photo file is missing.")
        return data, row.content_type

    def delete_photo(self, photo_id: str) -> dict[str, str]:
        row = self._photo(photo_id)
        try:
            get_storage().delete(row.storage_key)  # file first: a leftover row is harmless, a leftover file isn't
        except StorageNotConfigured:
            raise HTTPException(status_code=503, detail="The photo can't be deleted right now. Please try again later.")
        self.db.delete(row)
        self.db.commit()
        return {"status": "deleted", "id": photo_id}


def erase_photo_files(db: Session, user_id: str) -> None:
    """Deletes every progress photo file of an account that is being closed."""
    rows = db.query(PersonalProgressPhoto).filter(PersonalProgressPhoto.user_id == user_id).all()
    if not rows:
        return
    try:
        storage = get_storage()
        for row in rows:
            storage.delete(row.storage_key)
    except Exception as exc:
        logger.error("Could not erase progress photos while closing an account: %s", type(exc).__name__)
        raise HTTPException(status_code=503, detail="Your progress photos could not be erased, so your account was not deleted. Please try again.")
