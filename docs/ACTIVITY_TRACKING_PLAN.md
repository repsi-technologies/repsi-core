# REPSI Activity: GPS tracking, analytics and social fitness

Status (2026-12-03): plan approved with MapTiler, gym members + independent users, default visibility `followers`. **Phases 2 and 3 implemented, awaiting real-device testing** (§6, §7).

## 1. What already exists (audit)

| Area | Today | Verdict |
|---|---|---|
| Activity storage | `PersonalActivitySession` (`app/api/app/models/personal.py`): user-owned, type, distance, duration, pace, speed, calories, `is_private`, `client_ref` for idempotent offline sync, `metadata_json` | **Extend it.** It is already the user's activity log, survives joining/leaving gyms and is erased in `AuthService.delete_account`. No second activity entity. |
| GPS route | Raw `route_points` (`lat,lng,ts` per fix) stuffed into `metadata_json` | Move to a separate stream table (below). Today every list call drags the whole route along. |
| Offline sync | `logActivityOfflineFirst` + `POST /personal/activities/sync` + `core/offline/offline_workout_queue.dart` | Reuse for upload. Add a crash-safe journal for the *in-progress* recording (today an app kill mid-run loses it). |
| Run tracker | `member/presentation/views/running_tracker_view.dart` (893 lines): geolocator stream, Android foreground notification, 35 m accuracy filter, pace, elevation gain, flutter_map | Real, but all logic lives in one widget's `setState`. Extract into a tested engine; keep the screen idea. |
| Maps | `flutter_map` + `latlong2` with OSM tiles | Keep `flutter_map` (BSD, no API key). **OSM's public tile servers forbid heavy app traffic**: switch to a free-tier vector/raster provider (MapTiler or Stadia, key in env) or self-hosted tiles before launch. |
| Health | `health` package (Health Connect / HealthKit), steps sync | Reuse for heart rate and steps. |
| Achievements | `PersonalFitnessService.compute_achievements` (computed on the fly) | Keep for badges; personal records get their own table. |
| Gym workouts | `WorkoutAssignment` / `WorkoutSession` / `WorkoutSetLog` (workspace-scoped), personal plans | Phase 6 links these into the same feed and stats. |
| Notifications | `notify.py` → `NotificationDelivery` (workspace-scoped) + push via `core/push.py` and `DeviceToken` | Social events are user-to-user without a gym, so they need a user-scoped inbox (see §4). Push sender is reused. |
| Social | None: no follows, kudos, comments, challenges, usernames | New. |
| Platform config | Android has fine/coarse location + foreground-service-location. **iOS Info.plist has no location usage strings and no `UIBackgroundModes: location`.** | iOS must be fixed in Phase 2. |

## 2. Architecture

### Mobile (`app/mobile/lib/features/activity/`)
```
activity/
  engine/            pure Dart, no Flutter imports, fully unit-tested
    gps_filter.dart        accuracy/speed/jump/duplicate rejection, Kalman-lite smoothing
    track_math.dart        haversine distance, moving time, pace/speed, elevation gain (hysteresis)
    splits.dart            per-km / per-mile splits, best efforts (400 m … marathon)
    auto_pause.dart        speed-based pause/resume per activity type
    polyline_codec.dart    Google encoded polyline + Douglas–Peucker simplification
  recording/
    recorder.dart          state machine: idle → acquiring → recording ⇄ paused → finished/discarded
    location_source.dart   geolocator stream (Android foreground service, iOS background mode)
    recording_journal.dart append-only local file; restores an interrupted recording on launch
    voice_coach.dart       km/time announcements (flutter_tts)
  data/
    activity_models.dart   typed models (no Map<String,dynamic> past the repository)
    activity_repository.dart  API + offline queue
  providers/               Riverpod, like the rest of the app
  views/
    record_view.dart, live_tracking_view.dart, activity_summary_view.dart,
    activity_detail_view.dart, activity_history_view.dart, progress_view.dart,
    athlete_profile_view.dart, feed_view.dart, challenges_view.dart, leaderboard_view.dart
  widgets/                 route map, split table, pace/elevation/HR charts (fl_chart)
```
Rules: a recording never needs the network. Fixes go to the journal every few seconds; the activity is uploaded once, on finish, through the existing offline queue (`client_ref` makes retries safe). A finished activity is deleted locally only after the server confirms it.

