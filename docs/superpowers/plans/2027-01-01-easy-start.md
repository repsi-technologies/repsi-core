# Easy start (1.3.0) implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** make starting a workout, a run and a food entry obvious, as in the spec.

**Architecture:** reuse `WorkoutRunnerView`, `RecordView`, `ShareCardsView` and the food log; add small focused files beside them. One new server table for shoes plus one nullable column.

**Tech stack:** Flutter + Riverpod, FastAPI + SQLAlchemy 2.

**Spec:** `docs/superpowers/specs/2027-01-01-easy-start-design.md`

## Global constraints
- Personal data is filtered by `tenant.user_id`, never by anything in the request; new personal tables are erased in `AuthService.delete_account`.
- Migrations additive only (`app/core/migrations.py`).
- An activity upload is never refused because of its shoe: an unknown shoe is dropped.
- Never show or save a made-up number (no default 20 kg).

## Review focus
1. Ending a live workout early: completed sets are saved.
2. Reps/weight of one exercise must not carry over to the next.
3. App killed mid-run: goal, type and shoe come back.
4. Sharing a run saved offline.
5. Editing a food amount must scale calories and macros from the saved entry, and never add a second entry.

### Task 1: Live workout and home workouts
**Files:** create `lib/features/workouts/home_workouts.dart`, `home_guides.dart`, `start_workout.dart`, `views/home_workouts_view.dart`; modify `coaching/views/workout_runner_view.dart`, `workouts/exercise_demo.dart`, `workouts/views/{workout_days_view,routine_detail_view}.dart`, `coaching/views/workout_plan_view.dart`, `member/.../member_home_view.dart`, `personal/views/physique_today_card.dart`; test `test/start_workout_test.dart`.
**Produces:** `PlannedDay dayFromExercises(String name, List<RoutineExercise> exercises)`, `List<Routine> plannedToday(PersonalFitnessState s, DateTime now)`, `Future<void> startWorkout(BuildContext, WidgetRef)`, `WorkoutRunnerView(day:, planId:)`, `const homeWorkouts`.
- [ ] Tests: reps parsing ('45s' = 45 s, '2 min' = 120 s, '12' = reps); every home exercise has a guide; runner fills reps per exercise, saves 0 kg when weight is empty, saves done sets on ending early, uses the workout's name and plan id; Start opens the planned day, else the question.
- [ ] Implement, run, commit.

### Task 2: Shoes on the server
**Files:** `app/models/personal.py`, `models/__init__.py`, `schemas/personal.py`, `services/personal.py`, `services/auth.py`, `api/v1/personal.py`, `core/migrations.py`; test `tests/test_personal_shoes.py`.
**Produces:** `GET/POST /personal/shoes`, `PATCH /personal/shoes/{id}` → `{id, name, start_km, total_km, runs, is_archived}`; `shoe_id` on activity create, update and out.
- [ ] Tests: total = start + activities; another user's shoe is 404 and is dropped from an upload; same `client_ref` returns the same shoe; archived shoes hidden by default, history kept; account deletion removes shoes.
- [ ] Implement, run, commit.

### Task 3: Run goal, type, shoe and full-screen stats
**Files:** create `activity/engine/run_plan.dart`, `activity/widgets/{run_setup,live_stats}.dart`, `activity/providers/shoes_provider.dart`; modify recorder, journal, payload, voice coach, `record_view.dart`, `activity_summary_view.dart`, `activity_detail_view.dart`; tests `test/run_plan_test.dart` and existing activity tests.
**Produces:** `RunPlan{double? goalMeters, RunType? type, String? shoeId, String? shoeName}`, `recorder.start({RunPlan plan})`, `FinishedRecording.plan`, `({int? current, int? last}) liveKmPace(List<TrackSample>)`.
- [ ] Tests: km paces; plan survives journal restore; payload carries `shoe_id`, `metadata.goal_m`, `metadata.run_type`; live screen shows no map until asked; distance left and "Goal reached".
- [ ] Implement, run, commit.

### Task 4: Share and Save to phone
**Files:** `activity/views/{share_cards_view,activity_summary_view,activity_detail_view}.dart`, `pubspec.yaml`, Android and iOS permission files; test `test/activity_share_test.dart`.
**Produces:** `imageSaverProvider`, `ActivityShareView(savedMessage:)`.
- [ ] Tests: Save to phone hands over the PNG and says so; denied access explains; saving a run offline opens the picture screen; past run has a labelled Share button.
- [ ] Implement, run, commit.

### Task 5: Food
**Files:** `personal/views/personal_nutrition_view.dart`, create `personal/views/edit_food_sheet.dart`, `personal/data/personal_repository.dart`; test `test/food_diary_test.dart`.
- [ ] Tests: meals come before water; Recent only in Add food; tapping recent opens the amount sheet and logs nothing yet; editing amount 1 → 2 doubles calories and sends one PUT.
- [ ] Implement, run, commit.

### Task 6: Wording, version, docs
- [ ] Rename per spec; version 1.3.0; release notes; update `docs/INDEPENDENT_FITNESS_IMPLEMENTATION.md`.
- [ ] Full Flutter tests and analyze, full API tests, screenshots of the changed screens in light and dark.
