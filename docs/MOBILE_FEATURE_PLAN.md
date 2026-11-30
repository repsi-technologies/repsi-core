# REPSI Mobile App — Unified Gym + Independent Fitness Feature Plan

## 1. Current Functionality (Audit Summary)

### Backend (`app/api`)
- **Authentication & Identity (`app/api/v1/auth.py`, `app/services/auth.py`, `app/models/user.py`, `app/models/auth.py`):**
  - Supports WhatsApp OTP (`/auth/otp/request`, `/auth/otp/verify`), Google OAuth (`/auth/google`), Email/Password (`/auth/login`), Signup (`/auth/signup`), and Refresh-token rotation (`/auth/refresh`) backed by `AuthSession` and `AuthIdentity`.
  - OTP service (`app/services/otp.py`) already enforces resend cooldown, expiration, attempt limits, and IP/subject rate limits.
  - `AuthService.attach_verified_records(user)` links existing gym `Member` / `Trainer` / `WorkspaceMember` records when verified email/phone match.
  - `get_current_tenant` (`app/middleware/tenant.py`) already falls back to `TenantContext(workspace_id="", user_id=user_id, role=role or "USER")` when a user belongs to no active workspace.
- **Workspaces & Invitations (`app/api/v1/workspaces.py`, `app/api/v1/invitations.py`):**
  - Multi-workspace listing (`/workspaces`) and token-based invitation verification/acceptance (`/invitations/verify`, `/invitations/accept`).
- **Fitness & Health (`app/api/v1/fitness.py`, `app/services/fitness.py`, `app/api/v1/coaching.py`, `app/api/v1/health.py`):**
  - Global exercise library (`Exercise` with `scope_key="global"`), curated workout templates (`DEFAULT_WORKOUT_TEMPLATES`), gym-assigned programs/sessions/set logs, body measurements, assessments, progress analytics (`/fitness/members/{id}/progress`), `MemberGoal`, and Health Connect daily sync (`HealthDailyActivity` via `/health/daily`).
- **AI (`app/api/v1/ai.py`, `app/services/ai_core.py`, `app/services/ai_features.py`):**
  - Gemini HTTP client with `AiResponseCache`, `AiUsageLog`, `BILLABLE_STATUSES`, daily person/workspace/global limits, per-minute rate limits, PII scrubbing (`scrub_pii`), and deterministic rule-based fallbacks.

### Mobile (`app/mobile`)
- **Auth & Routing:** `LoginView` (WhatsApp OTP, Google, Email), `CompleteProfileView`, `VerifyOtpView`, `AuthProvider`, `ApiClient` with token refresh interceptor, `SecureStorageService` (`FlutterSecureStorage` + `SharedPreferences`), `AppRouter` (`go_router`).
- **Member Shell (`MemberShellView`):** Currently 5 tabs: Home, Workout, Activity, Chat, More.
- **Workouts & Coaching:** `WorkoutPlanView` (assigned program + goal suggestion + workout splits), `WorkoutRunnerView` (timer + rest countdown, local-only without server logging), `ExerciseLibraryView`, `GoalSetupView`, `MyTrainerView`, `QrAttendanceView`, `TrainerChatView`, `HealthNotifier`.
- **AI:** `AiWorkoutCoachView` + `AiCoachNotifier` calling `/ai/workout/suggest` and `/ai/diet/suggest`.

---

## 2. Missing Functionality & Gaps

1. **No Independent User Context in Backend Auth:**
   - `User` lacks `fitness_mode` / personal fitness profile; `describe_user` routes workspace-less users to `/onboarding` (gym-owner wizard) instead of independent fitness mode.
2. **Fitness, Coaching, Health & AI Blocked Without `workspace_id`:**
   - `FitnessActor` and `CoachingService` raise `403 "Workspace context required."` when `workspace_id == ""`.
   - `ai_context` raises `400 "Open a gym workspace to use REPSI AI."` and `require_feature(...)` fails without a workspace.
   - `HealthDailyActivity` filters strictly by `workspace_id == tenant.workspace_id`, so health sync fails or disappears when an independent user later joins a gym.
3. **Personal Data Preservation Across Gym Join/Switch:**
   - Gym-owned models (`Member`, `WorkoutAssignment`, `WorkoutSession`, `BodyMeasurement`, `MemberGoal`) require a gym `workspace_id` and `member_id`. Storing personal workouts/activities/measurements/goals solely under a gym `workspace_id` risks losing or fragmenting history when an independent user joins or switches gyms.
