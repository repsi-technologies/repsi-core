"use client";

import { FormEvent, useCallback, useEffect, useState } from "react";
import { Archive, Dumbbell, Plus, RefreshCw } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { EmptyState } from "@/components/ui/empty-state";
import { personalApi, type PersonalActivity, type PersonalPlan } from "@/lib/personal-api";

const activityTypes = ["strength", "running", "walking", "cycling", "swimming", "yoga", "hiit", "sports", "custom"];

export function PersonalWorkouts() {
  const [plans, setPlans] = useState<PersonalPlan[]>([]);
  const [activities, setActivities] = useState<PersonalActivity[]>([]);
  const [loading, setLoading] = useState(true);
  const [savingPlan, setSavingPlan] = useState(false);
  const [savingActivity, setSavingActivity] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [title, setTitle] = useState("");
  const [exercise, setExercise] = useState("");
  const [sets, setSets] = useState(3);
  const [reps, setReps] = useState("8-12");
  const [activityType, setActivityType] = useState("strength");
  const [activityTitle, setActivityTitle] = useState("");
  const [durationMinutes, setDurationMinutes] = useState(30);
  const [distanceKm, setDistanceKm] = useState("");
  const [loggedExercise, setLoggedExercise] = useState("");
  const [loggedReps, setLoggedReps] = useState(8);
  const [loggedWeight, setLoggedWeight] = useState(0);

  const load = useCallback(async () => {
    setLoading(true);
    setError("");
    try {
      const [nextPlans, nextActivities] = await Promise.all([personalApi.plans(), personalApi.activities(90)]);
      setPlans(nextPlans);
      setActivities(nextActivities);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => { void load(); }, [load]);

  async function createPlan(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setSavingPlan(true);
    setError("");
    setNotice("");
    try {
      await personalApi.createPlan({
        title: title.trim(),
        days: [{
          day_index: 1,
          name: "Workout",
          exercises: exercise.trim() ? [{ name: exercise.trim(), sets, reps, rest_seconds: 60 }] : [],
        }],
      });
      setTitle("");
      setExercise("");
      setNotice("Workout saved.");
      await load();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setSavingPlan(false);
    }
  }

  async function logActivity(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setSavingActivity(true);
    setError("");
    setNotice("");
    try {
      await personalApi.logActivity({
        activity_type: activityType,
        title: activityTitle.trim(),
        duration_seconds: durationMinutes * 60,
        ...(Number(distanceKm) > 0 ? { distance_meters: Number(distanceKm) * 1000 } : {}),
        ...(activityType === "strength" && loggedExercise.trim()
          ? { sets: [{ exercise_name: loggedExercise.trim(), set_number: 1, reps: loggedReps, weight_kg: loggedWeight }] }
          : {}),
      });
      setActivityTitle("");
      setDistanceKm("");
      setLoggedExercise("");
      setNotice("Activity logged.");
      await load();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setSavingActivity(false);
    }
  }

  async function archivePlan(plan: PersonalPlan) {
    if (!window.confirm(`Archive “${plan.title}”?`)) return;
    setError("");
    setNotice("");
    try {
      await personalApi.archivePlan(plan.id);
      setNotice("Workout archived.");
      await load();
    } catch (e) {
      setError((e as Error).message);
    }
  }

  if (loading) {
    return <div className="space-y-4" aria-label="Loading workouts"><div className="h-24 animate-pulse rounded-xl bg-[var(--surface-secondary)]" /><div className="h-48 animate-pulse rounded-xl bg-[var(--surface-secondary)]" /></div>;
  }

  return (
    <div className="space-y-6">
      <header>
        <h1 className="text-2xl font-semibold text-[var(--text)] sm:text-3xl">Workouts & activities</h1>
        <p className="mt-1 text-sm text-[var(--text-secondary)]">Create a personal workout plan or record any activity you do.</p>
      </header>
      {error && <Notice message={error} onRetry={() => void load()} />}
      {notice && <p role="status" aria-live="polite" className="rounded-lg border border-[var(--success)] bg-[var(--success-soft)] p-3 text-sm text-[var(--success)]">{notice}</p>}

      <div className="grid gap-5 lg:grid-cols-2">
        <Card className="p-4 sm:p-5">
          <h2 className="flex items-center gap-2 font-semibold text-[var(--text)]"><Dumbbell className="h-4 w-4 text-[var(--primary)]" aria-hidden="true" />Create a workout</h2>
          <form className="mt-4 space-y-3" onSubmit={(e) => void createPlan(e)}>
            <Field label="Workout name">
              <Input required minLength={2} maxLength={150} autoComplete="off" value={title} onChange={(e) => setTitle(e.target.value)} placeholder="e.g. Full Body A…" />
            </Field>
            <Field label="First exercise (optional)">
              <Input maxLength={120} autoComplete="off" value={exercise} onChange={(e) => setExercise(e.target.value)} placeholder="e.g. Goblet squat…" />
            </Field>
            <div className="grid grid-cols-2 gap-3">
              <Field label="Sets">
                <Input type="number" min={1} max={20} value={sets} onChange={(e) => setSets(Number(e.target.value))} />
              </Field>
              <Field label="Reps">
                <Input maxLength={32} value={reps} onChange={(e) => setReps(e.target.value)} />
              </Field>
            </div>
            <Button type="submit" loading={savingPlan}><Plus aria-hidden="true" />Save workout</Button>
          </form>
        </Card>

        <Card className="p-4 sm:p-5">
          <h2 className="font-semibold text-[var(--text)]">Log an activity</h2>
          <form className="mt-4 space-y-3" onSubmit={(e) => void logActivity(e)}>
            <Field label="Activity type">
              <select value={activityType} onChange={(e) => setActivityType(e.target.value)} className={controlClass}>
                {activityTypes.map((type) => <option key={type} value={type}>{humanize(type)}</option>)}
              </select>
            </Field>
            <Field label="Activity name">
              <Input required maxLength={150} autoComplete="off" value={activityTitle} onChange={(e) => setActivityTitle(e.target.value)} placeholder="e.g. Evening walk…" />
            </Field>
            <div className="grid grid-cols-2 gap-3">
              <Field label="Duration (minutes)">
                <Input type="number" min={1} max={1440} required value={durationMinutes} onChange={(e) => setDurationMinutes(Number(e.target.value))} />
              </Field>
              <Field label="Distance (km, optional)">
                <Input type="number" min={0} max={500} step="0.01" inputMode="decimal" value={distanceKm} onChange={(e) => setDistanceKm(e.target.value)} />
              </Field>
            </div>
            {activityType === "strength" && (
              <div className="grid grid-cols-3 gap-3">
                <Field label="Exercise">
                  <Input maxLength={120} autoComplete="off" value={loggedExercise} onChange={(e) => setLoggedExercise(e.target.value)} />
                </Field>
                <Field label="Reps">
                  <Input type="number" min={0} max={500} value={loggedReps} onChange={(e) => setLoggedReps(Number(e.target.value))} />
                </Field>
                <Field label="Weight (kg)">
                  <Input type="number" min={0} max={1000} step="0.1" value={loggedWeight} onChange={(e) => setLoggedWeight(Number(e.target.value))} />
                </Field>
              </div>
            )}
            <Button type="submit" loading={savingActivity}>Save activity</Button>
          </form>
        </Card>
      </div>

      <section className="space-y-3">
        <h2 className="text-lg font-semibold text-[var(--text)]">Your workout plans</h2>
        {error ? null : plans.length ? (
          <div className="grid gap-3 md:grid-cols-2">
            {plans.map((plan) => (
              <Card key={plan.id} className="flex items-start justify-between gap-4 p-4">
                <div className="min-w-0">
                  <h3 className="truncate font-semibold text-[var(--text)]">{plan.title}</h3>
                  <p className="mt-1 text-sm text-[var(--text-secondary)]">{plan.days.length} {plan.days.length === 1 ? "day" : "days"} · {(plan.days[0]?.exercises || []).length} exercises in first day</p>
                  {plan.description && <p className="mt-1 break-words text-sm text-[var(--text-muted)]">{plan.description}</p>}
                </div>
                <Button aria-label={`Archive ${plan.title}`} title={`Archive ${plan.title}`} variant="ghost" size="icon-sm" onClick={() => void archivePlan(plan)}>
                  <Archive aria-hidden="true" />
                </Button>
              </Card>
            ))}
          </div>
        ) : (
          <EmptyState title="No workout plans yet" description="Create your first personal workout above. You can update or archive plans later." />
        )}
      </section>

      <section className="space-y-3">
        <h2 className="text-lg font-semibold text-[var(--text)]">Recent activity</h2>
        {error ? null : activities.length ? (
          <Card className="divide-y divide-[var(--border)] px-4">
            {activities.slice(0, 10).map((activity) => (
              <div key={activity.id} className="flex items-center justify-between gap-3 py-3">
                <div className="min-w-0">
                  <p className="truncate text-sm font-medium text-[var(--text)]">{activity.title}</p>
                  <p className="text-xs capitalize text-[var(--text-muted)]">{activity.activity_type} · {activity.performed_on}</p>
                </div>
                <span className="shrink-0 text-sm tabular-nums text-[var(--text-secondary)]">{Math.round(activity.duration_seconds / 60)} min</span>
              </div>
            ))}
          </Card>
        ) : (
          <p className="rounded-lg border border-dashed border-[var(--border-strong)] p-4 text-sm text-[var(--text-secondary)]">Logged workouts and activities will show here.</p>
        )}
      </section>
    </div>
  );
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return <label className="block space-y-1.5 text-sm font-medium text-[var(--text)]">{label}{children}</label>;
}

function Notice({ message, onRetry }: { message: string; onRetry: () => void }) {
  return (
    <div role="alert" className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-[var(--error)] bg-[var(--error-soft)] p-3 text-sm text-[var(--error)]">
      <span>{message}</span>
      <Button variant="outline" size="sm" onClick={onRetry}><RefreshCw aria-hidden="true" /> Retry loading</Button>
    </div>
  );
}

const controlClass = "h-10 w-full rounded-lg border border-[var(--border)] bg-[var(--surface)] px-3 text-sm text-[var(--text)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]";
const humanize = (value: string) => value.replaceAll("_", " ");
