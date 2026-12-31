"""Pydantic schemas for the personal "six-pack" goal."""
from datetime import date
from typing import Literal, Optional

from pydantic import BaseModel, Field, model_validator


class PhysiqueGoalIn(BaseModel):
    target_date: date
    target_weight_kg: Optional[float] = Field(default=None, ge=30, le=300)
    runs_per_week: int = Field(ge=0, le=7)
    lifts_per_week: int = Field(ge=0, le=6)


class WeekDay(BaseModel):
    weekday: int = Field(ge=1, le=7)  # Monday = 1
    run: Optional[Literal["easy", "tempo", "intervals", "long"]] = None
    lift: Optional[Literal["push", "pull", "legs", "upper", "lower", "full"]] = None
    core: bool = False


class WeekPlanIn(BaseModel):
    days: list[WeekDay] = Field(min_length=7, max_length=7)

    @model_validator(mode="after")
    def _whole_week(self):
        if {d.weekday for d in self.days} != set(range(1, 8)):
            raise ValueError("Send each weekday once.")
        return self