4. **Unified Mobile Shell & Screens:**
   - `MemberShellView` tab 4 is `TrainerChatView` (fails/irrelevant for independent users) instead of **AI Coach**, and tab 3 (`MemberActivityView`) lacks workout consistency, personal records, volume, weight/measurements charts, and 30/90/180-day toggles.
   - Missing independent fitness onboarding (fitness goal, experience, preferred activities, equipment, days/week, duration, optional body weight).
   - Missing unified custom workout builder, strength set/rep/weight logging with previous-session comparison, multi-activity logging (Strength, Running, Walking, Cycling, Swimming, Yoga, HIIT, Sports, Custom), and offline-first workout queue with `client_ref` idempotency.
   - Missing gym discovery/joining (QR scan / invite code / join request) and context switching in Profile.
5. **AI Optimization Gaps:**
   - Missing monthly per-user quota tracking, workout/progress Q&A & exercise substitution endpoint (`/ai/coach/ask`), and pre-computed compact fitness context (volume, consistency, PRs) for Gemini.

---

## 3. Target Architecture

### Unified Identity & Account Context
- **One User Account (`users`):** Authenticated via WhatsApp OTP, Google Sign-In, or Email/Password.
- **User Context:**
  - `User.fitness_mode`: `NULL | "independent"`. Set via `SignupRequest.account_type == "independent"` or `POST /auth/independent/activate`.
  - When a user has active `WorkspaceMember` rows, they can belong to one or more gyms (`OWNER`, `ADMIN`, `MANAGER`, `TRAINER`, `STAFF`, `USER`) and switch active workspace (`POST /auth/switch-workspace`) or view personal fitness mode without creating duplicate accounts.
  - When a user has no workspace and `fitness_mode == "independent"`, `describe_user` returns `onboarding_required=False, next_path="/independent"`.

### Personal Fitness Scope (Preserving Workspace Isolation)
- All gym-owned tables (`members`, `memberships`, `payments`, `invoices`, `attendance`, `workout_assignments`, `trainer_clients`, etc.) keep `workspace_id NOT NULL` and strict `TenantContext` isolation.
- Personal user-owned tables are keyed directly by `user_id` (`ForeignKey("users.id", ondelete="CASCADE")`), never tied to a single gym `workspace_id`:
  - `personal_fitness_profiles` (goal, experience, preferred activities, equipment, days/week, workout duration, privacy defaults, optional height/weight)
  - `personal_workout_plans` (custom or saved routines as JSON days/items)
  - `personal_activity_sessions` (unified strength + multi-activity logs: `activity_type`, `title`, `started_at`, `completed_at`, `duration_seconds`, `distance_meters`, `laps`, `avg_speed_kmh`, `avg_pace_sec_per_km`, `session_type`, `calories`, `total_volume_kg`, `notes`, `sets_json`, `client_ref` unique per `(user_id, client_ref)` for idempotent offline sync)
  - `personal_measurements` (date, metric, value, unit, notes, voided_at — private to `user_id`)
- **Health Connect (`health_daily_activity`):** Store personal scope when `workspace_id == ""` (`"personal"`), and query by `user_id` (deduping by `(day, source)`) so steps/activity remain continuous before and after joining a gym.
- **Gym Join Preservation:** When an independent user joins a gym (via invitation token or approved gym join request), their `user_id` stays unchanged; all personal workouts, multi-activity history, personal records, body measurements, fitness goals, and Health Connect history remain accessible alongside their new gym's assigned workouts, trainer chat, and QR attendance.

---

## 4. Database Changes (Additive Only via `app/core/migrations.py`)