### Backend (FastAPI, additive migrations in `app/core/migrations.py`)
- `personal_activity_sessions` **new columns**: `moving_seconds`, `elevation_gain_m`, `max_speed_kmh`, `best_pace_sec_per_km`, `avg_heart_rate`, `max_heart_rate`, `visibility` (`private|followers|public`; `is_private` kept in sync), `hide_route_ends_m` (default 200), `summary_polyline` (simplified, privacy-trimmed), `splits_json`, `start_city`, `source` (`gps|manual|health|gym`), `deleted_at` (soft delete keeps history).
- **New tables** (all keyed by `user_id`, FK + indexes):
  - `personal_activity_streams`: one row per activity; full-resolution encoded polyline + parallel arrays (time offsets, altitude, HR) as JSON text. Owner-only. Not PostGIS: we only draw and re-measure routes, never query by area, and it saves RAM on the 2 GB VPS.
  - `personal_records`: append-only (`kind`, `activity_id`, `value`, `achieved_at`, `superseded_at`).
  - `athlete_profiles` fields go on `PersonalFitnessProfile`: `username` (unique), `bio`, `city`, `profile_visibility`, `allow_follow_requests`.
  - `user_follows` (`follower_id`, `followee_id`, `status` pending/accepted), `user_blocks`, `content_reports`.
  - `activity_kudos` (unique per user+activity), `activity_comments` (soft delete).
  - `challenges`, `challenge_participants` (progress recomputed from activities, never client-reported).
  - `user_notifications`: user-scoped in-app inbox for social events; push through the existing sender.
- Leaderboards: SQL aggregates over activities in a time window, cached per window for a few minutes. No extra service. Anti-cheat: only GPS-sourced activities count; reject implausible speeds per type; manual/edited distances excluded.
- Feed: keyset pagination on `(started_at, id)` over followees' visible activities; no polling, pull-to-refresh plus push.
- Privacy enforced server-side in one place (`can_view_activity(viewer, activity)`): blocks, visibility, follow status, private profile. Route ends trimmed server-side before any non-owner sees a polyline.

### Packages
Already present and reused: `geolocator`, `flutter_map`, `latlong2`, `fl_chart`, `health`, `dio`, `path_provider`.
To add (each checked for licence and platform support before adding): `wakelock_plus` (keep screen on), `flutter_tts` (voice coach), `share_plus` (share), `connectivity_plus` (sync trigger). **Not** adding `flutter_background_service`: geolocator's own foreground-service mode already keeps the stream alive on Android, and iOS uses background location mode.

## 3. Phases

| Phase | Scope | Done when |
|---|---|---|
| **2 Core tracking** | Engine + tests, recorder, journal recovery, live screen (map, metrics, GPS-accuracy chip, pause/resume, auto-pause, discard, finish, wake-lock, voice), summary screen with edit/privacy/delete, stream table + new columns + upload, iOS plist, migrating the old tracker's `route_points` on read | Unit tests pass; a real walk on an Android phone records with screen off and survives killing the app |
| **3 Analytics** | History, detail with splits + pace/elevation/HR charts, progress dashboard (week/month/year, per-sport totals, trends, streaks), personal records detection + list | PR detection tested on recorded fixtures |
| **4 Social** | Usernames + athlete profile, follow/requests, block/report, feed, kudos, comments, share card, user inbox + push | Privacy matrix tests (public/followers/private × blocked × follow states) |
| **5 Challenges** | Create/join, public/private, progress, leaderboards (friends/weekly/monthly/per sport/challenge), badges | Server-computed progress tests |
| **6 REPSI integration** | Gym `WorkoutSession`s and personal strength sessions in the same feed and totals, trainer-assigned cardio plans, trainer view of client activities (with member consent), weekly summary | |
| **7 Hardening** | Rate limits, abuse checks, battery profiling, runbook, store permission declarations | |

Navigation: the personal/member shell gets a centre **Record** action; Feed/Explore and Progress replace or merge with the current Activity/Progress tabs (decided with screens in hand, without dropping existing tabs).

## 4. Decisions needed before Phase 2
1. **Map tiles:** MapTiler free tier (100k tile loads/month, key needed) or Stadia, versus self-hosting on the VPS (not recommended on 2 GB).
2. **Who can use it:** independent users and gym members (recommended), or independent users only at first.
3. **Default activity visibility** for new users: `followers` (recommended) or `private`.

## 5. Limits stated up front
- I can run unit/widget tests and the API test suite here. Background tracking, screen-off behaviour, battery and real GPS quality **must be tested on a real Android phone (and an iPhone)**; that step is yours, and I will give a short test script.
- Wear OS, Bluetooth HR straps and Garmin-style devices are out of scope until Phases 2–5 ship; heart rate comes from Health Connect/HealthKit only.
- Android 14+ requires a Play Console declaration for foreground location; iOS review requires a clear reason for "Always" location.

## 6. Phase 2: what was built

| Piece | Where |
|---|---|
| Engine (filtering, distance, moving time, auto-pause, elevation, calories, splits, best efforts, polyline) | `app/mobile/lib/features/activity/engine/` |
| Recorder (offline state machine, wall clock minus pauses, crash journal + restore) | `recording/activity_recorder.dart`, `recording/recording_journal.dart` |
| GPS source (Android foreground service notification, iOS background location) | `recording/location_source.dart` |
| Voice cues every km (5 km on rides), keep-screen-on toggle | `recording/voice_coach.dart`, `wakelock_plus` |
| Outbox (on-disk, deleted only after server confirms; rejected uploads kept with reason) | `data/activity_outbox.dart`, `widgets/outbox_banner.dart` |
| Screens: record (pre-start GPS check, live map + metrics, pause/resume/finish/discard), summary (map, stats, splits, pace + elevation charts, best efforts, title/notes, visibility, hide route ends), detail (same for saved activities, edit, delete, delete route only) | `views/` |
| API: new activity columns, `personal_activity_streams`, `GET /personal/activities/{id}/stream`, stream validation, server-derived map polyline, best-effort validation | `app/api/app/services/personal.py`, `app/core/polyline.py` |
| Platform: iOS location usage strings + `UIBackgroundModes` (location, audio for voice cues); Android TTS query | `ios/Runner/Info.plist`, `AndroidManifest.xml` |

