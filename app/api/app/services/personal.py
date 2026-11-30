"""Personal fitness service scoped strictly to `user_id`."""
import json
from collections import defaultdict
from datetime import date, datetime, timedelta, timezone
from typing import Any, Optional

from fastapi import HTTPException
from sqlalchemy.orm import Session

from app.models.personal import (
    PersonalActivitySession,
    PersonalFitnessProfile,
    PersonalMeasurement,
    PersonalWorkoutPlan,
)
from app.schemas.personal import (
    PersonalActivityCreate,
    PersonalMeasurementCreate,
    PersonalPlanCreate,
    PersonalPlanUpdate,
    PersonalProfileUpdate,
)


def _utcnow_naive() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _json_loads_list(raw: Optional[str]) -> list[Any]:
    if not raw:
        return []
    try:
        data = json.loads(raw)
        return data if isinstance(data, list) else []
    except ValueError:
        return []


def _json_loads_dict(raw: Optional[str]) -> dict[str, Any]:
    if not raw:
        return {}
    try:
        data = json.loads(raw)
        return data if isinstance(data, dict) else {}
    except ValueError:
        return {}


def compute_sets_volume_kg(sets: list[dict[str, Any]]) -> float:
    total = 0.0
    for s in sets:
        if s.get("completed") is False:
            continue
        reps = float(s.get("reps") or 0)
        weight = float(s.get("weight_kg") or 0)
        if reps > 0 and weight > 0:
            total += reps * weight
    return round(total, 2)


def _streak_stats(dates_set: set[date], today: date) -> tuple[int, int]:
    if not dates_set:
        return 0, 0
    current = 0
    cursor = today if today in dates_set else today - timedelta(days=1)
    while cursor in dates_set:
        current += 1
        cursor -= timedelta(days=1)

    ordered = sorted(dates_set)
    longest = 1
    run = 1
    for i in range(1, len(ordered)):
        if (ordered[i] - ordered[i - 1]).days == 1:
            run += 1
            if run > longest:
                longest = run
        else:
            run = 1
    return current, longest


