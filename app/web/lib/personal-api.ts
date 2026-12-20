import { memberRequest } from "@/lib/api";

export interface ReminderSettings {
  walk_reminder: boolean;
  step_goal_reminder: boolean;
  workout_reminder: boolean;
  hydration_reminder: boolean;
  walk_time: string;
  workout_time: string;
}

export interface PersonalProfile {
  user_id: string;
  display_name?: string | null;
  age?: number | null;
  gender?: string | null;
  activity_level: string;
  goal: string;
  experience: string;
  preferred_activities: string[];
  available_equipment: string[];
  preferred_days: number[];
  workout_days_per_week: number;
  workout_duration_minutes: number;
  weight_kg: number | null;
  height_cm: number | null;
  daily_step_goal: number;
  daily_water_goal_ml: number;
  daily_calorie_goal?: number | null;
  recommended_calories?: number | null;
  onboarding_completed: boolean;
  reminder_settings?: ReminderSettings;
  measurements_private: boolean;
  updated_at: string | null;
}

export interface PersonalPlanExercise {
  exercise_id?: string | null;
  name: string;
  sets: number;
  reps: string;
  rest_seconds: number;
  target_weight_kg?: number | null;
  note?: string | null;
}

export interface PersonalPlanDay {
  day_index: number;
  name: string;
  focus?: string | null;
  weekday?: number | null;
  exercises: PersonalPlanExercise[];
}

export interface PersonalPlan {
  id: string;
  user_id: string;
  title: string;
  description?: string | null;
  goal?: string | null;
  days: PersonalPlanDay[];
  is_archived: boolean;
  created_at: string;
  updated_at: string;
}

export interface PersonalActivity {
  id: string;
  activity_type: string;
  title: string;
  performed_on: string;
  started_at?: string;
  duration_seconds: number;
  distance_meters?: number | null;
  avg_pace_sec_per_km?: number | null;
  calories_kcal?: number | null;
  total_volume_kg: number;
  is_private?: boolean;
  metadata?: Record<string, unknown>;
  notes?: string | null;
  created_at: string;
}

export interface TimelineItem {
  id: string;
  kind: "activity" | "meal" | "water";
  timestamp: string;
  title: string;
  subtitle: string;
  calories?: number | null;
}

export interface PersonalHome {
  profile: PersonalProfile;
  today_workout: {
    plan_id: string;
    plan_title: string;
    day_name?: string | null;
    focus?: string | null;
    exercise_count: number;
    exercises: PersonalPlanExercise[];
  } | null;
  streak_days: number;
  weekly_sessions: number;
  weekly_target: number;
  weekly_duration_minutes: number;
  weekly_distance_km: number;
  today_summary?: {
    steps: number;
    step_goal: number;
    steps_source?: string | null;
    distance_km: number;
    calories_burned: number;
    active_minutes: number;
    workouts_completed: number;
    calories_consumed: number;
    calorie_goal: number;
    water_ml: number;
    water_goal_ml: number;
    summary_text: string;
  };
  timeline?: TimelineItem[];
  achievements_summary?: { earned_count: number; total_count: number };
  recent_activities: PersonalActivity[];
}

export interface PersonalProgress {
  days: number;
  consistency: {
    completed_sessions: number;
    planned_sessions: number;
    rate_pct: number;
    current_streak_days: number;
    longest_streak_days: number;
    this_week_sessions: number;
    weekly_target: number;
  };
  totals: {
    volume_kg: number;
    duration_minutes: number;
    distance_km: number;
    calories_kcal: number;
  };
  weekly_series: {
    week_start: string;
    sessions: number;
    volume_kg: number;
    duration_minutes: number;
    distance_km: number;
  }[];
  personal_records: {
    exercise_name: string;
    weight_kg: number;
    reps: number;
    estimated_1rm_kg: number;
    achieved_on: string;
  }[];
  measurements: { id: string; measured_on: string; metric: string; value: number; unit: string }[];
}

export interface FoodPhotoItem {
  name: string;
  grams: number;
  confidence: "high" | "medium" | "low";
  food: PersonalFoodItem | null;
  alternatives: PersonalFoodItem[];
}

export interface PersonalFoodItem {
  id: string;
  user_id?: string | null;
  is_custom: boolean;
  name: string;
  region: string;
  category: string;
  serving_label: string;
  serving_grams: number;
  unit_type: string;
  calories: number;
  protein_g: number;
  carbs_g: number;
  fat_g: number;
  fiber_g: number;
  source: string;
  is_estimated: boolean;
  /** Picture for the dish, chosen by the API from its name. */
  emoji?: string;
  image_data?: string | null;
}

export interface PersonalFoodLog {
  id: string;
  logged_on: string;
  meal_slot: "breakfast" | "lunch" | "dinner" | "snacks";
  food_item_id?: string | null;
  food_name: string;
  quantity: number;
  unit: string;
  calories: number;
  protein_g: number;
  carbs_g: number;
  fat_g: number;
  is_estimated: boolean;
  created_at: string;
}

export interface PersonalWaterLog {
  id: string;
  logged_on: string;
  amount_ml: number;
  created_at: string;
}

