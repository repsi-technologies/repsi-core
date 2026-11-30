"use client";

import { useCallback, useEffect, useState } from "react";
import Link from "next/link";
import {
  ArrowRight,
  Award,
  BrainCircuit,
  CalendarCheck,
  Droplets,
  Dumbbell,
  Flame,
  Footprints,
  RefreshCw,
  TrendingUp,
  Utensils,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { getAuthUser } from "@/lib/auth";
import { personalApi, type PersonalHome } from "@/lib/personal-api";

export default function IndependentDashboardPage() {
  const [home, setHome] = useState<PersonalHome | null>(null);
  const [name, setName] = useState("");
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(true);
  const [addingWater, setAddingWater] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    setError("");
    try {
      setHome(await personalApi.home());
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    setName(getAuthUser()?.name.trim().split(/\s+/)[0] || "");
    void load();
  }, [load]);

  async function quickWater() {
    setAddingWater(true);
    try {
      await personalApi.logWater(250);
      await load();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setAddingWater(false);
    }
  }

  if (loading) {
    return (
      <div className="space-y-5" aria-label="Loading personal fitness dashboard">
        <div className="h-8 w-56 animate-pulse rounded bg-[var(--surface-secondary)]" />
        <div className="h-36 animate-pulse rounded-xl bg-[var(--surface-secondary)]" />
        <div className="grid gap-3 sm:grid-cols-4">
          {Array.from({ length: 4 }, (_, i) => <div key={i} className="h-24 animate-pulse rounded-xl bg-[var(--surface-secondary)]" />)}
        </div>
      </div>
    );
  }

  if (error || !home) {
    return (
      <section role="alert" className="mx-auto max-w-xl rounded-xl border border-[var(--error)] bg-[var(--error-soft)] p-5">
        <h1 className="font-semibold text-[var(--text)]">Your fitness dashboard couldn’t load</h1>
        <p className="mt-1 text-sm text-[var(--text-secondary)]">{error || "Please try again."}</p>
        <Button className="mt-4" onClick={() => void load()}><RefreshCw aria-hidden="true" /> Retry</Button>
      </section>
    );
  }

  const workout = home.today_workout;
  const firstName = home.profile.display_name?.trim().split(/\s+/)[0] || name || "Athlete";
  const today = home.today_summary;
  const timeline = home.timeline || [];

  return (
    <div className="space-y-6">
      <header className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <p className="text-sm font-medium text-[var(--text-secondary)]">Your personal fitness space</p>
          <h1 className="mt-1 text-2xl font-semibold tracking-tight text-[var(--text)] sm:text-3xl">Welcome back, {firstName}</h1>
        </div>
        <div className="flex flex-wrap gap-2">
          <Button asChild size="sm">
            <Link href="/independent/activity"><Footprints className="h-4 w-4" aria-hidden="true" /> Start Walk / Run</Link>
          </Button>
          <Button asChild variant="outline" size="sm">
            <Link href="/independent/nutrition"><Utensils className="h-4 w-4" aria-hidden="true" /> Log Food</Link>
          </Button>
          <Button variant="outline" size="sm" loading={addingWater} onClick={() => void quickWater()}>
            <Droplets className="h-4 w-4" aria-hidden="true" /> +250 ml Water
          </Button>
        </div>
      </header>

      {home.profile.updated_at === null && (
        <Card className="flex flex-col gap-3 p-4 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <h2 className="font-semibold text-[var(--text)]">Personalize your training & calorie goals</h2>
            <p className="mt-1 text-sm text-[var(--text-secondary)]">Set your fitness goal, step target, and optional body stats to unlock tailored nutrition estimates.</p>
          </div>
          <Button asChild variant="outline"><Link href="/independent/onboarding">Set up profile <ArrowRight aria-hidden="true" /></Link></Button>
        </Card>
      )}

      {today && (
        <Card className="p-5">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h2 className="text-sm font-semibold uppercase tracking-wide text-[var(--text-muted)]">Today’s summary</h2>
            <span className="inline-flex items-center gap-1.5 rounded-full bg-[var(--primary-soft)] px-2.5 py-0.5 text-xs font-medium text-[var(--primary-dark)]">
              <Award className="h-3.5 w-3.5" aria-hidden="true" />
              {home.achievements_summary?.earned_count ?? 0}/{home.achievements_summary?.total_count ?? 7} milestones
            </span>
          </div>
          <p className="mt-2 text-sm text-[var(--text)]">{today.summary_text}</p>
          <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <ProgressTile label="Steps" value={`${today.steps.toLocaleString()} / ${today.step_goal.toLocaleString()}`} pct={(today.steps / Math.max(1, today.step_goal)) * 100} />
            <ProgressTile label="Active minutes" value={`${today.active_minutes} min`} pct={(today.active_minutes / 45) * 100} />
            <ProgressTile label="Calories consumed" value={`${today.calories_consumed} / ${today.calorie_goal} kcal`} pct={(today.calories_consumed / Math.max(1, today.calorie_goal)) * 100} />
            <ProgressTile label="Water intake" value={`${today.water_ml} / ${today.water_goal_ml} ml`} pct={(today.water_ml / Math.max(1, today.water_goal_ml)) * 100} />
          </div>
        </Card>
      )}

      <Card className="border-[var(--primary)]/30 p-5 sm:p-6">
        <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
          <div className="min-w-0">
            <h2 className="flex items-center gap-2 text-sm font-medium text-[var(--primary-dark)]">
              <Dumbbell className="h-4 w-4" aria-hidden="true" /> Today’s workout
            </h2>
            {workout ? (
              <>
                <h3 className="mt-2 text-xl font-semibold text-[var(--text)]">{workout.day_name || workout.plan_title}</h3>
                <p className="mt-1 text-sm text-[var(--text-secondary)]">
                  {workout.plan_title} · {workout.exercise_count} {workout.exercise_count === 1 ? "exercise" : "exercises"}
                  {workout.focus ? ` · ${workout.focus}` : ""}
                </p>
              </>
            ) : (
              <>
                <h3 className="mt-2 text-xl font-semibold text-[var(--text)]">Start with a workout that fits you</h3>
                <p className="mt-1 text-sm text-[var(--text-secondary)]">Create unlimited personal routines or log any gym/outdoor session.</p>
              </>
            )}
          </div>
          <Button asChild className="shrink-0">
            <Link href="/independent/workouts">
              {workout ? "Start workout" : "Create a workout"} <ArrowRight aria-hidden="true" />
            </Link>
          </Button>
        </div>
      </Card>

      <section aria-label="This week" className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <Metric icon={CalendarCheck} label="Workouts this week" value={`${home.weekly_sessions} / ${home.weekly_target}`} />
        <Metric icon={Flame} label="Active streak" value={`${home.streak_days} ${home.streak_days === 1 ? "day" : "days"}`} />
        <Metric icon={Footprints} label="Activity time" value={`${home.weekly_duration_minutes} min`} />
        <Metric icon={TrendingUp} label="Distance" value={`${home.weekly_distance_km} km`} />
      </section>

      <section className="grid gap-4 lg:grid-cols-[minmax(0,1.3fr)_minmax(280px,0.7fr)]">
        <Card className="p-5">
          <div className="flex items-center justify-between gap-3">
            <h2 className="font-semibold text-[var(--text)]">Unified daily timeline</h2>
            <Link href="/independent/progress" className="text-sm font-medium text-[var(--link)] hover:underline">View progress</Link>
          </div>
          {timeline.length ? (
            <ul className="mt-3 divide-y divide-[var(--border)]">
              {timeline.slice(0, 8).map((item) => (
                <li key={item.id} className="flex items-center justify-between gap-3 py-3">
                  <div className="min-w-0">
                    <p className="truncate text-sm font-medium text-[var(--text)]">{item.title}</p>
                    <p className="text-xs capitalize text-[var(--text-muted)]">{item.kind}</p>
                  </div>
                  <span className="shrink-0 text-sm tabular-nums text-[var(--text-secondary)]">{item.subtitle}</span>
                </li>
              ))}
            </ul>
          ) : home.recent_activities.length ? (
            <ul className="mt-3 divide-y divide-[var(--border)]">
              {home.recent_activities.slice(0, 5).map((activity) => (
                <li key={activity.id} className="flex items-center justify-between gap-3 py-3">
                  <div className="min-w-0">
                    <p className="truncate text-sm font-medium text-[var(--text)]">{activity.title}</p>
                    <p className="text-xs capitalize text-[var(--text-muted)]">{activity.activity_type} · {activity.performed_on}</p>
                  </div>
                  <span className="shrink-0 text-sm tabular-nums text-[var(--text-secondary)]">{Math.round(activity.duration_seconds / 60)} min</span>
                </li>
              ))}
            </ul>
          ) : (
            <p className="mt-3 rounded-lg bg-[var(--background-secondary)] p-4 text-sm text-[var(--text-secondary)]">Your walks, workouts, meals, and water logs will appear here together.</p>
          )}
        </Card>
        <Card className="p-5">
          <h2 className="font-semibold text-[var(--text)]">Make REPSI yours</h2>
          <p className="mt-2 text-sm text-[var(--text-secondary)]">Explore the exercise library, ask the AI coach, track Indian & home-cooked meals, or connect with a gym later.</p>
          <div className="mt-4 flex flex-wrap gap-2">
            <Button asChild variant="outline" size="sm"><Link href="/independent/ai-coach"><BrainCircuit className="h-4 w-4" aria-hidden="true" /> Ask AI Coach</Link></Button>
            <Button asChild variant="outline" size="sm"><Link href="/independent/exercises">Exercise Library</Link></Button>
            <Button asChild variant="outline" size="sm"><Link href="/independent/profile">Gym options</Link></Button>
          </div>
        </Card>
      </section>
    </div>
  );
}

function ProgressTile({ label, value, pct }: { label: string; value: string; pct: number }) {
  const clamped = Math.max(0, Math.min(100, Math.round(pct)));
  return (
    <div className="rounded-lg border border-[var(--border)] bg-[var(--background)] p-3">
      <p className="text-xs text-[var(--text-muted)]">{label}</p>
      <p className="mt-1 text-sm font-semibold tabular-nums text-[var(--text)]">{value}</p>
      <div className="mt-2 h-1.5 overflow-hidden rounded-full bg-[var(--surface-secondary)]">
        <div className="h-full rounded-full bg-[var(--primary)]" style={{ width: `${clamped}%` }} />
      </div>
    </div>
  );
}

function Metric({ icon: Icon, label, value }: { icon: typeof CalendarCheck; label: string; value: string }) {
  return (
    <Card className="flex min-w-0 items-center gap-3 p-4">
      <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-[var(--primary-soft)] text-[var(--primary)]">
        <Icon className="h-5 w-5" aria-hidden="true" />
      </span>
      <div className="min-w-0">
        <p className="truncate text-xs text-[var(--text-muted)]">{label}</p>
        <p className="truncate text-lg font-semibold tabular-nums text-[var(--text)]">{value}</p>
      </div>
    </Card>
  );
}