class PersonalFitnessService:
    def __init__(self, db: Session, user_id: str):
        self.db = db
        self.user_id = user_id

    def get_or_default_profile(self) -> dict[str, Any]:
        row = self.db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == self.user_id).first()
        if not row:
            return {
                "user_id": self.user_id,
                "goal": "general_fitness",
                "experience": "beginner",
                "preferred_activities": ["strength"],
                "available_equipment": ["bodyweight"],
                "preferred_days": [0, 2, 4],
                "workout_days_per_week": 3,
                "workout_duration_minutes": 45,
                "weight_kg": None,
                "height_cm": None,
                "measurements_private": True,
                "updated_at": None,
            }
        return self._profile_out(row)

    def upsert_profile(self, data: PersonalProfileUpdate) -> dict[str, Any]:
        row = self.db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == self.user_id).first()
        if not row:
            row = PersonalFitnessProfile(user_id=self.user_id)
            self.db.add(row)
        row.goal = data.goal
        row.experience = data.experience
        row.preferred_activities = json.dumps(data.preferred_activities)
        row.available_equipment = json.dumps(data.available_equipment)
        row.preferred_days = json.dumps(sorted({d for d in data.preferred_days if 0 <= d <= 6}))
        row.workout_days_per_week = data.workout_days_per_week
        row.workout_duration_minutes = data.workout_duration_minutes
        row.weight_kg = data.weight_kg
        row.height_cm = data.height_cm
        row.measurements_private = data.measurements_private
        self.db.commit()
        self.db.refresh(row)
        return self._profile_out(row)

    def _profile_out(self, row: PersonalFitnessProfile) -> dict[str, Any]:
        return {
            "user_id": row.user_id,
            "goal": row.goal,
            "experience": row.experience,
            "preferred_activities": _json_loads_list(row.preferred_activities),
            "available_equipment": _json_loads_list(row.available_equipment),
            "preferred_days": _json_loads_list(row.preferred_days),
            "workout_days_per_week": row.workout_days_per_week,
            "workout_duration_minutes": row.workout_duration_minutes,
            "weight_kg": row.weight_kg,
            "height_cm": row.height_cm,
            "measurements_private": row.measurements_private,
            "updated_at": row.updated_at,
        }

    # ── Workout Plans ────────────────────────────────────────────────────

    def list_plans(self, include_archived: bool = False) -> list[dict[str, Any]]:
        q = self.db.query(PersonalWorkoutPlan).filter(PersonalWorkoutPlan.user_id == self.user_id)
        if not include_archived:
            q = q.filter(PersonalWorkoutPlan.is_archived == False)
        rows = q.order_by(PersonalWorkoutPlan.updated_at.desc()).limit(100).all()
        return [self._plan_out(r) for r in rows]

    def create_plan(self, data: PersonalPlanCreate) -> dict[str, Any]:
        if data.client_ref:
            existing = (
                self.db.query(PersonalWorkoutPlan)
                .filter(
                    PersonalWorkoutPlan.user_id == self.user_id,
                    PersonalWorkoutPlan.client_ref == data.client_ref,
                )
                .first()
            )
            if existing:
                return self._plan_out(existing)
        row = PersonalWorkoutPlan(
            user_id=self.user_id,
            title=data.title.strip(),
            description=(data.description or "").strip() or None,
            goal=data.goal,
            days_json=json.dumps([d.model_dump() for d in data.days]),
            client_ref=data.client_ref,
        )
        self.db.add(row)
        self.db.commit()
        self.db.refresh(row)
        return self._plan_out(row)

    def update_plan(self, plan_id: str, data: PersonalPlanUpdate) -> dict[str, Any]:
        row = (
            self.db.query(PersonalWorkoutPlan)
            .filter(PersonalWorkoutPlan.id == plan_id, PersonalWorkoutPlan.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Workout plan not found.")
        if data.title is not None:
            row.title = data.title.strip()
        if data.description is not None:
            row.description = data.description.strip() or None
        if data.goal is not None:
            row.goal = data.goal
        if data.days is not None:
            row.days_json = json.dumps([d.model_dump() for d in data.days])
        if data.is_archived is not None:
            row.is_archived = data.is_archived
        self.db.commit()
        self.db.refresh(row)
        return self._plan_out(row)

    def delete_plan(self, plan_id: str) -> dict[str, str]:
        row = (
            self.db.query(PersonalWorkoutPlan)
            .filter(PersonalWorkoutPlan.id == plan_id, PersonalWorkoutPlan.user_id == self.user_id)
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Workout plan not found.")
        row.is_archived = True
        self.db.commit()
        return {"status": "archived", "id": plan_id}

    def _plan_out(self, row: PersonalWorkoutPlan) -> dict[str, Any]:
        return {
            "id": row.id,
            "user_id": row.user_id,
            "title": row.title,
            "description": row.description,
            "goal": row.goal,
            "days": _json_loads_list(row.days_json),
            "is_archived": row.is_archived,
            "client_ref": row.client_ref,
            "created_at": row.created_at,
            "updated_at": row.updated_at,
        }

    # ── Activities & Offline Sync ────────────────────────────────────────

    def list_activities(self, days: int = 90, activity_type: Optional[str] = None) -> list[dict[str, Any]]:
        since = date.today() - timedelta(days=max(1, min(days, 365)))
        q = self.db.query(PersonalActivitySession).filter(
            PersonalActivitySession.user_id == self.user_id,
            PersonalActivitySession.performed_on >= since,
        )
        if activity_type:
            q = q.filter(PersonalActivitySession.activity_type == activity_type)
        rows = q.order_by(PersonalActivitySession.performed_on.desc(), PersonalActivitySession.started_at.desc()).limit(200).all()
        return [self._activity_out(r) for r in rows]

    def log_activity(self, data: PersonalActivityCreate) -> tuple[dict[str, Any], bool]:
        if data.client_ref:
            existing = (
                self.db.query(PersonalActivitySession)
                .filter(
                    PersonalActivitySession.user_id == self.user_id,
                    PersonalActivitySession.client_ref == data.client_ref,
                )
                .first()
            )
            if existing:
                return self._activity_out(existing), True

        sets_payload = [s.model_dump() for s in data.sets]
        volume_kg = compute_sets_volume_kg(sets_payload)
        started = data.started_at or _utcnow_naive()
        if started.tzinfo is not None:
            started = started.astimezone(timezone.utc).replace(tzinfo=None)
        completed = data.completed_at
        if completed and completed.tzinfo is not None:
            completed = completed.astimezone(timezone.utc).replace(tzinfo=None)
        performed = data.performed_on or started.date()

        avg_pace = data.avg_pace_sec_per_km
        if avg_pace is None and data.distance_meters and data.distance_meters > 0 and data.duration_seconds > 0:
            avg_pace = round(data.duration_seconds / (data.distance_meters / 1000.0))

        avg_speed = data.avg_speed_kmh
        if avg_speed is None and data.distance_meters and data.distance_meters > 0 and data.duration_seconds > 0:
            avg_speed = round((data.distance_meters / 1000.0) / (data.duration_seconds / 3600.0), 2)

        row = PersonalActivitySession(
            user_id=self.user_id,
            plan_id=data.plan_id,
            assignment_id=data.assignment_id,
            activity_type=data.activity_type,
            title=data.title.strip(),
            performed_on=performed,
            started_at=started,
            completed_at=completed or started + timedelta(seconds=data.duration_seconds),
            duration_seconds=data.duration_seconds,
            distance_meters=data.distance_meters,
            laps=data.laps,
            avg_speed_kmh=avg_speed,
            avg_pace_sec_per_km=avg_pace,
            session_type=(data.session_type or "").strip() or None,
            calories_kcal=data.calories_kcal,
            total_volume_kg=volume_kg,
            sets_json=json.dumps(sets_payload) if sets_payload else None,
            metadata_json=json.dumps(data.metadata) if data.metadata else None,
            notes=(data.notes or "").strip() or None,
            client_ref=data.client_ref,
        )
        self.db.add(row)
        self.db.commit()
        self.db.refresh(row)
        return self._activity_out(row), False

    def sync_activities(self, sessions: list[PersonalActivityCreate]) -> dict[str, Any]:
        synced: list[dict[str, Any]] = []
        deduplicated = 0
        for item in sessions:
            out, reused = self.log_activity(item)
            if reused:
                deduplicated += 1
            synced.append(out)
        return {"synced_count": len(synced) - deduplicated, "deduplicated_count": deduplicated, "items": synced}

    def previous_exercise_sets(self, exercise_key: str) -> dict[str, Any]:
        rows = (
            self.db.query(PersonalActivitySession)
            .filter(
                PersonalActivitySession.user_id == self.user_id,
                PersonalActivitySession.sets_json.isnot(None),
            )
            .order_by(PersonalActivitySession.performed_on.desc(), PersonalActivitySession.started_at.desc())
            .limit(40)
            .all()
        )
        key_lower = exercise_key.strip().lower()
        for row in rows:
            sets = _json_loads_list(row.sets_json)
            matched = [
                s
                for s in sets
                if str(s.get("exercise_id") or "").lower() == key_lower
                or str(s.get("exercise_name") or "").strip().lower() == key_lower
            ]
            if matched:
                best_weight = max((float(s.get("weight_kg") or 0) for s in matched), default=0.0)
                best_reps = max((int(s.get("reps") or 0) for s in matched), default=0)
                return {
                    "found": True,
                    "exercise": exercise_key,
                    "performed_on": row.performed_on.isoformat(),
                    "session_title": row.title,
                    "best_weight_kg": best_weight,
                    "best_reps": best_reps,
                    "total_volume_kg": compute_sets_volume_kg(matched),
                    "sets": matched,
                }
        return {"found": False, "exercise": exercise_key, "sets": []}

    def _activity_out(self, row: PersonalActivitySession) -> dict[str, Any]:
        return {
            "id": row.id,
            "user_id": row.user_id,
            "plan_id": row.plan_id,
            "assignment_id": row.assignment_id,
            "activity_type": row.activity_type,
            "title": row.title,
            "performed_on": row.performed_on,
            "started_at": row.started_at,
            "completed_at": row.completed_at,
            "duration_seconds": row.duration_seconds,
            "distance_meters": row.distance_meters,
            "laps": row.laps,
            "avg_speed_kmh": row.avg_speed_kmh,
            "avg_pace_sec_per_km": row.avg_pace_sec_per_km,
            "session_type": row.session_type,
            "calories_kcal": row.calories_kcal,
            "total_volume_kg": row.total_volume_kg or 0.0,
            "sets": _json_loads_list(row.sets_json),
            "metadata": _json_loads_dict(row.metadata_json),
            "notes": row.notes,
            "client_ref": row.client_ref,
            "created_at": row.created_at,
        }

    # ── Measurements ─────────────────────────────────────────────────────

    def list_measurements(self, metric: Optional[str] = None, days: int = 180) -> list[dict[str, Any]]:
        since = date.today() - timedelta(days=max(1, min(days, 730)))
        q = self.db.query(PersonalMeasurement).filter(
            PersonalMeasurement.user_id == self.user_id,
            PersonalMeasurement.voided_at.is_(None),
            PersonalMeasurement.measured_on >= since,
        )
        if metric:
            q = q.filter(PersonalMeasurement.metric == metric)
        rows = q.order_by(PersonalMeasurement.measured_on.desc(), PersonalMeasurement.created_at.desc()).limit(250).all()
        return [self._measurement_out(r) for r in rows]

    def add_measurement(self, data: PersonalMeasurementCreate) -> dict[str, Any]:
        row = PersonalMeasurement(
            user_id=self.user_id,
            measured_on=data.measured_on or date.today(),
            metric=data.metric.strip().lower(),
            value=round(float(data.value), 2),
            unit=data.unit.strip(),
            notes=(data.notes or "").strip() or None,
        )
        self.db.add(row)
        if row.metric in ("weight", "body_weight", "weight_kg"):
            profile = self.db.query(PersonalFitnessProfile).filter(PersonalFitnessProfile.user_id == self.user_id).first()
            if profile:
                profile.weight_kg = row.value
        self.db.commit()
        self.db.refresh(row)
        return self._measurement_out(row)

    def delete_measurement(self, measurement_id: str) -> dict[str, str]:
        row = (
            self.db.query(PersonalMeasurement)
            .filter(
                PersonalMeasurement.id == measurement_id,
                PersonalMeasurement.user_id == self.user_id,
                PersonalMeasurement.voided_at.is_(None),
            )
            .first()
        )
        if not row:
            raise HTTPException(status_code=404, detail="Measurement not found.")
        row.voided_at = _utcnow_naive()
        self.db.commit()
        return {"status": "deleted", "id": measurement_id}

    def _measurement_out(self, row: PersonalMeasurement) -> dict[str, Any]:
        return {
            "id": row.id,
            "measured_on": row.measured_on,
            "metric": row.metric,
            "value": row.value,
            "unit": row.unit,
            "notes": row.notes,
            "created_at": row.created_at,
        }

    # ── Progress & Home Summary ──────────────────────────────────────────

    def progress_summary(self, days: int = 30) -> dict[str, Any]:
        window = 180 if days >= 150 else (90 if days >= 60 else 30)
        today = date.today()
        since = today - timedelta(days=window - 1)
        profile = self.get_or_default_profile()

        rows = (
            self.db.query(PersonalActivitySession)
            .filter(
                PersonalActivitySession.user_id == self.user_id,
                PersonalActivitySession.performed_on >= since,
            )
            .order_by(PersonalActivitySession.performed_on.asc())
            .all()
        )
        all_dates = {
            r[0]
            for r in self.db.query(PersonalActivitySession.performed_on)
            .filter(PersonalActivitySession.user_id == self.user_id)
            .all()
        }
        current_streak, longest_streak = _streak_stats(all_dates, today)

        weeks = max(1.0, window / 7.0)
        target_per_week = int(profile.get("workout_days_per_week") or 3)
        planned_sessions = max(1, round(target_per_week * weeks))
        completed_sessions = len(rows)
        consistency_pct = min(100, round((completed_sessions / planned_sessions) * 100))

        weekly_buckets: dict[date, dict[str, Any]] = defaultdict(
            lambda: {"sessions": 0, "volume_kg": 0.0, "duration_minutes": 0, "distance_km": 0.0}
        )
        by_type: dict[str, dict[str, Any]] = defaultdict(lambda: {"sessions": 0, "duration_minutes": 0, "distance_km": 0.0})
        prs: dict[str, dict[str, Any]] = {}

        total_volume = 0.0
        total_duration_sec = 0
        total_distance_m = 0.0
        total_calories = 0.0

        for r in rows:
            wk_start = r.performed_on - timedelta(days=r.performed_on.weekday())
            dur_min = round((r.duration_seconds or 0) / 60)
            dist_km = round((r.distance_meters or 0.0) / 1000.0, 2)
            vol = float(r.total_volume_kg or 0.0)

            b = weekly_buckets[wk_start]
            b["sessions"] += 1
            b["volume_kg"] = round(b["volume_kg"] + vol, 1)
            b["duration_minutes"] += dur_min
            b["distance_km"] = round(b["distance_km"] + dist_km, 2)

            t = by_type[r.activity_type]
            t["sessions"] += 1
            t["duration_minutes"] += dur_min
            t["distance_km"] = round(t["distance_km"] + dist_km, 2)

            total_volume += vol
            total_duration_sec += int(r.duration_seconds or 0)
            total_distance_m += float(r.distance_meters or 0.0)
            total_calories += float(r.calories_kcal or 0.0)

            for s in _json_loads_list(r.sets_json):
                if s.get("completed") is False:
                    continue
                name = str(s.get("exercise_name") or "").strip()
                if not name:
                    continue
                w = float(s.get("weight_kg") or 0.0)
                reps = int(s.get("reps") or 0)
                est_1rm = round(w * (1.0 + min(reps, 30) / 30.0), 1) if w > 0 and reps > 0 else w
                prev = prs.get(name.lower())
                if not prev or est_1rm > prev["estimated_1rm_kg"] or (est_1rm == prev["estimated_1rm_kg"] and w > prev["weight_kg"]):
                    prs[name.lower()] = {
                        "exercise_id": s.get("exercise_id"),
                        "exercise_name": name,
                        "weight_kg": round(w, 1),
                        "reps": reps,
                        "estimated_1rm_kg": est_1rm,
                        "achieved_on": r.performed_on.isoformat(),
                    }

        measurements = self.list_measurements(days=window)
        recent_7d = sum(1 for r in rows if r.performed_on >= today - timedelta(days=6))

        return {
            "days": window,
            "consistency": {
                "completed_sessions": completed_sessions,
                "planned_sessions": planned_sessions,
                "rate_pct": consistency_pct,
                "current_streak_days": current_streak,
                "longest_streak_days": longest_streak,
                "this_week_sessions": recent_7d,
                "weekly_target": target_per_week,
            },
            "totals": {
                "volume_kg": round(total_volume, 1),
                "duration_minutes": round(total_duration_sec / 60),
                "distance_km": round(total_distance_m / 1000.0, 2),
                "calories_kcal": round(total_calories),
            },
            "weekly_series": [
                {"week_start": wk.isoformat(), **vals}
                for wk, vals in sorted(weekly_buckets.items())
            ],
            "activity_breakdown": [
                {"activity_type": k, **v}
                for k, v in sorted(by_type.items(), key=lambda kv: -kv[1]["sessions"])
            ],
            "personal_records": sorted(prs.values(), key=lambda p: -p["estimated_1rm_kg"])[:12],
            "measurements": measurements[:40],
            "goal_progress": {
                "goal": profile["goal"],
                "experience": profile["experience"],
                "weekly_target": target_per_week,
                "this_week_sessions": recent_7d,
                "completion_pct": min(100, round((recent_7d / max(1, target_per_week)) * 100)),
            },
        }

    def home_summary(self) -> dict[str, Any]:
        today = date.today()
        week_start = today - timedelta(days=today.weekday())
        profile = self.get_or_default_profile()
        plans = self.list_plans(include_archived=False)
        today_workout = None
        weekday = today.weekday()
        for p in plans:
            days = p.get("days") or []
            matched = next((d for d in days if d.get("weekday") == weekday), None)
            if matched or days:
                day_obj = matched or days[0]
                today_workout = {
                    "plan_id": p["id"],
                    "plan_title": p["title"],
                    "day_name": day_obj.get("name"),
                    "focus": day_obj.get("focus"),
                    "exercise_count": len(day_obj.get("exercises") or []),
                    "exercises": day_obj.get("exercises") or [],
                }
                break

        recent_rows = (
            self.db.query(PersonalActivitySession)
            .filter(PersonalActivitySession.user_id == self.user_id)
            .order_by(PersonalActivitySession.performed_on.desc(), PersonalActivitySession.started_at.desc())
            .limit(5)
            .all()
        )
        week_rows = (
            self.db.query(PersonalActivitySession)
            .filter(
                PersonalActivitySession.user_id == self.user_id,
                PersonalActivitySession.performed_on >= week_start,
            )
            .all()
        )
        all_dates = {
            r[0]
            for r in self.db.query(PersonalActivitySession.performed_on)
            .filter(PersonalActivitySession.user_id == self.user_id)
            .all()
        }
        streak, _ = _streak_stats(all_dates, today)
        weekly_target = int(profile.get("workout_days_per_week") or 3)
        return {
            "profile": profile,
            "today_workout": today_workout,
            "streak_days": streak,
            "weekly_sessions": len(week_rows),
            "weekly_target": weekly_target,
            "weekly_duration_minutes": round(sum(r.duration_seconds or 0 for r in week_rows) / 60),
            "weekly_distance_km": round(sum(r.distance_meters or 0.0 for r in week_rows) / 1000.0, 2),
            "weekly_volume_kg": round(sum(r.total_volume_kg or 0.0 for r in week_rows), 1),
            "recent_activities": [self._activity_out(r) for r in recent_rows],
        }