export interface PersonalNutritionDay {
  date: string;
  calorie_goal: number;
  calories_consumed: number;
  calories_remaining: number;
  macros: {
    protein_g: number;
    carbs_g: number;
    fat_g: number;
    protein_target_g: number;
    carbs_target_g: number;
    fat_target_g: number;
  };
  water: {
    consumed_ml: number;
    goal_ml: number;
    entries: PersonalWaterLog[];
  };
  meals: Record<"breakfast" | "lunch" | "dinner" | "snacks", PersonalFoodLog[]>;
  entries: PersonalFoodLog[];
  disclaimer: string;
}

export interface PersonalMealTemplate {
  id: string;
  name: string;
  meal_slot: "breakfast" | "lunch" | "dinner" | "snacks";
  total_calories: number;
  total_protein_g: number;
  total_carbs_g: number;
  total_fat_g: number;
  items: { food_item_id?: string; food_name: string; quantity: number; unit: string; calories: number; protein_g: number; carbs_g: number; fat_g: number }[];
}

export interface AchievementsResponse {
  earned_count: number;
  total_count: number;
  current_streak_days: number;
  longest_streak_days: number;
  milestones: { key: string; title: string; description: string; earned: boolean; progress: number; target: number }[];
}

/** Today's date in the user's own timezone (YYYY-MM-DD). `toISOString()` is UTC and is a day behind in India before 5:30 am. */
export function localDateKey(d: Date = new Date()): string {
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

export interface SponsoredOffer {
  id: string;
  partner_name: string;
  title: string;
  description: string | null;
  category: string;
  image_url: string | null;
  destination_url: string;
  price_label: string | null;
  coupon_code: string | null;
  disclosure: string;
}

export const shopApi = {
  offers: (category?: string) =>
    memberRequest<SponsoredOffer[]>(
      `/shop/offers${category ? `?category=${encodeURIComponent(category)}` : ""}`,
      "GET",
      undefined,
      "Couldn't load partner offers",
    ),
  click: (id: string) =>
    memberRequest<{ destination_url: string }>(`/shop/offers/${encodeURIComponent(id)}/click`, "POST", { platform: "web" }, "Couldn't open this offer"),
};

export interface GymInvite {
  id: string;
  gym_name: string;
  role: "member" | "trainer";
  message?: string | null;
}

export const personalApi = {
  gymInvites: async () =>
    (await memberRequest<{ items: GymInvite[] }>("/invitations/my-invites", "GET", undefined, "Couldn't load your invitations")).items,
  answerGymInvite: (id: string, accept: boolean) =>
    memberRequest(`/invitations/my-invites/${encodeURIComponent(id)}/${accept ? "accept" : "decline"}`, "POST", undefined, "Couldn't answer the invitation"),
  home: () => memberRequest<PersonalHome>("/personal/home", "GET", undefined, "Couldn't load your personal dashboard"),
  profile: () => memberRequest<PersonalProfile>("/personal/profile", "GET", undefined, "Couldn't load your fitness profile"),
  saveProfile: (data: Partial<Omit<PersonalProfile, "user_id" | "updated_at">>) =>
    memberRequest<PersonalProfile>("/personal/profile", "PUT", data, "Couldn't save your fitness profile"),
  plans: () => memberRequest<PersonalPlan[]>("/personal/plans", "GET", undefined, "Couldn't load your workouts"),
  createPlan: (data: { title: string; description?: string; goal?: string; days: PersonalPlanDay[] }) =>
    memberRequest<PersonalPlan>("/personal/plans", "POST", data, "Couldn't create your workout"),
  archivePlan: (id: string) =>
    memberRequest<{ status: string; id: string }>(`/personal/plans/${encodeURIComponent(id)}`, "DELETE", undefined, "Couldn't archive this workout"),
  activities: (days = 90) =>
    memberRequest<PersonalActivity[]>(`/personal/activities?days=${days}`, "GET", undefined, "Couldn't load your activity history"),
  logActivity: (data: {
    activity_type: string;
    title: string;
    duration_seconds: number;
    distance_meters?: number;
    calories_kcal?: number;
    is_private?: boolean;
    metadata?: Record<string, unknown>;
    notes?: string;
    sets?: { exercise_name: string; set_number: number; set_type?: string; reps: number; weight_kg: number }[];
  }) => memberRequest<PersonalActivity>("/personal/activities", "POST", data, "Couldn't save your activity"),
  updateActivity: (id: string, data: { title?: string; notes?: string; is_private?: boolean; clear_route?: boolean }) =>
    memberRequest<PersonalActivity>(`/personal/activities/${encodeURIComponent(id)}`, "PATCH", data, "Couldn't update activity"),
  deleteActivity: (id: string) =>
    memberRequest<{ status: string; id: string }>(`/personal/activities/${encodeURIComponent(id)}`, "DELETE", undefined, "Couldn't delete activity"),
  progress: (days = 30) =>
    memberRequest<PersonalProgress>(`/personal/progress?days=${days}`, "GET", undefined, "Couldn't load your progress"),
  achievements: () =>
    memberRequest<AchievementsResponse>("/personal/achievements", "GET", undefined, "Couldn't load achievements"),
  addMeasurement: (data: { metric: string; value: number; unit: string }) =>
    memberRequest<{ id: string; measured_on: string; metric: string; value: number; unit: string }>(
      "/personal/measurements",
      "POST",
      data,
      "Couldn't save your measurement",
    ),
  deleteMeasurement: (id: string) =>
    memberRequest<{ status: string }>(`/personal/measurements/${encodeURIComponent(id)}`, "DELETE", undefined, "Couldn't delete measurement"),
  foods: (params?: { search?: string; region?: string; custom_only?: boolean }) => {
    const q = new URLSearchParams();
    if (params?.search) q.set("search", params.search);
    if (params?.region) q.set("region", params.region);
    if (params?.custom_only) q.set("custom_only", "true");
    const qs = q.toString();
    return memberRequest<PersonalFoodItem[]>(`/personal/foods${qs ? `?${qs}` : ""}`, "GET", undefined, "Couldn't load foods");
  },
  createCustomFood: (data: {
    name: string;
    serving_label: string;
    calories: number;
    protein_g: number;
    carbs_g: number;
    fat_g: number;
  }) => memberRequest<PersonalFoodItem>("/personal/foods", "POST", data, "Couldn't save custom food"),
  meals: () => memberRequest<PersonalMealTemplate[]>("/personal/meals", "GET", undefined, "Couldn't load saved meals"),
  createMeal: (data: {
    name: string;
    meal_slot: "breakfast" | "lunch" | "dinner" | "snacks";
    items: { food_item_id?: string; food_name: string; quantity: number; unit: string; calories: number; protein_g: number; carbs_g: number; fat_g: number }[];
  }) => memberRequest<PersonalMealTemplate>("/personal/meals", "POST", data, "Couldn't save meal"),
  nutritionDay: (on?: string) =>
    memberRequest<PersonalNutritionDay>(`/personal/nutrition/day${on ? `?on=${encodeURIComponent(on)}` : ""}`, "GET", undefined, "Couldn't load nutrition"),
  nutritionTrends: (days = 14) =>
    memberRequest<{ days: number; avg_calories: number; avg_protein_g: number; daily_series: { date: string; calories: number; protein_g: number; water_ml: number }[] }>(
      `/personal/nutrition/trends?days=${days}`,
      "GET",
      undefined,
      "Couldn't load nutrition trends",
    ),
  calculateTargets: (data: {
    age: number;
    gender: "male" | "female" | "other" | "prefer_not_to_say";
    weight_kg: number;
    height_cm: number;
    activity_level: string;
    goal: string;
    save_to_profile?: boolean;
  }) =>
    memberRequest<{
      bmr_kcal: number;
      tdee_kcal: number;
      daily_calorie_target: number;
      protein_target_g: number;
      carbs_target_g: number;
      fat_target_g: number;
      disclaimer: string;
    }>("/personal/nutrition/calculate-targets", "POST", data, "Couldn't calculate calorie targets"),
  foodPhoto: (image_base64: string, mime_type = "image/jpeg") =>
    memberRequest<{ items: FoodPhotoItem[]; ai: boolean; notice: string | null }>(
      "/ai/food-photo", "POST", { image_base64, mime_type }, "Couldn't read that photo"),
  logFood: (data: {
    logged_on?: string;
    meal_slot: "breakfast" | "lunch" | "dinner" | "snacks";
    food_item_id?: string;
    food_name: string;
    quantity: number;
    unit: string;
    calories: number;
    protein_g: number;
    carbs_g: number;
    fat_g: number;
    is_estimated?: boolean;
    client_ref?: string;
  }) => memberRequest<PersonalFoodLog>("/personal/nutrition/food-logs", "POST", data, "Couldn't log food"),
  deleteFoodLog: (id: string) =>
    memberRequest<{ status: string }>(`/personal/nutrition/food-logs/${encodeURIComponent(id)}`, "DELETE", undefined, "Couldn't delete food entry"),
  logWater: (amount_ml: number, logged_on?: string) =>
    memberRequest<PersonalWaterLog>("/personal/nutrition/water", "POST", { amount_ml, logged_on, client_ref: `water-${Date.now()}` }, "Couldn't log water"),
  healthDaily: (days = 7) =>
    memberRequest<{ today_steps: number; average_steps: number; total_distance_meters: number; total_active_calories: number; days: { day: string; steps: number; source: string }[] }>(
      `/health/daily?days=${days}&today=${localDateKey()}`,
      "GET",
      undefined,
      "Couldn't load step summary",
    ),
  syncManualSteps: (day: string, steps: number) =>
    memberRequest("/health/daily", "PUT", {
      source: "manual",
      days: [{ day, steps, distance_meters: Math.round(steps * 0.74), active_calories: Math.round(steps * 0.04), active_minutes: Math.round(steps / 100) }],
    }, "Couldn't save steps"),
  joinGym: (code: string, message?: string) =>
    memberRequest<{ status: string; request_id?: string }>("/invitations/join-by-code", "POST", { code, message }, "Couldn't submit your gym request"),
};
