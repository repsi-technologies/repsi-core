# New look, part 1: app foundation and home screens

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Every screen of the Flutter app carries the approved look, and sign-up plus the four home screens are rebuilt to match the samples.

**Architecture:** Change values in `lib/app/theme/` first, so all 1,000+ uses follow. Then restyle shared widgets, add one new widget (the running track), rebuild the key screens on top of them, and sweep what is still hard-coded.

**Tech Stack:** Flutter 3.47.7, Riverpod, go_router. No new packages.

**Spec:** `docs/superpowers/specs/2026-12-25-repsi-1.0-design.md`, section 1 and build-order step 1.

## Global Constraints

- Colours: deep teal `#0F4A4C`, ink `#0F3336`, orange `#FF6A2B`, peach `#FFE4D6`, pale teal `#D9ECE9`, ground `#F2F6F5`. No black surfaces. Orange buttons carry dark text `#0F2B2D`. Orange text on light surfaces uses `#B93C0B`.
- Type: Gabarito for headings and large numbers, Figtree for the rest, bundled. Noto fallbacks for Tamil, Malayalam and Hindi stay.
- Shape: buttons fully rounded, cards 20 to 28, sheets 32.
- Motion: one moving moment per screen; none when the phone asks for less motion.
- Dark mode uses dark teal, not black.
- New text goes through `l10n` in English, Tamil, Malayalam and Hindi.
- No invented numbers in the real app: a missing value shows as missing.
- No behaviour, route or API changes in this part. "I am a trainer" at sign-up arrives with the solo trainer work, because the server does not accept it yet.

## Review Focus

- Long Tamil or Malayalam labels in pill buttons: shrink or wrap, never overflow.
- White text left on orange after the button change: must become dark.
- Progress above 100% or a goal of zero: the track shows full or empty, never crashes.
- Reduced motion: the track and counts show the final value at once.
- Dark mode: every pair of text and surface stays readable.

## Tasks

### Task 1: Theme values
**Files:** `lib/app/theme/{app_colors,app_spacing,app_typography,app_theme,repsi_palette}.dart`, `pubspec.yaml`, `assets/fonts/`, `lib/main.dart` (licence), test `test/new_look_theme_test.dart`
**Produces:** `AppColors.onPrimary`, `AppColors.deep`, `AppSpacing.radius*` with real values, `AppTypography` on families `Gabarito` and `Figtree`.
- [x] Test: text/surface pairs in both themes reach 4.5:1; button label on orange reaches 4.5:1; no theme surface is neutral black; `radiusCard` is 24, `radiusButton` is a pill, `radiusSheet` 32.
- [x] Change the values; run the test and `flutter analyze`.

### Task 2: Shared parts and navigation
**Files:** `lib/shared/widgets/*`, `lib/shared/navigation/*`
- [x] Buttons: orange with dark text, pill; secondary pale teal. Cards 24 with no hairline in light mode. Badges are pills. Bottom bar marks the selected tab with a pale pill instead of the orange bar. Photo banner is rounded and teal-tinted.

### Task 3: The running track
**Files:** create `lib/shared/widgets/track_progress.dart`, test `test/track_progress_test.dart`
**Produces:** `TrackProgress({required List<TrackLane> lanes, Widget? child, double strokeWidth})`, `TrackLane({required double value, required Color color, required String label})`.
- [x] Tests: value 0, 1.7, NaN render without error; `disableAnimations` shows the final value on the first frame; semantics read label and percent.
- [x] Implement with a `CustomPainter` stadium path, starting bottom centre-left and filling clockwise.

### Task 4: Sign-up and home screens
**Files:** `lib/features/auth/`, `lib/features/dashboard/views/dashboard_view.dart`, `lib/features/member/presentation/{views/member_home_view,widgets/home_dashboard}.dart`, `lib/features/trainer/views/trainer_home_view.dart`
- [x] Restyle to the samples using existing providers and data only. Existing screen tests stay green.

### Task 5: Sweep
- [x] No `BorderRadius.circular(0)`, empty `RoundedRectangleBorder()` or neutral black surface left in `lib/`, except the Google logo, the flag and map markers. A test in `new_look_theme_test.dart` scans `lib/` for square corners.

### Task 6: Verify
- [x] `flutter analyze`, full `flutter test`, web build, and look at each rebuilt screen in light and dark at phone size.
