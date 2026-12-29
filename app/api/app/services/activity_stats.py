"""Analytics over a user's own activities: totals by period, streaks, history pages and
personal records.

Records are derived from the per-activity `best_efforts_json` the GPS upload already validated,
scanned in chronological order. Deriving (instead of keeping a separate records table) means a
deleted or route-cleared activity can never leave a stale record behind. Only GPS-sourced
activities count, so typed-in distances can't set records.
"""
from __future__ import annotations

import json
from collections import defaultdict
from datetime import date, datetime, timedelta
from typing import Any, Optional

from fastapi import HTTPException
from sqlalchemy import and_, or_
from sqlalchemy.orm import Session

from app.middleware.request_context import user_today
from app.models.personal import PersonalActivitySession as Act
from app.services.saas_billing import as_utc

DISTANCE_SPORTS = ("running", "cycling", "walking", "hiking")

# Display order of record keys per sport (mirrors the mobile engine).
RECORD_KEYS: dict[str, list[str]] = {
    "running": ["400m", "1k", "1mi", "5k", "10k", "half_marathon", "marathon"],
    "cycling": ["5k", "10k", "20k", "40k"],
    "walking": ["1k", "5k"],
}


def _sport(row_type: str) -> str:
    return "running" if row_type == "jogging" else row_type


def _is_gps(row) -> bool:
    return row.source == "gps" or row.summary_polyline is not None