1. **`users` table:** Add `fitness_mode VARCHAR(32)` (nullable).
2. **`personal_fitness_profiles` table:** `id`, `user_id` (unique FK -> `users.id`), `goal`, `experience`, `preferred_activities` (JSON text), `available_equipment` (JSON text), `preferred_days` (JSON text), `workout_days_per_week`, `workout_duration_minutes`, `weight_kg` (nullable), `height_cm` (nullable), `measurements_private` (bool default true), `created_at`, `updated_at`.
3. **`personal_workout_plans` table:** `id`, `user_id` (FK -> `users.id`), `title`, `description`, `goal`, `days_json` (JSON text), `is_archived` (bool), `client_ref` (nullable), `created_at`, `updated_at`. Unique `(user_id, client_ref)`.
4. **`personal_activity_sessions` table:** `id`, `user_id` (FK -> `users.id`), `plan_id` (nullable), `assignment_id` (nullable), `activity_type` (`strength|running|walking|cycling|swimming|yoga|hiit|sports|custom`), `title`, `performed_on` (date), `started_at`, `completed_at`, `duration_seconds`, `distance_meters`, `laps`, `avg_speed_kmh`, `avg_pace_sec_per_km`, `session_type`, `calories_kcal`, `total_volume_kg`, `sets_json`, `metadata_json`, `notes`, `client_ref` (nullable), `created_at`, `updated_at`. Unique `(user_id, client_ref)` + index `(user_id, performed_on)`.
5. **`personal_measurements` table:** `id`, `user_id` (FK -> `users.id`), `measured_on` (date), `metric`, `value`, `unit`, `notes`, `voided_at`, `created_at`, `updated_at`. Index `(user_id, metric, measured_on)`.
6. **`gym_join_requests` table:** `id`, `workspace_id` (FK -> `workspaces.id`), `user_id` (FK -> `users.id`), `status` (`pending|approved|declined|cancelled`), `invite_code`, `message`, `reviewed_by_user_id`, `reviewed_at`, `created_at`, `updated_at`.

---

## 5. API Changes

### Auth & Workspace Switching (`/api/v1/auth`, `/api/v1/invitations`)
- `POST /auth/independent/activate` — marks signed-in user as `fitness_mode="independent"`, issues refreshed session.
- `SignupRequest.account_type` (`"gym_owner" | "independent" | None`) — sets `fitness_mode` on signup.
- `POST /auth/switch-workspace` — accepts `workspace_id: str | null`; verifies active `WorkspaceMember` when non-null (or switches to personal mode when `null` for independent/user context) and issues a new session without duplicate accounts.
- `POST /invitations/join-by-code` — accepts a gym invitation token (verifying/accepting via existing invitation rules) OR a gym join code/slug (creating a pending `GymJoinRequest` for staff/owner approval — never auto-granting membership or privileges).
- `GET /invitations/join-requests` & `POST /invitations/join-requests/{id}/approve|decline` — staff/owner review queue (`members.manage` / `trainers.assign`).