The old `running_tracker_view.dart` is removed; every Start Walk/Run/Ride button and the activity history open the new screens. Legacy activities with `metadata.route_points` still show their route in the detail screen.

Tests: `test/activity_engine_test.dart` (19), `test/activity_recorder_test.dart` (10), `test/activity_screens_test.dart` (3), `app/api/tests/test_activity_tracking.py` (7).

### Setup needed
- Create a MapTiler key (free tier), restrict it to the app's package/bundle id and the web domains, and add it as the GitHub secret `MAPTILER_KEY` (used by `release.yml`). Local builds: `--dart-define=MAPTILER_KEY=...`. Without it the app uses public OSM tiles, which is acceptable only for development.

### Real-device test script (Android first, then iPhone)
1. Fresh install, open Activity → Record → Run. Allow location ("While using the app"). GPS chip should go green (±≤20 m) within ~30 s outdoors.
2. Start. Walk/run 1 km with the **screen locked** and the phone in a pocket. Check the ongoing "Recording your activity" notification stays.
3. Halfway, open another app (camera, WhatsApp call) for a minute, come back: the route has no gap.
4. Stand still 30 s: "Auto-paused" appears; moving time stops; resume walking: it clears.
5. Pause, walk 50 m, resume: that 50 m is not counted.
6. Force-stop the app from Android settings mid-run, reopen Activity → Record: the run comes back **paused** with the restore message; resume and finish.
7. Turn on airplane mode, finish and save: "Saved on this phone…" and the Activity tab shows "1 activity waiting to upload". Turn airplane mode off, pull to refresh: it uploads.
8. Compare distance with a known route (a 400 m track: expect ±2%).
9. Voice cue at 1 km; music keeps playing (ducked).
10. On Xiaomi/Oppo/Vivo/Samsung: battery optimisation can still kill the service. Note which phones do, so we can add a "disable battery optimisation" prompt in Phase 7.

### Known limitations (Phase 2)
- New screens are English-only; Tamil/Hindi/Malayalam strings come with the l10n pass.
- At most the last ~5 s of fixes are lost if the OS kills the app (journal flush interval).
- No heart rate yet (Health Connect/HealthKit import is Phase 3); no lock-screen pause/finish buttons (notification is informational).
- Leaderboards, PR history and social sharing are later phases; best efforts are stored per activity now so Phase 3 can build records from them.

## 7. Phase 3: what was built

| Piece | Where |
|---|---|
| `GET /personal/activities/history?before=&limit=&sport=`: keyset pages on `(started_at, id)`, legacy raw routes stripped from list rows | `app/api/app/services/activity_stats.py` |
| `GET /personal/activity-stats?period=week|month|year&sport=`: 12 weeks / 12 months / 5 years of distance, moving time, count, elevation, avg pace (GPS foot sports only); totals; consistency; all-time per sport; longest GPS activity; weekly streak (current and best) | same |
| `GET /personal/records` and `/personal/activities/{id}/records`: current bests per sport with improvement history; which records an activity set and whether they still stand | same |
| History screen (filters, infinite scroll, pull-to-refresh, route-shape thumbnails drawn without map tiles), progress dashboard (bar chart, pace trend, streak tiles, all-time), records screen, PR badges on activity detail, Progress / Records / History links on the Activity tab | `app/mobile/lib/features/activity/views/` |

**Change from the plan:** there is no `personal_records` table. Records are derived from each GPS activity's validated `best_efforts_json`, scanned oldest-first. Deleting an activity or its route can never leave a stale record behind, and there is no second copy to keep in sync. The scan reads only a few columns of the user's GPS activities, which is fine at personal-app scale. If it ever gets slow, add a per-user cache invalidated on activity create/delete.

Records rules: GPS-sourced only, not indoor, known distances only, and only when the activity covers the distance at a believable speed (checked at upload). "Longest" uses GPS distance only, so typed-in distances can't win.

Tests: `test_activity_tracking.py` now 11 API tests; `test/activity_screens_test.dart` 15 widget tests (history paging, progress, records, empty states at 320/412 px, light/dark).

### Known limitations (Phase 3)
- Stats bucket by `performed_on` (the activity's UTC date); a run at 00:30 IST counts on the previous day. Switching to the user's timezone needs a timezone on the personal profile.
- Gym members reach recording and activity detail from their home screen, but the Progress/Records/History links live on the personal Activity tab; add them to the member shell when the navigation is reworked in Phase 4.
- Heart-rate charts wait for Health Connect/HealthKit workout import.
