"use client";

import { FormEvent, useCallback, useEffect, useState } from "react";
import { Calculator, Droplets, Plus, RefreshCw, Search, Trash2, Utensils } from "lucide-react";
import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { BmiGauge } from "@/features/independent/bmi-gauge";
import { MealPhotoCapture } from "@/features/independent/meal-photo-capture";
import { localDateKey, personalApi, type PersonalFoodItem, type PersonalMealTemplate, type PersonalNutritionDay } from "@/lib/personal-api";

const SLOTS = ["breakfast", "lunch", "dinner", "snacks"] as const;
const REGIONS = [
  { key: "", label: "All Foods" },
  { key: "tamil_nadu", label: "Tamil Nadu" },
  { key: "kerala", label: "Kerala" },
  { key: "south_indian", label: "South Indian" },
  { key: "north_indian", label: "North Indian" },
  { key: "international", label: "Whole Foods" },
] as const;

function nextClientRef(prefix: string) {
  return `${prefix}-${Date.now()}`;
}

export default function IndependentNutritionPage() {
  const [selectedDate, setSelectedDate] = useState(() => localDateKey());
  const [day, setDay] = useState<PersonalNutritionDay | null>(null);
  const [foods, setFoods] = useState<PersonalFoodItem[]>([]);
  const [meals, setMeals] = useState<PersonalMealTemplate[]>([]);
  const [trends, setTrends] = useState<{ avg_calories: number; avg_protein_g: number; daily_series: { date: string; calories: number }[] } | null>(null);

  const [search, setSearch] = useState("");
  const [region, setRegion] = useState("");
  const [slot, setSlot] = useState<(typeof SLOTS)[number]>("breakfast");
  const [qtyByFood, setQtyByFood] = useState<Record<string, number>>({});

  // Custom food form
  const [cfName, setCfName] = useState("");
  const [cfServing, setCfServing] = useState("1 serving");
  const [cfCal, setCfCal] = useState("");
  const [cfPro, setCfPro] = useState("0");
  const [cfCarb, setCfCarb] = useState("0");
  const [cfFat, setCfFat] = useState("0");

  // Calculator state
  const [calcAge, setCalcAge] = useState(26);
  const [calcGender, setCalcGender] = useState<"male" | "female" | "other">("male");
  const [calcWeight, setCalcWeight] = useState(72);
  const [calcHeight, setCalcHeight] = useState(172);
  const [calcActivity, setCalcActivity] = useState("moderately_active");
  const [calcGoal, setCalcGoal] = useState("general_fitness");
  const [calcResult, setCalcResult] = useState<{ daily_calorie_target: number; bmr_kcal: number; tdee_kcal: number; protein_target_g: number; carbs_target_g: number; fat_target_g: number; disclaimer: string } | null>(null);

  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const loadAll = useCallback(async () => {
    setLoading(true);
    setError("");
    try {
      const [dayRes, foodsRes, mealsRes, trendsRes] = await Promise.all([
        personalApi.nutritionDay(selectedDate),
        personalApi.foods({ search: search || undefined, region: region || undefined }),
        personalApi.meals(),
        personalApi.nutritionTrends(14),
      ]);
      setDay(dayRes);
      setFoods(foodsRes);
      setMeals(mealsRes);
      setTrends(trendsRes);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setLoading(false);
    }
  }, [selectedDate, search, region]);

  useEffect(() => {
    void loadAll();
  }, [loadAll]);

  async function addFood(food: PersonalFoodItem) {
    const qty = qtyByFood[food.id] || 1;
    setBusy(true);
    setError("");
    try {
      await personalApi.logFood({
        logged_on: selectedDate,
        meal_slot: slot,
        food_item_id: food.id,
        food_name: food.name,
        quantity: qty,
        unit: food.unit_type,
        calories: Math.round(food.calories * qty * 10) / 10,
        protein_g: Math.round(food.protein_g * qty * 10) / 10,
        carbs_g: Math.round(food.carbs_g * qty * 10) / 10,
        fat_g: Math.round(food.fat_g * qty * 10) / 10,
        is_estimated: food.is_estimated,
        client_ref: nextClientRef("web-food"),
      });
      setNotice(`Added ${food.name} to ${slot}.`);
      await loadAll();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(false);
    }
  }

  async function createCustomFood(e: FormEvent) {
    e.preventDefault();
    if (!cfName.trim() || !Number(cfCal)) return;
    setBusy(true);
    setError("");
    try {
      const created = await personalApi.createCustomFood({
        name: cfName.trim(),
        serving_label: cfServing.trim() || "1 serving",
        calories: Number(cfCal),
        protein_g: Number(cfPro) || 0,
        carbs_g: Number(cfCarb) || 0,
        fat_g: Number(cfFat) || 0,
      });
      await addFood(created);
      setCfName("");
      setCfCal("");
      setNotice(`Saved custom food "${created.name}".`);
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  }

  async function runCalculator(saveToProfile: boolean) {
    setBusy(true);
    setError("");
    try {
      const res = await personalApi.calculateTargets({
        age: calcAge,
        gender: calcGender,
        weight_kg: calcWeight,
        height_cm: calcHeight,
        activity_level: calcActivity,
        goal: calcGoal,
        save_to_profile: saveToProfile,
      });
      setCalcResult(res);
      if (saveToProfile) {
        setNotice(`Updated daily target to ${res.daily_calorie_target} kcal.`);
        await loadAll();
      }
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(false);
    }
  }

  if (loading && !day) {
    return <div className="h-72 animate-pulse rounded-xl bg-[var(--surface-secondary)]" aria-label="Loading nutrition tracker" />;
  }

  return (
    <div className="space-y-6">
      <header className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-2xl font-semibold text-[var(--text)] sm:text-3xl">Nutrition & Calories</h1>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">Search Indian, South Indian, and whole foods, log meals, and track hydration — 100% free.</p>
        </div>
        <div className="flex items-center gap-2">
          <label className="text-sm font-medium text-[var(--text)]">
            Date{" "}
            <Input type="date" value={selectedDate} onChange={(e) => setSelectedDate(e.target.value)} className="ml-1 inline-block w-auto" />
          </label>
        </div>
      </header>

      {error && (
        <div role="alert" className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-[var(--error)] bg-[var(--error-soft)] p-3 text-sm text-[var(--error)]">
          <span>{error}</span>
          <Button variant="outline" size="sm" onClick={() => void loadAll()}><RefreshCw aria-hidden="true" /> Retry</Button>
        </div>
      )}
      {notice && <p role="status" aria-live="polite" className="rounded-lg border border-[var(--success)] bg-[var(--success-soft)] p-3 text-sm text-[var(--success)]">{notice}</p>}

      {day && (
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          <Card className="p-4">
            <p className="text-xs text-[var(--text-muted)]">Calories consumed</p>
            <p className="mt-1 text-xl font-semibold tabular-nums text-[var(--text)]">{day.calories_consumed} / {day.calorie_goal} kcal</p>
            <p className="mt-1 text-xs text-[var(--text-secondary)]">
              {day.calories_remaining >= 0 ? `${day.calories_remaining} kcal remaining` : `${Math.abs(day.calories_remaining)} kcal over target`}
            </p>
          </Card>
          <Card className="p-4">
            <p className="text-xs text-[var(--text-muted)]">Protein</p>
            <p className="mt-1 text-xl font-semibold tabular-nums text-[var(--text)]">{day.macros.protein_g} / {day.macros.protein_target_g} g</p>
          </Card>
          <Card className="p-4">
            <p className="text-xs text-[var(--text-muted)]">Carbs & Fat</p>
            <p className="mt-1 text-sm font-semibold tabular-nums text-[var(--text)]">
              {day.macros.carbs_g}g C · {day.macros.fat_g}g F
            </p>
            <p className="mt-1 text-xs text-[var(--text-muted)]">Targets: {day.macros.carbs_target_g}g C · {day.macros.fat_target_g}g F</p>
          </Card>
          <Card className="p-4">
            <div className="flex items-center justify-between">
              <p className="text-xs text-[var(--text-muted)]">Water intake</p>
              <Droplets className="h-4 w-4 text-[var(--primary)]" aria-hidden="true" />
            </div>
            <p className="mt-1 text-xl font-semibold tabular-nums text-[var(--text)]">{day.water.consumed_ml} / {day.water.goal_ml} ml</p>
            <div className="mt-2 flex gap-1.5">
              {[150, 250, 500].map((ml) => (
                <Button key={ml} size="sm" variant="outline" disabled={busy} onClick={() => void personalApi.logWater(ml, selectedDate).then(loadAll)}>
                  +{ml}ml
                </Button>
              ))}
            </div>
          </Card>
        </div>
      )}

      <div className="grid gap-6 lg:grid-cols-[minmax(0,1.2fr)_minmax(320px,0.8fr)]">
        {/* Food Search & Indian Database */}
        <Card className="p-5 space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h2 className="flex items-center gap-2 font-semibold text-[var(--text)]"><Utensils className="h-4 w-4 text-[var(--primary)]" aria-hidden="true" /> Food database</h2>
            <select aria-label="Meal slot" value={slot} onChange={(e) => setSlot(e.target.value as (typeof SLOTS)[number])} className="h-9 rounded-lg border border-[var(--border)] bg-[var(--surface)] px-2.5 text-sm capitalize text-[var(--text)]">
              {SLOTS.map((s) => <option key={s} value={s}>{s}</option>)}
            </select>
          </div>
          <MealPhotoCapture
            slot={slot}
            loggedOn={selectedDate}
            onLogged={async (msg) => {
              setNotice(msg);
              await loadAll();
            }}
          />
          <div className="relative">
            <Search className="absolute left-3 top-2.5 h-4 w-4 text-[var(--text-muted)]" aria-hidden="true" />
            <Input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Search Idli, Dosa, Pongal, Sambar, Chapati, Chicken…" className="pl-9" />
          </div>
          <div className="flex flex-wrap gap-1.5">
            {REGIONS.map((r) => (
              <button
                key={r.key || "all"}
                type="button"
                onClick={() => setRegion(r.key)}
                className={`rounded-full border px-3 py-1 text-xs font-medium transition-colors ${region === r.key ? "border-[var(--primary)] bg-[var(--primary-soft)] text-[var(--primary-dark)]" : "border-[var(--border)] text-[var(--text-secondary)] hover:bg-[var(--surface-hover)]"}`}
              >
                {r.label}
              </button>
            ))}
          </div>
          <ul className="max-h-96 divide-y divide-[var(--border)] overflow-y-auto">
            {foods.map((food) => (
              <li key={food.id} className="flex flex-wrap items-center justify-between gap-3 py-2.5">
                <span aria-hidden="true" className="grid h-10 w-10 shrink-0 place-items-center rounded-xl bg-[var(--primary-soft)] text-xl">
                  {food.emoji ?? "🍽️"}
                </span>
                <div className="min-w-0 flex-1">
                  <p className="truncate text-sm font-medium text-[var(--text)]">{food.name}</p>
                  <p className="text-xs text-[var(--text-muted)]">
                    {food.serving_label} · {food.calories} kcal · {food.protein_g}g P · {food.carbs_g}g C · {food.fat_g}g F
                    {food.is_estimated ? " (Est.)" : ""}
                  </p>
                </div>
                <div className="flex items-center gap-2">
                  <Input
                    type="number"
                    min={0.25}
                    max={20}
                    step={0.5}
                    aria-label={`Quantity for ${food.name}`}
                    value={qtyByFood[food.id] ?? 1}
                    onChange={(e) => setQtyByFood((prev) => ({ ...prev, [food.id]: Number(e.target.value) || 1 }))}
                    className="h-8 w-16 text-center"
                  />
                  <Button size="sm" disabled={busy} onClick={() => void addFood(food)}><Plus className="h-3.5 w-3.5" aria-hidden="true" /> Add</Button>
                </div>
              </li>
            ))}
          </ul>
        </Card>

        {/* Food Diary for Selected Day */}
        <Card className="p-5 space-y-4">
          <h2 className="font-semibold text-[var(--text)]">Food diary ({selectedDate})</h2>
          {day && SLOTS.map((s) => {
            const items = day.meals[s] || [];
            return (
              <div key={s} className="rounded-lg border border-[var(--border)] p-3">
                <div className="flex items-center justify-between">
                  <h3 className="text-sm font-semibold capitalize text-[var(--text)]">{s}</h3>
                  <span className="text-xs tabular-nums text-[var(--text-muted)]">
                    {Math.round(items.reduce((acc, i) => acc + i.calories, 0))} kcal
                  </span>
                </div>
                {items.length === 0 ? (
                  <p className="mt-1 text-xs text-[var(--text-muted)]">No entries yet.</p>
                ) : (
                  <ul className="mt-2 space-y-1.5">
                    {items.map((entry) => (
                      <li key={entry.id} className="flex items-center justify-between gap-2 text-xs">
                        <span className="truncate text-[var(--text)]">
                          {entry.food_name} ({entry.quantity} {entry.unit}) — {Math.round(entry.calories)} kcal
                        </span>
                        <button
                          type="button"
                          aria-label={`Delete ${entry.food_name}`}
                          onClick={() => void personalApi.deleteFoodLog(entry.id).then(loadAll)}
                          className="text-[var(--text-muted)] hover:text-[var(--error)]"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                        </button>
                      </li>
                    ))}
                  </ul>
                )}
              </div>
            );
          })}

          {meals.length > 0 && (
            <div className="space-y-2 border-t border-[var(--border)] pt-3">
              <h3 className="text-xs font-semibold uppercase tracking-wide text-[var(--text-muted)]">Saved meals</h3>
              <div className="flex flex-wrap gap-2">
                {meals.map((m) => (
                  <Button
                    key={m.id}
                    size="sm"
                    variant="outline"
                    onClick={() =>
                      void personalApi
                        .logFood({
                          logged_on: selectedDate,
                          meal_slot: m.meal_slot,
                          food_name: m.name,
                          quantity: 1,
                          unit: "meal",
                          calories: m.total_calories,
                          protein_g: m.total_protein_g,
                          carbs_g: m.total_carbs_g,
                          fat_g: m.total_fat_g,
                        })
                        .then(loadAll)
                    }
                  >
                    + {m.name} ({Math.round(m.total_calories)} kcal)
                  </Button>
                ))}
              </div>
            </div>
          )}
        </Card>
      </div>

      <div className="grid gap-6 lg:grid-cols-2">
        {/* Custom food creation */}
        <Card className="p-5">
          <h2 className="font-semibold text-[var(--text)]">Add custom food</h2>
          <form onSubmit={(e) => void createCustomFood(e)} className="mt-3 grid gap-3 sm:grid-cols-2">
            <Input required placeholder="Food name (e.g. Home Sambar Rice)" value={cfName} onChange={(e) => setCfName(e.target.value)} />
            <Input placeholder="Serving size (e.g. 1 bowl)" value={cfServing} onChange={(e) => setCfServing(e.target.value)} />
            <Input required type="number" min={0} placeholder="Calories (kcal)" value={cfCal} onChange={(e) => setCfCal(e.target.value)} />
            <Input type="number" min={0} placeholder="Protein (g)" value={cfPro} onChange={(e) => setCfPro(e.target.value)} />
            <Input type="number" min={0} placeholder="Carbs (g)" value={cfCarb} onChange={(e) => setCfCarb(e.target.value)} />
            <Input type="number" min={0} placeholder="Fat (g)" value={cfFat} onChange={(e) => setCfFat(e.target.value)} />
            <Button type="submit" loading={busy} className="sm:col-span-2">Save custom food & log</Button>
          </form>
        </Card>

        {/* Mifflin-St Jeor Calorie Calculator */}
        <Card className="p-5 space-y-3">
          <h2 className="flex items-center gap-2 font-semibold text-[var(--text)]"><Calculator className="h-4 w-4 text-[var(--primary)]" aria-hidden="true" /> Calorie, macro & BMI calculator</h2>
          <p className="text-xs text-[var(--text-muted)]">Mifflin-St Jeor estimate. General fitness guidance only, not medical advice.</p>
          <div className="grid grid-cols-3 gap-2">
            <Input type="number" min={13} max={110} aria-label="Age" value={calcAge} onChange={(e) => setCalcAge(Number(e.target.value))} placeholder="Age" />
            <Input type="number" min={20} max={350} aria-label="Weight kg" value={calcWeight} onChange={(e) => setCalcWeight(Number(e.target.value))} placeholder="Weight kg" />
            <Input type="number" min={80} max={260} aria-label="Height cm" value={calcHeight} onChange={(e) => setCalcHeight(Number(e.target.value))} placeholder="Height cm" />
          </div>
          <BmiGauge weightKg={calcWeight} heightCm={calcHeight} />
          <div className="grid grid-cols-3 gap-2">
            <select aria-label="Gender" value={calcGender} onChange={(e) => setCalcGender(e.target.value as "male" | "female" | "other")} className="h-9 rounded-lg border border-[var(--border)] bg-[var(--surface)] px-2 text-xs text-[var(--text)]">
              <option value="male">Male</option>
              <option value="female">Female</option>
              <option value="other">Other</option>
            </select>
            <select aria-label="Activity level" value={calcActivity} onChange={(e) => setCalcActivity(e.target.value)} className="h-9 rounded-lg border border-[var(--border)] bg-[var(--surface)] px-2 text-xs text-[var(--text)]">
              <option value="sedentary">Sedentary</option>
              <option value="lightly_active">Lightly active</option>
              <option value="moderately_active">Moderately active</option>
              <option value="very_active">Very active</option>
            </select>
            <select aria-label="Fitness goal" value={calcGoal} onChange={(e) => setCalcGoal(e.target.value)} className="h-9 rounded-lg border border-[var(--border)] bg-[var(--surface)] px-2 text-xs text-[var(--text)]">
              <option value="fat_loss">Fat loss</option>
              <option value="muscle_gain">Muscle gain</option>
              <option value="general_fitness">Maintain</option>
            </select>
          </div>
          <div className="flex gap-2">
            <Button type="button" variant="outline" size="sm" disabled={busy} onClick={() => void runCalculator(false)}>Calculate</Button>
            <Button type="button" size="sm" disabled={busy} onClick={() => void runCalculator(true)}>Save as my daily goal</Button>
          </div>
          {calcResult && (
            <div className="rounded-lg bg-[var(--primary-soft)] p-3 text-xs text-[var(--text)]">
              <p className="font-semibold text-[var(--primary-dark)]">Target: {calcResult.daily_calorie_target} kcal/day (BMR {calcResult.bmr_kcal} · TDEE {calcResult.tdee_kcal})</p>
              <p className="mt-1">Protein {calcResult.protein_target_g}g · Carbs {calcResult.carbs_target_g}g · Fat {calcResult.fat_target_g}g</p>
            </div>
          )}
        </Card>
      </div>

      {trends && trends.daily_series.length > 0 && (
        <Card className="p-5">
          <h2 className="font-semibold text-[var(--text)]">14-day calorie trend</h2>
          <p className="mt-1 text-xs text-[var(--text-muted)]">Average: {trends.avg_calories} kcal/day · {trends.avg_protein_g} g protein/day</p>
          <div className="mt-4 h-56 min-w-0">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={trends.daily_series} margin={{ top: 8, right: 8, bottom: 4, left: -18 }}>
                <CartesianGrid stroke="var(--border)" strokeDasharray="3 3" vertical={false} />
                <XAxis dataKey="date" tickFormatter={(v: string) => v.slice(5)} tick={{ fill: "var(--text-muted)", fontSize: 11 }} />
                <YAxis tick={{ fill: "var(--text-muted)", fontSize: 11 }} />
                <Tooltip contentStyle={{ background: "var(--surface)", borderColor: "var(--border)", borderRadius: 8, color: "var(--text)" }} />
                <Bar dataKey="calories" name="Calories" fill="var(--primary)" radius={[4, 4, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </Card>
      )}
    </div>
  );
}
