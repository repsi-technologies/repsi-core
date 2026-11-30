"use client";

import { useCallback, useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { personalApi, type PersonalProfile } from "@/lib/personal-api";

const goals = [
  ["fat_loss", "Fat loss"],
  ["muscle_gain", "Muscle gain"],
  ["strength", "Strength"],
  ["general_fitness", "General fitness"],
  ["endurance", "Endurance"],
  ["weight_maintenance", "Weight maintenance"],
  ["flexibility", "Flexibility"],
  ["healthy_lifestyle", "Healthy lifestyle"],
] as const;
const activities = ["strength", "running", "walking", "cycling", "swimming", "yoga", "hiit", "sports"];
const equipmentOptions = ["bodyweight", "dumbbells", "barbell", "kettlebell", "resistance_bands", "full_gym"];
const weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

const defaultProfile: Partial<Omit<PersonalProfile, "user_id" | "updated_at">> = {
  goal: "general_fitness",
  experience: "beginner",
  activity_level: "moderately_active",
  preferred_activities: ["strength"],
  available_equipment: ["bodyweight"],
  preferred_days: [],
  workout_days_per_week: 3,
  workout_duration_minutes: 45,
  weight_kg: null,
  height_cm: null,
  daily_step_goal: 10000,
  onboarding_completed: true,
  measurements_private: true,
};

export function PersonalOnboarding() {
  const router = useRouter();
  const [profile, setProfile] = useState<PersonalProfile | null>(null);
  const [goal, setGoal] = useState(defaultProfile.goal || "general_fitness");
  const [experience, setExperience] = useState(defaultProfile.experience || "beginner");
  const [selectedActivities, setSelectedActivities] = useState<string[]>(defaultProfile.preferred_activities || ["strength"]);
  const [equipment, setEquipment] = useState<string[]>(defaultProfile.available_equipment || ["bodyweight"]);
  const [days, setDays] = useState<number[]>([]);
  const [frequency, setFrequency] = useState(defaultProfile.workout_days_per_week || 3);
  const [duration, setDuration] = useState(defaultProfile.workout_duration_minutes || 45);
  const [age, setAge] = useState("");
  const [gender, setGender] = useState("prefer_not_to_say");
  const [activityLevel, setActivityLevel] = useState("moderately_active");
  const [stepGoal, setStepGoal] = useState(10000);
  const [weight, setWeight] = useState("");
  const [height, setHeight] = useState("");
  const [privateMetrics, setPrivateMetrics] = useState(true);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  const load = useCallback(async () => {
    setLoading(true);
    setError("");
    try {
      const data = await personalApi.profile();
      setProfile(data);
      setGoal(data.goal);
      setExperience(data.experience);
      setActivityLevel(data.activity_level || "moderately_active");
      setGender(data.gender || "prefer_not_to_say");
      setAge(data.age ? String(data.age) : "");
      setStepGoal(data.daily_step_goal || 10000);
      setSelectedActivities(data.preferred_activities);
      setEquipment(data.available_equipment);
      setDays(data.preferred_days);
      setFrequency(data.workout_days_per_week);
      setDuration(data.workout_duration_minutes);
      setWeight(data.weight_kg === null ? "" : String(data.weight_kg));
      setHeight(data.height_cm === null ? "" : String(data.height_cm));
      setPrivateMetrics(data.measurements_private);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => { void load(); }, [load]);

  function formData(): Partial<Omit<PersonalProfile, "user_id" | "updated_at">> {
    return {
      goal,
      experience,
      activity_level: activityLevel,
      gender,
      age: age.trim() ? Number(age) : null,
      daily_step_goal: stepGoal,
      onboarding_completed: true,
      preferred_activities: selectedActivities.length ? selectedActivities : ["strength"],
      available_equipment: equipment.length ? equipment : ["bodyweight"],
      preferred_days: days,
      workout_days_per_week: frequency,
      workout_duration_minutes: duration,
      weight_kg: weight.trim() ? Number(weight) : null,
      height_cm: height.trim() ? Number(height) : null,
      measurements_private: privateMetrics,
    };
  }

  async function save(useDefaults = false) {
    setSaving(true);
    setError("");
    const data = useDefaults ? defaultProfile : formData();
    if (
      (!useDefaults && data.weight_kg != null && (!Number.isFinite(data.weight_kg) || data.weight_kg < 20 || data.weight_kg > 350)) ||
      (!useDefaults && data.height_cm != null && (!Number.isFinite(data.height_cm) || data.height_cm < 80 || data.height_cm > 260))
    ) {
      setError("Enter a valid weight (20–350 kg) and height (80–260 cm), or leave them blank.");
      setSaving(false);
      return;
    }

    try {
      const saved = await personalApi.saveProfile(data);
      setProfile(saved);
      router.replace("/independent");
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setSaving(false);
    }
  }

  if (loading) {
    return <div className="mx-auto h-72 max-w-3xl animate-pulse rounded-xl bg-[var(--surface-secondary)]" aria-label="Loading fitness profile" />;
  }

  return (
    <div className="mx-auto max-w-3xl space-y-5">
      <header>
        <p className="text-sm font-medium text-[var(--primary-dark)]">Your personal fitness space</p>
        <h1 className="mt-1 text-2xl font-semibold text-[var(--text)] sm:text-3xl">Set up your fitness profile</h1>
        <p className="mt-2 text-sm text-[var(--text-secondary)]">Choose what helps personalize your training. Optional details can be skipped and changed later.</p>
      </header>

      {error && (
        <div role="alert" className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-[var(--error)] bg-[var(--error-soft)] p-3 text-sm text-[var(--error)]">
          <span>{error}</span>
          <Button variant="outline" size="sm" onClick={() => void load()}>Retry loading</Button>
        </div>
      )}

      <Card className="space-y-6 p-4 sm:p-6">
        <Field label="Primary fitness goal">
          <select aria-label="Primary fitness goal" name="fitness_goal" autoComplete="off" value={goal} onChange={(e) => setGoal(e.target.value)} className={controlClass}>
            {goals.map(([value, label]) => <option key={value} value={value}>{label}</option>)}
          </select>
        </Field>

        <Field label="Training experience">
          <div role="group" aria-label="Training experience" className="grid grid-cols-3 gap-2">
            {(["beginner", "intermediate", "advanced"] as const).map((value) => (
              <Choice key={value} selected={experience === value} onClick={() => setExperience(value)}>{value}</Choice>
            ))}
          </div>
        </Field>

        <Field label="Activities you enjoy">
          <div role="group" aria-label="Activities you enjoy" className="flex flex-wrap gap-2">
            {activities.map((value) => (
              <Choice key={value} selected={selectedActivities.includes(value)} onClick={() => setSelectedActivities(toggle(selectedActivities, value))}>{humanize(value)}</Choice>
            ))}
          </div>
        </Field>

        <Field label="Equipment you can use">
          <div role="group" aria-label="Equipment you can use" className="flex flex-wrap gap-2">
            {equipmentOptions.map((value) => (
              <Choice key={value} selected={equipment.includes(value)} onClick={() => setEquipment(toggle(equipment, value))}>{humanize(value)}</Choice>
            ))}
          </div>
        </Field>

        <div className="grid gap-5 sm:grid-cols-2">
          <Field label="Workouts per week">
            <select aria-label="Workouts per week" name="workout_days_per_week" autoComplete="off" value={frequency} onChange={(e) => setFrequency(Number(e.target.value))} className={controlClass}>
              {[1, 2, 3, 4, 5, 6, 7].map((n) => <option key={n} value={n}>{n} {n === 1 ? "day" : "days"}</option>)}
            </select>
          </Field>
          <Field label="Preferred session length">
            <select aria-label="Preferred session length" name="workout_duration_minutes" autoComplete="off" value={duration} onChange={(e) => setDuration(Number(e.target.value))} className={controlClass}>
              {[15, 30, 45, 60, 75, 90, 120].map((n) => <option key={n} value={n}>{n} minutes</option>)}
            </select>
          </Field>
        </div>

        <Field label="Preferred workout days (optional)">
          <div role="group" aria-label="Preferred workout days" className="flex flex-wrap gap-2">
            {weekdays.map((label, index) => (
              <Choice key={label} selected={days.includes(index)} onClick={() => setDays(toggle(days, index))}>{label}</Choice>
            ))}
          </div>
        </Field>

        <section className="space-y-3 rounded-lg border border-[var(--border)] bg-[var(--background-secondary)] p-4" aria-labelledby="body-metrics-heading">
          <div>
            <h2 id="body-metrics-heading" className="text-sm font-semibold text-[var(--text)]">Optional body metrics</h2>
            <p className="mt-1 text-xs text-[var(--text-muted)]">Used only to show your own progress. Metrics are private by default.</p>
          </div>
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="Age (optional)">
              <Input aria-label="Age" name="age" type="number" min="13" max="110" autoComplete="off" value={age} onChange={(e) => setAge(e.target.value)} />
            </Field>
            <Field label="Daily step goal">
              <Input aria-label="Daily step goal" name="daily_step_goal" type="number" min="1000" max="50000" step="500" value={stepGoal} onChange={(e) => setStepGoal(Number(e.target.value) || 10000)} />
            </Field>
            <Field label="Weight (kg)">
              <Input aria-label="Weight (kg)" name="weight_kg" type="number" min="20" max="350" step="0.1" inputMode="decimal" autoComplete="off" value={weight} onChange={(e) => setWeight(e.target.value)} />
            </Field>
            <Field label="Height (cm)">
              <Input aria-label="Height (cm)" name="height_cm" type="number" min="80" max="260" step="0.1" inputMode="decimal" autoComplete="off" value={height} onChange={(e) => setHeight(e.target.value)} />
            </Field>
          </div>
          <label className="flex min-h-11 items-center gap-2 text-sm text-[var(--text)]">
            <input type="checkbox" name="measurements_private" checked={privateMetrics} onChange={(e) => setPrivateMetrics(e.target.checked)} className="h-4 w-4 accent-[var(--primary)]" />
            Keep body metrics private
          </label>
        </section>

        <div className="flex flex-col-reverse gap-3 border-t border-[var(--border)] pt-5 sm:flex-row sm:justify-between">
          <Button variant="outline" disabled={saving} onClick={() => void save(true)}>Skip optional details</Button>
          <Button loading={saving} onClick={() => void save()}>{profile?.updated_at ? "Save profile" : "Save and go to dashboard"}</Button>
        </div>
      </Card>
    </div>
  );
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div className="space-y-1.5">
      <p className="text-sm font-medium text-[var(--text)]">{label}</p>
      {children}
    </div>
  );
}

function Choice({ selected, onClick, children }: { selected: boolean; onClick: () => void; children: React.ReactNode }) {
  return (
    <button
      type="button"
      aria-pressed={selected}
      onClick={onClick}
      className={`min-h-11 rounded-full border px-3 text-sm font-medium capitalize transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)] ${
        selected
          ? "border-[var(--primary)] bg-[var(--primary-soft)] text-[var(--primary-dark)]"
          : "border-[var(--border)] bg-[var(--surface)] text-[var(--text-secondary)] hover:bg-[var(--surface-hover)]"
      }`}
    >
      {children}
    </button>
  );
}

function toggle<T>(values: T[], value: T): T[] {
  return values.includes(value) ? values.filter((item) => item !== value) : [...values, value];
}

function humanize(value: string) {
  return value.replaceAll("_", " ");
}

const controlClass = "h-10 w-full rounded-lg border border-[var(--border)] bg-[var(--surface)] px-3 text-sm text-[var(--text)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]";
