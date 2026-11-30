"use client";

import { FormEvent, useCallback, useEffect, useState } from "react";
import { Award, CheckCircle2, Circle, RefreshCw, Trash2 } from "lucide-react";
import {
  Bar,
  BarChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { personalApi, type AchievementsResponse, type PersonalProgress } from "@/lib/personal-api";

export function PersonalProgressView() {
  const [data, setData] = useState<PersonalProgress | null>(null);
  const [achievements, setAchievements] = useState<AchievementsResponse | null>(null);
  const [weight, setWeight] = useState("");
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    setError("");
    try {
      const [prog, ach] = await Promise.all([personalApi.progress(180), personalApi.achievements()]);
      setData(prog);
      setAchievements(ach);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => { void load(); }, [load]);

  async function addWeight(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const value = Number(weight);
    if (!Number.isFinite(value) || value < 20 || value > 350) {
      setError("Enter a weight between 20 and 350 kg.");
      return;
    }
    setSaving(true);
    setError("");
    setNotice("");
    try {
      await personalApi.addMeasurement({ metric: "weight", value, unit: "kg" });
      setWeight("");
      setNotice("Weight measurement saved.");
      await load();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setSaving(false);
    }
  }

  if (loading) {
    return <div className="space-y-4" aria-label="Loading progress"><div className="h-28 animate-pulse rounded-xl bg-[var(--surface-secondary)]" /><div className="h-64 animate-pulse rounded-xl bg-[var(--surface-secondary)]" /></div>;
  }

  return (
    <div className="space-y-5">
      <header>
        <h1 className="text-2xl font-semibold text-[var(--text)] sm:text-3xl">Your progress</h1>
        <p className="mt-1 text-sm text-[var(--text-secondary)]">Trends and records from activities you’ve logged.</p>
      </header>

      {error && (
        <div role="alert" className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-[var(--error)] bg-[var(--error-soft)] p-3 text-sm text-[var(--error)]">
          <span>{error}</span><Button variant="outline" size="sm" onClick={() => void load()}><RefreshCw aria-hidden="true" /> Retry</Button>
        </div>
      )}
      {notice && <p role="status" aria-live="polite" className="rounded-lg border border-[var(--success)] bg-[var(--success-soft)] p-3 text-sm text-[var(--success)]">{notice}</p>}

      {data && (
        <>
          <section aria-label="Progress summary" className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <Metric label="Workouts this week" value={`${data.consistency.this_week_sessions} / ${data.consistency.weekly_target}`} />
            <Metric label="Consistency" value={`${data.consistency.rate_pct}%`} />
            <Metric label="Activity time" value={`${data.totals.duration_minutes} min`} />
            <Metric label="Distance" value={`${data.totals.distance_km} km`} />
          </section>

          <div className="grid gap-5 lg:grid-cols-[minmax(0,1.4fr)_minmax(260px,0.6fr)]">
            <Card className="p-4 sm:p-5">
              <h2 className="font-semibold text-[var(--text)]">Weekly activity</h2>
              {data.weekly_series.length ? (
                <div className="mt-4 h-64 min-w-0" aria-label="Weekly workout totals chart">
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart data={data.weekly_series} margin={{ top: 8, right: 8, bottom: 4, left: -18 }}>
                      <CartesianGrid stroke="var(--border)" strokeDasharray="3 3" vertical={false} />
                      <XAxis dataKey="week_start" tickFormatter={(value: string) => value.slice(5)} tick={{ fill: "var(--text-muted)", fontSize: 11 }} />
                      <YAxis allowDecimals={false} tick={{ fill: "var(--text-muted)", fontSize: 11 }} />
                      <Tooltip
                        contentStyle={{ background: "var(--surface)", borderColor: "var(--border)", borderRadius: 8, color: "var(--text)" }}
                        labelFormatter={(value) => `Week of ${value}`}
                      />
                      <Bar dataKey="sessions" name="Activities" fill="var(--primary)" radius={[4, 4, 0, 0]} />
                    </BarChart>
                  </ResponsiveContainer>
                </div>
              ) : (
                <p className="mt-4 rounded-lg bg-[var(--background-secondary)] p-4 text-sm text-[var(--text-secondary)]">Log your first activity to start building a progress history.</p>
              )}
            </Card>

            <Card className="p-4 sm:p-5">
              <h2 className="font-semibold text-[var(--text)]">Record body weight</h2>
              <p className="mt-1 text-sm text-[var(--text-secondary)]">Private to your account.</p>
              <form className="mt-4 space-y-3" onSubmit={(e) => void addWeight(e)}>
                <label className="block space-y-1.5 text-sm font-medium text-[var(--text)]">
                  Weight (kg)
                  <Input name="weight_kg" type="number" min={20} max={350} step="0.1" inputMode="decimal" autoComplete="off" required value={weight} onChange={(e) => setWeight(e.target.value)} />
                </label>
                <Button type="submit" loading={saving}>Save measurement</Button>
              </form>
            </Card>
          </div>

          <section className="grid gap-5 lg:grid-cols-2">
            <Card className="p-4 sm:p-5">
              <h2 className="font-semibold text-[var(--text)]">Personal records</h2>
              {data.personal_records.length ? (
                <ul className="mt-3 divide-y divide-[var(--border)]">
                  {data.personal_records.map((record) => (
                    <li key={`${record.exercise_name}-${record.achieved_on}`} className="flex items-center justify-between gap-3 py-3">
                      <div className="min-w-0">
                        <p className="truncate text-sm font-medium text-[var(--text)]">{record.exercise_name}</p>
                        <p className="text-xs text-[var(--text-muted)]">{record.reps} reps · {record.achieved_on}</p>
                      </div>
                      <span className="shrink-0 text-sm font-semibold tabular-nums text-[var(--text)]">{record.weight_kg} kg</span>
                    </li>
                  ))}
                </ul>
              ) : <p className="mt-3 text-sm text-[var(--text-secondary)]">Log completed sets to see personal records.</p>}
            </Card>

            <Card className="p-4 sm:p-5">
              <h2 className="font-semibold text-[var(--text)]">Body measurements</h2>
              {data.measurements.length ? (
                <ul className="mt-3 divide-y divide-[var(--border)]">
                  {data.measurements.slice(0, 8).map((measurement) => (
                    <li key={measurement.id} className="flex items-center justify-between gap-3 py-3">
                      <div>
                        <p className="text-sm font-medium capitalize text-[var(--text)]">{measurement.metric.replaceAll("_", " ")}</p>
                        <p className="text-xs text-[var(--text-muted)]">{measurement.measured_on}</p>
                      </div>
                      <span className="flex items-center gap-2 text-sm tabular-nums text-[var(--text)]">
                        {measurement.value} {measurement.unit}
                        <button
                          type="button"
                          aria-label={`Delete ${measurement.metric} measurement`}
                          onClick={() => void personalApi.deleteMeasurement(measurement.id).then(load)}
                          className="text-[var(--text-muted)] hover:text-[var(--error)]"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                        </button>
                      </span>
                    </li>
                  ))}
                </ul>
              ) : <p className="mt-3 text-sm text-[var(--text-secondary)]">Measurements you record will appear here.</p>}
            </Card>
          </section>

          {achievements && (
            <Card className="p-4 sm:p-5">
              <div className="flex items-center justify-between">
                <h2 className="flex items-center gap-2 font-semibold text-[var(--text)]"><Award className="h-4 w-4 text-[var(--primary)]" aria-hidden="true" /> Goals & milestones</h2>
                <span className="text-xs font-medium text-[var(--text-muted)]">{achievements.earned_count} / {achievements.total_count} earned</span>
              </div>
              <div className="mt-3 grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
                {achievements.milestones.map((m) => (
                  <div key={m.key} className="flex items-start gap-2.5 rounded-lg border border-[var(--border)] p-3">
                    {m.earned ? <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-[var(--success)]" /> : <Circle className="mt-0.5 h-4 w-4 shrink-0 text-[var(--text-muted)]" />}
                    <div className="min-w-0">
                      <p className="text-sm font-medium text-[var(--text)]">{m.title}</p>
                      <p className="text-xs text-[var(--text-muted)]">{m.description}</p>
                      <p className="mt-1 text-xs tabular-nums text-[var(--text-secondary)]">{m.progress} / {m.target}</p>
                    </div>
                  </div>
                ))}
              </div>
            </Card>
          )}
        </>
      )}
    </div>
  );
}

function Metric({ label, value }: { label: string; value: string }) {
  return (
    <Card className="p-4">
      <p className="text-xs text-[var(--text-muted)]">{label}</p>
      <p className="mt-1 text-xl font-semibold tabular-nums text-[var(--text)]">{value}</p>
    </Card>
  );
}
