# Independent Fitness Implementation

## Current Architecture

- Authentication is shared across platforms. FastAPI's `AuthService` resolves one `User` identity and issues sessions for gym workspaces or personal mode. Gym authorization is resolved from verified `WorkspaceMember` membership; personal records use the authenticated `user_id`.
- The existing personal fitness API is registered under `/api/v1/personal`. It stores profiles, workout plans, activity sessions, and measurements in user-owned tables, with cross-user filtering in `PersonalFitnessService`.
- Global exercise data and gym-assigned fitness are handled by the existing fitness module. AI coach routes, health activity sync, and gym join requests are also already present.
- Flutter has an independent registration choice, personal onboarding/profile form, personal dashboard, activity logging, progress, AI coach, exercise library, and gym join flow. Its member shell conditionally hides gym-only content for independent users.
- The website has a gym-member portal and authentication, but no independent dashboard, onboarding, personal fitness navigation, or calls to the `/personal` APIs. Its current auth guard sends users without a workspace to business onboarding.
- Database setup is additive: models are imported through `app/models/__init__.py`; `run_database_migrations` creates missing tables and applies guarded additive column changes. There is no Alembic migration history.

## Reusable Functionality

- Reuse `AuthService`, `/auth/signup`, `/auth/session`, `/auth/switch-workspace`, and `/auth/me/workspaces`; do not create another identity or token flow.
- Reuse `PersonalFitnessProfile`, `PersonalWorkoutPlan`, `PersonalActivitySession`, `PersonalMeasurement`, and `GymJoinRequest`. Their ownership is by `user_id`, not a synthetic gym membership.
- Reuse `/personal` APIs, `/fitness` exercise endpoints, health sync, AI coach endpoints, and the existing gym membership/join-request authorization.
- Reuse the mobile personal feature views/providers and the website's design tokens, UI primitives, `apiRequest`, and account/session utilities.

## Activity and Nutrition for Runners and Dieters (2026-12)

- **Quick add and barcode:** `POST /personal/nutrition/food-logs` with unit `quick add`; `GET /personal/foods/barcode/{code}` looks in our copy, the person's own foods, then Open Food Facts (`services/barcode_food.py`).
- **Portions:** `core/food_portions.py` gives each catalogue food its choices (katori, pieces, palm, spoons). The app only draws them (`portion_picker.dart`). `usual` on a food is what that person logged last time.
- **Dish photos:** `core/food_photos.py` maps dishes to freely licensed Wikimedia Commons pictures, loaded from Wikimedia. The credit under the large photo is a licence condition: keep it.
- **Pace and sharing:** `activity/widgets/pace_insights.dart`, `share_cards.dart`; `GET /personal/activities/{id}/same-route`. Cards with a map hide the start and end of the route.
- **Six-pack goal:** `services/physique.py`, `/personal/physique`. Adults only. Calorie changes are suggested, never applied without a tap. Progress photos sit in private storage, are served only to their owner and are erased with the account (`erase_photo_files`).
- **Watch workouts:** opt-in, separate from steps (`health/providers/workout_sync_provider.dart`). Sent to `/personal/activities/sync` with source `health`; the server skips a session that overlaps one already there.
- **History import:** `personal/data/history_import.dart` reads Strava zip/CSV/GPX and MyFitnessPal files on the phone. Source `import`; food through `/personal/nutrition/food-logs/import`, which leaves days already logged alone. FIT and TCX files keep their numbers but get no map.

## Easy Start (1.3.0, 2027-01)

- **Starting a workout:** every Start button goes through `workouts/start_workout.dart` (`startWorkout`). Home workouts live in the app (`home_workouts.dart`) and work offline.
- **Before a run:** `activity/widgets/run_setup.dart` sets goal, kind of run and shoes, remembered per person and sport. The goal and kind are saved in the activity's `metadata` (`goal_m`, `run_type`).
- **Shoes:** table `personal_shoes`, `GET/POST /personal/shoes`, `PATCH /personal/shoes/{id}`, `shoe_id` on activities. Another person's shoe is ignored. Erased with the account.
- **Saving pictures:** `imageSaverProvider` in `share_cards_view.dart` (package `gal`; the web app downloads the file).
- **Food diary:** `personal/views/food_amount_sheet.dart` changes a logged food (`PUT /personal/nutrition/food-logs/{id}`) and asks the amount before a recent food is logged again.

## Missing or Incomplete

- Website independent registration selection, workspace-less routing, personal screens and profile-level gym switching are implemented; end-to-end coverage currently verifies selection and login, not the complete OTP signup journey.
- Mobile onboarding currently saves a fitness profile in one form; optional basic identity details, explicit persistent onboarding completion/resume state, and several requested target/preferences are not represented.
- Personal history APIs are bounded but mostly return list responses rather than a consistent page/page-size envelope.
- The new website screens still need onboarding-save E2E coverage and a manual visual pass in both themes. Automated page-overflow assertions cover the personal dashboard at 375/768/1024/1440px and with the dark-theme class applied. Existing mobile independent behavior was audited but not modified.