class ActivityStatsService:
    def __init__(self, db: Session, user_id: str):
        self.db = db
        self.user_id = user_id

    # ── History ──────────────────────────────────────────────────────────

    def history(self, *, before: Optional[datetime], limit: int, sport: Optional[str]) -> dict[str, Any]:
        """Newest first, keyset-paginated on (started_at, id) so pages never skip or repeat."""
        from app.services.personal import PersonalFitnessService

        q = self.db.query(Act).filter(Act.user_id == self.user_id)
        if sport == "gps":
            q = q.filter(Act.activity_type.in_(DISTANCE_SPORTS + ("jogging",)))
        elif sport:
            q = q.filter(Act.activity_type.in_((sport, "jogging") if sport == "running" else (sport,)))
        if before is not None:
            q = q.filter(Act.started_at < before)
        rows = q.order_by(Act.started_at.desc(), Act.id.desc()).limit(limit + 1).all()
        more = len(rows) > limit
        rows = rows[:limit]
        svc = PersonalFitnessService(self.db, self.user_id)
        items = [svc._activity_out(r) for r in rows]
        for item in items:
            # The list never needs legacy raw routes; they can be large.
            item["metadata"] = {k: v for k, v in item["metadata"].items() if k != "route_points"}
        return {
            "items": items,
            "next_before": rows[-1].started_at.isoformat() if more and rows else None,
        }

    # ── Records ──────────────────────────────────────────────────────────

    def _record_rows(self):
        return (
            self.db.query(
                Act.id, Act.title, Act.activity_type, Act.session_type, Act.started_at, Act.distance_meters,
                Act.best_efforts_json, Act.source, Act.summary_polyline,
            )
            .filter(
                Act.user_id == self.user_id,
                Act.activity_type.in_(DISTANCE_SPORTS + ("jogging",)),
                or_(Act.source == "gps", Act.summary_polyline.isnot(None)),
            )
            .order_by(Act.started_at.asc(), Act.id.asc())
            .all()
        )

    def records(self) -> dict[str, Any]:
        """Current bests per sport plus each record's improvement history, oldest first."""
        best: dict[tuple[str, str], dict[str, Any]] = {}
        history: dict[tuple[str, str], list[dict[str, Any]]] = defaultdict(list)

        def consider(sport: str, key: str, value: float, lower_is_better: bool, row) -> None:
            cur = best.get((sport, key))
            better = cur is None or (value < cur["value"] if lower_is_better else value > cur["value"])
            if not better:
                return
            event = {
                "value": value,
                "activity_id": row.id,
                "title": row.title,
                "achieved_at": as_utc(row.started_at).isoformat(),
            }
            best[(sport, key)] = event
            history[(sport, key)].append(event)

        for row in self._record_rows():
            if (row.session_type or "").lower() == "indoor" or not _is_gps(row):
                continue
            sport = _sport(row.activity_type)
            try:
                efforts = json.loads(row.best_efforts_json) if row.best_efforts_json else {}
            except ValueError:
                efforts = {}
            for key in RECORD_KEYS.get(sport, []):
                if isinstance(efforts.get(key), (int, float)) and efforts[key] > 0:
                    consider(sport, key, float(efforts[key]), True, row)
            if row.distance_meters and row.distance_meters > 0:
                consider(sport, "longest", float(row.distance_meters), False, row)

        out: dict[str, list[dict[str, Any]]] = {}
        for sport in DISTANCE_SPORTS:
            keys = RECORD_KEYS.get(sport, []) + ["longest"]
            items = []
            for key in keys:
                if (sport, key) not in best:
                    continue
                items.append({
                    "key": key,
                    "unit": "meters" if key == "longest" else "seconds",
                    **best[(sport, key)],
                    "history": history[(sport, key)],
                })
            if items:
                out[sport] = items
        return {"sports": out}

    def records_for_activity(self, activity_id: str) -> list[dict[str, Any]]:
        """Records this activity set when it happened, and whether each still stands."""
        data = self.records()["sports"]
        result = []
        for sport, items in data.items():
            for item in items:
                for i, ev in enumerate(item["history"]):
                    if ev["activity_id"] != activity_id:
                        continue
                    result.append({
                        "sport": sport,
                        "key": item["key"],
                        "unit": item["unit"],
                        "value": ev["value"],
                        "is_current": item["activity_id"] == activity_id,
                        "is_first": i == 0,
                    })
        return result

    # ── Stats ────────────────────────────────────────────────────────────

    @staticmethod
    def _bucket_start(d: date, period: str) -> date:
        if period == "week":
            return d - timedelta(days=d.weekday())
        if period == "month":
            return d.replace(day=1)
        return d.replace(month=1, day=1)

    @staticmethod
    def _step_back(d: date, period: str) -> date:
        if period == "week":
            return d - timedelta(days=7)
        if period == "month":
            return (d.replace(day=1) - timedelta(days=1)).replace(day=1)
        return d.replace(year=d.year - 1)

    def stats(self, *, period: str, sport: Optional[str], today: Optional[date] = None) -> dict[str, Any]:
        if period not in ("week", "month", "year"):
            raise HTTPException(status_code=422, detail="period must be week, month or year.")
        today = today or user_today()
        count = {"week": 12, "month": 12, "year": 5}[period]

        starts = [self._bucket_start(today, period)]
        for _ in range(count - 1):
            starts.append(self._step_back(starts[-1], period))
        starts.reverse()
        window_start = starts[0]

        types: Optional[tuple[str, ...]] = None
        if sport and sport != "all":
            types = ("running", "jogging") if sport == "running" else (sport,)

        q = self.db.query(
            Act.id, Act.title, Act.activity_type, Act.performed_on, Act.distance_meters, Act.moving_seconds,
            Act.duration_seconds, Act.elevation_gain_m, Act.source, Act.summary_polyline,
        ).filter(Act.user_id == self.user_id)
        if types:
            q = q.filter(Act.activity_type.in_(types))
        rows = q.all()

        buckets: dict[date, dict[str, Any]] = {
            s: {"start": s.isoformat(), "distance_m": 0.0, "moving_s": 0, "count": 0, "elevation_m": 0.0, "_pace_d": 0.0, "_pace_t": 0}
            for s in starts
        }
        all_time: dict[str, dict[str, Any]] = defaultdict(lambda: {"distance_m": 0.0, "moving_s": 0, "count": 0, "elevation_m": 0.0})
        active_weeks: set[date] = set()
        longest = None

        for r in rows:
            moving = r.moving_seconds if r.moving_seconds is not None else (r.duration_seconds or 0)
            dist = r.distance_meters or 0.0
            sp = _sport(r.activity_type)
            agg = all_time[sp]
            agg["distance_m"] += dist
            agg["moving_s"] += moving
            agg["count"] += 1
            agg["elevation_m"] += r.elevation_gain_m or 0.0
            active_weeks.add(self._bucket_start(r.performed_on, "week"))
            if sp in DISTANCE_SPORTS and dist > 0 and _is_gps(r) and (longest is None or dist > longest["distance_m"]):
                longest = {"activity_id": r.id, "title": r.title, "distance_m": dist, "activity_type": sp}
            if r.performed_on < window_start:
                continue
            b = buckets.get(self._bucket_start(r.performed_on, period))
            if b is None:
                continue
            b["distance_m"] += dist
            b["moving_s"] += moving
            b["count"] += 1
            b["elevation_m"] += r.elevation_gain_m or 0.0
            # Pace trend only from foot sports with a measured route.
            if sp in ("running", "walking", "hiking") and dist > 0 and moving > 0 and _is_gps(r):
                b["_pace_d"] += dist
                b["_pace_t"] += moving

        out_buckets = []
        for s in starts:
            b = buckets[s]
            pace = round(b["_pace_t"] / b["_pace_d"] * 1000) if b["_pace_d"] >= 500 else None
            out_buckets.append({k: v for k, v in b.items() if not k.startswith("_")} | {"avg_pace_sec_per_km": pace})

        # Weekly streak: consecutive weeks with at least one activity, ending this week (or last
        # week, so the streak doesn't "break" on Monday morning).
        this_week = self._bucket_start(today, "week")
        current = 0
        w = this_week if this_week in active_weeks else this_week - timedelta(days=7)
        while w in active_weeks:
            current += 1
            w -= timedelta(days=7)
        best_streak = run = 0
        prev = None
        for wk in sorted(active_weeks):
            run = run + 1 if prev is not None and (wk - prev).days == 7 else 1
            best_streak = max(best_streak, run)
            prev = wk

        totals = {
            "distance_m": sum(b["distance_m"] for b in out_buckets),
            "moving_s": sum(b["moving_s"] for b in out_buckets),
            "count": sum(b["count"] for b in out_buckets),
            "elevation_m": sum(b["elevation_m"] for b in out_buckets),
        }
        active_buckets = sum(1 for b in out_buckets if b["count"] > 0)
        return {
            "period": period,
            "sport": sport or "all",
            "buckets": out_buckets,
            "totals": totals,
            # Share of periods in the window with at least one activity (0–1).
            "consistency": round(active_buckets / len(out_buckets), 2),
            "all_time": dict(all_time),
            "longest": longest,
            "streak": {"current_weeks": current, "best_weeks": best_streak},
        }