### Personal Fitness, Multi-Activity & Progress (`/api/v1/personal`)
- `GET /personal/profile` & `PUT /personal/profile` — read/update `PersonalFitnessProfile`.
- `GET /personal/plans`, `POST /personal/plans`, `PUT /personal/plans/{id}`, `DELETE /personal/plans/{id}` — custom workout plans.
- `GET /personal/activities`, `POST /personal/activities` (supports single or batch sync with `client_ref` idempotency!), `GET /personal/activities/previous-exercise/{exercise_id}` (previous session sets/reps/weights!).
- `GET /personal/measurements`, `POST /personal/measurements`, `DELETE /personal/measurements/{id}`.
- `GET /personal/progress?days=30|90|180` — backend-computed workout consistency, weekly streaks, personal records, volume trend, activity breakdown, body weight & measurement trends, and goal progress.
- `GET /personal/home` — unified home summary (today's workout, streak, weekly activity count, recent sessions, personal goal).

### Existing Endpoints Made Workspace-Optional Where Appropriate
- `GET /fitness/exercises`, `GET /fitness/exercises/{id}`, `GET /fitness/templates`, `GET /fitness/meta`: allow authenticated independent users (returns global library & catalog without requiring a gym workspace).
- `GET /health/daily`, `PUT /health/daily`, `DELETE /health/daily`: store under `"personal"` when `workspace_id == ""` and read across `user_id` so Health Connect data persists across gym join/switch.
- `GET /ai/status`, `POST /ai/assistant`, `POST /ai/workout/suggest`, `POST /ai/diet/suggest`, plus new `POST /ai/coach/ask`: support personal AI context (`workspace_id=None`, `plan_code="independent"`), enforce daily & monthly per-user quotas, compute workout volume/consistency on the backend, pass only compact relevant context to Gemini, use `GEMINI_MODEL` (`gemini-3.5-flash-lite`) for routine queries and `GEMINI_FALLBACK_MODEL` only when needed, and cache responses.

---

## 6. Mobile Changes (`app/mobile`)

1. **Unified Onboarding & Auth (`features/auth/`):**
   - Preserve WhatsApp OTP, Google Sign-In, Email/Password.
   - Update `CompleteProfileView` / `SignupView` / `post_sign_in.dart` so users without a gym can activate Independent Fitness Mode and optionally complete `IndependentOnboardingView` (goal, experience, preferred activities, equipment, days/week, workout duration, optional weight) without needing a gym workspace.
2. **Unified 5-Tab `MemberShellView`:**
   - **1. Home (`MemberHomeView`):** Conditional shared layout showing Quick Start Workout, Today's Workout, Weekly Activity, Workout Streak, Personal Goal, Recent Workouts, Progress Summary, AI Suggestion (independent) + Assigned Gym Workout, Trainer Info, Membership, QR Pass, Attendance (when gym-connected).
   - **2. Workouts (`WorkoutPlanView` + `WorkoutRunnerView` + `CustomWorkoutBuilderView`):** Supports assigned gym plans, personal custom workouts, templates, exercise library, strength set/rep/weight logging with previous-session comparison, rest timer, exercise substitution, and **Multi-Activity Logger** (Strength, Running, Walking, Cycling, Swimming, Yoga, HIIT, Sports, Custom).
   - **3. Progress (`MemberActivityView`):** 30 / 90 / 180-day selector, workout consistency, activity history, personal records, workout volume chart (`fl_chart`), body weight & measurements logging/charts, goal progress, Health Connect steps, and gym visits (when gym-connected).
   - **4. AI Coach (`AiWorkoutCoachView`):** Reuses backend Gemini endpoints (`/ai/coach/ask`, `/ai/workout/suggest`, `/ai/diet/suggest`, `/ai/status`) for workout Q&A, substitutions, plan personalization, and backend-computed progress summaries, displaying remaining quota cleanly.
   - **5. Profile (`MemberProfileView`):** Personal info, independent fitness profile/goals editor, account/security/notification/privacy/theme/language settings, linked gym info, **Join Gym** (QR scanner via `mobile_scanner` + invite/code input), **Workspace Switcher**, and logout.
3. **Offline-First Sync (`core/offline/offline_workout_queue.dart`):**
   - Uses existing `SharedPreferences` (`SecureStorageService` persistence pattern, zero extra DB dependencies) to persist in-progress workout drafts and completed workout/activity payloads keyed by `client_ref` (UUID).
   - Automatically retries/flushes pending syncs on connectivity return, app resume, and manual refresh; preserves local data until backend acknowledges `client_ref` idempotently.

---

## 7. Implementation Stages

- **Stage C — Backend:** Migrations + models (`User.fitness_mode`, `PersonalFitnessProfile`, `PersonalWorkoutPlan`, `PersonalActivitySession`, `PersonalMeasurement`, `GymJoinRequest`) + auth/switch/join endpoints + `/personal/*` + workspace-optional `/fitness/templates|exercises|meta`, `/health/daily`, `/ai/*`.
- **Stage D — Mobile Auth & Shell:** `UserModel.fitnessMode`, `AuthProvider` independent & workspace-switch methods, `IndependentOnboardingView`, unified 5-tab `MemberShellView`, conditional `MemberHomeView`, enhanced `MemberProfileView` with Join Gym & Workspace Switcher.
- **Stage E — Fitness, Progress, Multi-Activity & Offline Sync:** `PersonalFitnessRepository`, `OfflineWorkoutQueue`, enhanced `WorkoutRunnerView` (sets/reps/weights + previous-session comparison + offline save), `CustomWorkoutBuilderView`, `MultiActivityLogSheet`, enhanced `MemberActivityView` (30/90/180d Progress + PRs + Volume + Measurements).
- **Stage F — Gemini AI Coach:** Monthly quota tracking + compact fitness context + `/ai/coach/ask` backend + interactive Q&A/substitution/progress-summary UI in `AiWorkoutCoachView`.
- **Stage G — Validation:** Comprehensive backend `pytest` suite (auth, isolation, personal fitness, offline idempotency, AI quotas, gym join/preserve), Flutter widget/unit tests (`flutter analyze`, `flutter test`), formatting checks.

---

## 8. Testing Plan

- **Backend (`pytest`):**
  - Independent signup via phone OTP / Google / email + `activate_independent_mode`.
  - Cross-user isolation on `/personal/*` and `/health/daily`.
  - Personal workouts, multi-activity logging, `client_ref` offline idempotency, previous-session lookup, 30/90/180-day progress computation.
  - Gym join via invitation token and join-request approval preserving personal workouts/activities/measurements/goals and preventing privilege escalation.
  - Workspace switching without duplicate accounts.
  - AI daily/monthly quota enforcement, cache hits, PII scrubbing, and compact context.
- **Mobile (`flutter test` & `flutter analyze`):**
  - Offline queue persistence, retry on failure, idempotent cleanup on success.
  - Unified 5-tab shell rendering for both independent and gym-connected users at 320px & 412px across locales and light/dark themes.
  - Independent onboarding & multi-activity/progress views.