## User Journeys

1. **Independent registration:** choose independent fitness on signup, complete the existing verified sign-up flow, receive the same account/session as other REPSI users, then continue to personal onboarding.
2. **Independent use:** complete or skip optional profile preferences, reach a personal-only dashboard, and use personal plans, activity logging, measurements, progress, exercise library, and the existing AI coach.
3. **Gym-connected registration/login:** preserve the current business/gym flow and member invitation/join flow. Do not route a gym account to a personal dashboard unless the user explicitly switches mode.
4. **Connect/switch to a gym:** create a join request and grant gym access only through the existing approval/invitation flow. Personal records remain attached to the same `user_id`.
5. **Leave/switch away from a gym:** revoke workspace membership using existing controls; return to personal mode without deleting personal records.

## Database and API Plan

- Keep gym tenancy strict: never make `workspace_id` nullable on tenant tables and never infer authorization from a request-body ID.
- Keep personal fitness ownership on `user_id`, scoped from the authenticated session. Add only additive, nullable/defaulted fields or new user-owned tables when a missing capability requires them.
- If adding onboarding completion or other profile fields, update the SQLAlchemy model and the guarded SQLite/PostgreSQL migration path; keep migration execution idempotent.
- Extend the existing `/personal` service/router and schemas for required personal operations. Add bounded pagination and ownership/validation tests for any new history endpoints.
- Preserve the existing join request, gym membership approval, and workspace-switch security paths.

## Frontend Plan

- **Website:** implemented the explicit registration choice, personal session routing, independent shell and API-backed profile, workouts/activity, progress, exercises, AI and gym-connection pages. Existing auth/session APIs remain shared; gym-member profile now offers a switch into personal fitness.
- **Mobile:** preserve existing gym member views and the independent conditional home. Improve onboarding only where backend support and existing flows permit; continue using the shared personal API/provider and offline queue.
- Both clients must show real API data, accessible loading/empty/error states, and no fabricated metrics. Gym-only attendance, payments, membership, and trainer information must not appear in independent mode.

## Security and Privacy

- Backend endpoints remain authoritative. Personal operations derive owner identity from the authenticated `TenantContext.user_id`; IDs supplied by clients are only lookup keys and must be owner-scoped.
- A workspace token must first pass existing active-membership checks. Personal access does not confer gym permissions, and selecting a gym requires an active `WorkspaceMember`.
- Keep private measurements/photos private; do not make personal media public or send unnecessary profile data to AI providers.
- Never expose OTPs, provider credentials, or account data in logs or frontend bundles. Continue using the existing rate limits and provider boundary.

## Implementation Stages

1. **Audit and foundation:** completed this audit; preserve the current personal ownership model and authentication.
2. **Independent account routing:** implemented website mode selection, workspace-less session routing and a gym-member switch while preserving gym login behavior.
3. **Website onboarding and dashboard:** implemented the independent shell and profile/home API flows with loading, error and retry states.
4. **Website personal tools:** implemented personal plans, activity logging, exercise library, progress, AI and gym-connection routes using existing APIs.
5. **Cross-platform refinements:** mobile onboarding/resume and account switching remain unmodified; no schema gap requiring a migration was identified.
6. **Verification:** focused API tests, web lint/type/build and auth E2E were run; Flutter checks, complete signup-through-OTP E2E and full API suite remain outstanding.

## Test Plan

- API: independent signup and workspace-less session, gym signup/login regression, profile/plan/activity/measurement ownership isolation, unauthenticated access, and personal-history retention across gym join/switch.
- Website: independent registration selection through OTP, independent login routing, onboarding save/skip, API-backed dashboard states, gym-member login regression, and responsive navigation.
- Mobile: existing independent/gym conditional-shell and offline queue tests, plus onboarding and routing tests for any changed behavior.
- Migration: if schema changes are introduced, verify additive behavior on SQLite and PostgreSQL-compatible DDL and run migrations twice against a disposable test database only.

## Verification Results

- `app/api`: `tests/test_independent_fitness.py` — 3 passed.
- `app/web`: `npx tsc --noEmit` passed; `npm run build` passed. ESLint passed with existing warnings in `lib/api.ts` and `lib/auth.ts`.
- `app/web`: `npx playwright test e2e/auth.spec.ts` — 9 passed, covering gym login, independent login/dashboard, signup choice, gym-member switch to personal fitness, and page-overflow assertions at 375/768/1024/1440px.
- No model or migration changes were made. Flutter tests, onboarding-save E2E, and manual light/dark visual checks were not run.
