<div align="center">
  <img src="app/web/public/logos/repsi-logo-white.png" alt="REPSI Logo" width="180" />

  <h3>Gym management and personal fitness, in one app</h3>

  <p>
    <a href="https://repsi.app">Website</a> •
    <a href="https://my.repsi.app">Web app</a> •
    <a href="https://github.com/repsi-technologies/repsi-core/releases/latest">Download</a> •
    <a href="#getting-started">Get started</a>
  </p>

  <p>
    <img src="https://img.shields.io/badge/Version-1.3.1-FF5A1F?style=flat-square" alt="Version 1.3.1" />
    <img src="https://img.shields.io/badge/Platform-Android%20%7C%20Web%20%7C%20Windows%20%7C%20Linux-lightgrey?style=flat-square" alt="Platforms" />
    <img src="https://img.shields.io/badge/License-Proprietary-blue?style=flat-square" alt="License" />
  </p>
</div>

---

## What REPSI does

- **Owners of gyms, fitness studios and other fitness businesses:** members, plans, renewals, payments and receipts, trainers, classes, offers, CRM, broadcasts, reports, gym website and settings. All of it works in the app as well as on the web.
- **Trainers:** assigned clients, workouts, sessions and messages. **Front desk staff:** members, check-ins and their shift.
- **Members:** QR check-in, membership and dues, workouts, diet and progress.
- **Independent users (no gym):** personal fitness mode with workouts, a weekly plan, food and water logs, GPS activity tracking and an AI coach. You can join a gym later and keep your data.

## New in v1.3.1

- Share or save a picture of any walk, workout or day of steps, not only runs.
- Tap a past activity in Progress to open it.
- The shop shows every product, and only the categories that have some.
- Gyms: switching staff or trainers back on now works, within your plan's limits.
- The password box can always be edited, also after you show the password and go back to your email.
- Shop pictures now show in the browser too, and show the whole product.

## New in v1.3.0

- Start workout now starts one, at the gym or at home, with five workouts that need no equipment
- Choose how far you want to run, the kind of run and your shoes, and see your numbers full screen
- Save a picture of your run to your phone, or share it straight after you finish
- A simpler food page: tap any food to change the amount, and recent foods ask how much first
- Plainer words on every member screen

## New in v1.2.0

- Six-pack goal: a weekly run and lifting plan, weight and waist, and private progress photos
- Runs show every km, your fastest and slowest, and how you did last time on the same route
- Share a run to Instagram as a see-through sticker, a pace card or a route card
- Food has real photos and easy portions, plus barcode scan and quick calories
- Bring your history from Strava and MyFitnessPal, and add watch workouts by themselves
- Fixed: on my.repsi.app, the shape of a route was drawn wrong

## New in v1.1.3

- The Growth plan now covers any number of members, with 10 trainers and 10 staff per branch
- Growth and Pro include free setup: we set up your account and bring in your member list
- On my.repsi.app, billing opens in its own tab, so your place in Repsi stays open
- On my.repsi.app, a business without an active plan can choose one from its home screen
- If a payment page can't open, Repsi says so clearly and nothing is charged
- Setup on Basic is a one-time ₹499 with the first payment

## New in v1.1.2

- AI is only for people aged 18 and over. Repsi asks for a birth month and year once, before AI is first used.
- For anyone younger, nothing is sent to an AI company, even with their own AI key. They get Repsi's built-in suggestions.
- The privacy policy explains this.

## New in v1.1.1

- Every AI answer has a "Report this answer" button. Reports go to the Repsi team, not to the gym.
- Walks, runs and workouts are private to the person who recorded them. The "Who can see this" choice did nothing, so it is gone.
- The privacy policy covers documents, trainer messages, payment details owners add and Shop offers.
- You can write to us at contact@repsi.app.
- Super admins review reported AI answers in the control center, under Support.

## New in v1.1.0

- A new look in flame orange and black, in light and dark, on a phone, a tablet and a computer.
- The owner's home shows who is in now, what you collected this month, who still owes and whose plan is ending, with a button for each.
- Front desk staff have their own home with members, check-ins and their shift. Before, the app sent them to a trainer screen that did not load.
- Each business sees its own currency on every screen, receipt and report.
- Three plans, Basic, Growth and Pro, with prices in rupees, dollars, euros and pounds. Every feature is in every plan.
- Clearer words for gyms, fitness studios and every other fitness business, in English, Tamil, Malayalam and Hindi.
- A new home page on repsi.app.
- Fixed: members who had already renewed were still listed under plans ending.
- `app/api/app/core/saas_catalog.py` holds the plans and prices; see `docs/payments/pricing.md`.

## New in v1.0.0

- A new look on every screen, in light and dark, with photos and calmer colours.
- Personal trainers can use Repsi without a gym: clients, workout and diet plans, a calendar, video calls, payments and reminders.
- Running, walking, steps, food and progress are clearer and easier to use.
- Gym owners can use a coupon code when they pay for Repsi.
- Anyone can open a gym's public page again without signing in.
- The repsi.app website is redesigned.
- Fixed: approving or rejecting a member's payment proof could fail, and a broadcast with one failed message could lose its results.
- Super admin can block one gym's website, switch features on or off for a gym, and create coupons for Repsi plans.
- `app/company` is the new Repsi Technologies site (repsitechnologies.in).
- CI upgrades a PostgreSQL copy of the last release before anything deploys (`app/api/scripts/check_upgrade.py`).

## New in v0.5.0 (LTS)

- Screens you have already opened come back at once, without a loading screen.
- The menu on a computer is grouped: Members, Money, Training, Grow, Team and Gym.
- Sign-in is simpler: Google, Mobile OTP or Email / password, with a side for gym owners and a side for personal use.
- Dashboards have photos and friendlier empty screens.
- Form messages now sit under the box they belong to.
- Checkout lists each extra on one line, and the repsi.app home page has a new look with motion.

## New in v0.4.0

- One app: the web dashboard and sign-in on repsi.app are removed. Gyms, trainers, members and personal users all use the Flutter app (phones, desktop and my.repsi.app). Old links redirect there.
- The screens that were only on the web are now in the app: class booking, documents, renewals, check-in rules, staff roles, machines, CSV import, bulk payment approval, client notes and sessions, program editor.
- Instagram ad leads in the CRM (CSV upload now; live connection needs a Meta app, see `docs/INSTAGRAM_LEADS.md`).

## New in v0.3.2

- Sign in with Google, a mobile code, or a mobile number and password, all on the first screen.
- Android checks Google Play for updates.
- A redesigned home page with photos from Indian gyms.

## New in v0.3.1

- Google first, then mobile number, then email and password on every sign-in screen. Mobile sign-up needs only a name.
- Add members and trainers by REPSI ID, or with just a name and mobile number.
- Pick-your-own plans: Basic plus the extras a gym chooses (`app/api/app/core/saas_catalog.py`). Online billing is off until it is switched on.
- New light-only website home page. Google Play bundle, listing and declarations in `docs/play-store/`.

## New in v0.3.0 (LTS)

- Member photos on lists, profiles and attendance, with a clear Paid, Due or Expired label on each person.
- Check in at the entrance by typing a mobile number on a tablet: open Check-in Tablets to set one up.
- Gym events, today's birthdays, and member counts by group and by plan.
- A new black and white look with bigger headlines, larger photos and a redrawn app icon.
- Fixes: payments recorded at the desk now clear what a member owes, and adding a member keeps their name.

## New in v0.2.9 (LTS)

1. **Meal scan you can trust.** The app asks: back camera, front camera or upload (web uses `capture="environment"` / `capture="user"`; Android declares the `IMAGE_CAPTURE` intent query). The review sheet shows the photo, each dish's picture, a swap list of other matches or a search, and a slot choice. Search ranks the dish itself before its variants, so a scanned "Sambar" logs as Sambar, not Sambar Vada.
2. **Dish pictures.** Every food carries an `emoji` from its name (`app/core/food_visuals.py`); custom foods and meal templates take an optional small photo (`image_data`, data URL up to 350k chars, additive migration).
3. **Single pieces.** About 40 more catalog rows for one piece (`app/core/food_seed_singles.py`), e.g. 1 idiyappam, 1 puri, 1 gulab jamun, 1 momo, 1 date.
4. **Search tab and protein sort.** The Nutrition tab has Diary | Search foods with categories; `GET /personal/foods?sort=protein` lists protein-dense foods for the low-protein tip.
5. **Meals, recipes and day plans.** `personal_meal_templates.kind` (`meal` | `recipe` | `day_plan`) and `servings`; `POST /personal/meals/{id}/log` logs a meal, recipe servings, or every item of a day plan into its own slot (idempotent `client_ref`).
6. **BMI, walks and coaching.** `bmi` in `/nutrition/calculate-targets` and `/nutrition/day` (WHO bands, healthy weight range); `/nutrition/day` adds `activity` (steps, walk km, calories burned) and `net_calories`. The app shows a BMI speedometer, an animated calorie ring, colour-coded macro meters and a tip card (low protein with food suggestions, over the goal, water). The web calculator has the same speedometer.
7. **Tests.** `tests/test_nutrition_upgrade.py`; `tool/e2e/nutrition_test.mjs` walks the tab as a user (search, upload, back and front camera, recipe, BMI).

## New in v0.2.8 (LTS)

1. **Section fees.** `member_sections.fee_amount` (additive migration). Built-in sections store a fee-only row. Gym setup, the app's sections screen and the web settings tab "Member Sections & Fees" set it; approving a join request uses fee x plan months when no amount is given.
2. **Bulk by section.** `/payments/dues/remind` takes `member_category`; `/members/export-csv?member_category=` filters the export; the app and web dues lists filter by section.
3. **Payment proof check.** `POST /payments/submissions/scan` reads a screenshot (UTR, amount, status) with the configured AI; submissions store `proof_check` flags (amount or UTR mismatch, reused UTR, failed payment). Flags never block approval, and an AI failure never blocks a submission.
4. **Receipts.** Members download a PDF receipt for paid fees in the app.
5. **Super admin handoff.** `POST /auth/handoff` (super admin, single use, 2 minute TTL) and `POST /auth/handoff/consume`; the app opens the web control center with the code in the URL fragment.
6. **Fixes.** Code field semantics for screen readers and automation; release web builds accept a loopback `http` API for local testing; `tool/e2e/proof_sheet_test.mjs` checks the proof sheet closes in an optimized web build.

## New in v0.2.7 (LTS)

1. **One member app.** Members always get the personal tabs (Home, Activity, Workouts, Nutrition, Profile). Belonging to a gym adds its modules (pass, fees, trainer, trainer's plan, diet plan, membership and attendance cards) to the same home; a personal-only session of a gym member moves into the gym automatically. Trainers keep their Personal | Trainer switch.
2. **Gym setup.** New "Member sections" step (quick picks, fee-free sections) and an optional "Invite your trainers" card (REP ID or QR, `POST /invitations/invite-by-rep-id`). The join-approval sheet can create a section ("+ New section...") and keeps its buttons pinned on short screens. The web members pages read sections from `/member-sections`.
3. **Dues.** Owner dashboard card for fees owed and overdue. `/payments/dues/remind` returns per-member `results` (channels reached, and why a member was skipped or a channel missed); new `POST /payments/dues/remind/test` sends the reminder to the owner only, with WhatsApp readiness.
4. **Goal prompt per account.** `users.goal_prompted_at` (additive migration), `goal_prompted` on the user, `POST /auth/me/goal-prompted`.
5. **Android.** Home screen widget (`RepsiWidgetProvider`, `home_widget`) with steps, streak, water and today's workout; alerts reach the notification shade while the app is in the background (`flutter_local_notifications` 19, core library desugaring). Push while the app is closed still needs FCM credentials.
6. **Sidebar.** Highlights the shortcut whose page is open instead of the tab underneath (`repsiNavObserver`).

## New in v0.2.6 (LTS)

1. **Member sections.** Owners create their own sections (`/member-sections`, new `member_sections` table, created by `create_all`) and assign them when approving a join request or from the member profile; the members list filters by section.
2. **Dues and payment proof.** Members see dues from an un-invoiced membership (`price_paid` minus successful payments) in `/payments/instructions`; a proof against them creates a pending invoice linked to the membership. One reference code on both sides. Rejection sends a `payment_rejected` notification with the reason. `/payments/dues/remind` reports `already_reminded_today`.
3. **App.** Pay-now on the member home card, receipt picker with inline errors, "Under review" state, WhatsApp reminder opt-in, notification deep links, refresh keeps the current page, dark-mode dialog titles and skeletons.
4. **Super admin.** The web control center no longer bounces to my.repsi.app when the browser has no super admin session: it signs in on the web and returns to the page, and the admin API renews an expired token.

## New in v0.2.5 (LTS)

1. **Gym setup.** Nine saved steps: welcome, verify contact (owner mobile by WhatsApp OTP via `/auth/me/phone/*`, email by OTP via `/auth/me/email/*`), gym details (the business phone is the verified mobile), hours, membership plans, trainers & features, payment details (UPI ID, UPI number, QR, bank), logo, launch.
2. **API.** `PUT /onboarding/setup` and `PUT /organization/setup` store the chosen features (`managed_features`) and `trainers_needed` (new column); `/onboarding/state` reports `phone_verified` / `email_verified`.
3. **Web app fixes.** Tokens are cached and re-read with retries, so lists no longer show "Authentication token required" until a refresh; `/welcome` goes straight to login on the web; the sign-in brand panel no longer washes pink in light mode.
4. **Super admin.** `/superadmin/members` no longer fails (500) when a member has a trainer; subscriptions list key warning fixed.

## New in v0.2.4 (LTS)

1. **Join requests with set-up.** Approving a join request can set the plan, joining date, next due date, dues for the first period, trainer, category and roll number (POST /invitations/join-requests/{id}/approve takes an optional body; empty still just approves).
2. **College gyms.** Member categories (general / hosteller / day scholar / staff); hostellers are fee-exempt and never billed or reminded. Roll number, department, year, hostel; filters, CSV import/export.
3. **Payment proof.** A UTR can be used once, bulk approve, verifier on the receipt PDF, collections report by day / method / verifier / category with CSV, overdue ageing with bulk remind, semester vacation bulk freeze.
4. **Reminders.** Due tomorrow, due today, overdue 1 / 3 / 7 days. WhatsApp uses the gym's linked template, or the platform AiSensy campaign WHATSAPP_DUE_REMINDER_CAMPAIGN (default `remainder_before_due, no variables) for "due tomorrow" and the manual Remind. Templates can say how many variables they have (whatsapp_param_count).
5. **Sidebar.** On tablets and desktop the sidebar stays on every page (pages opened from it no longer cover it), "More" moved into sidebar links, and the sidebar collapses to icons.
6. **Platform.** Lifetime-free gyms, the web super admin control center, and the app's admin screens open it (gym and user rows, settings).

## New in v0.2.3 (LTS)

1. **Live notifications.** Bell badge on every home screen, 30 s refresh + on resume, in-app pop-up with chime and vibration, browser notifications (permission asked on bell tap). Push while the app is closed still needs Firebase config (FCM) in the mobile app.
2. **Personal / Gym toggle** on member and trainer home screens (uses `POST /auth/switch-workspace`).
3. **Trainers.** "Add trainer" invites by REP ID or QR scan; removing a trainer now also revokes their staff access and hides them from Staff (existing removed trainers are fixed on startup).
4. **Shop.** `/shop/recommended` by the user's goal, ratings, goal tags, featured filter, conversions/commission entered from partner reports, super admin "Shop products" screen.
5. **Fixes.** Workout summary shows top weight, profile back button, one Settings page (Light / Dark / System), super admin password synced from `SUPERADMIN_PASSWORD` on startup.

## New in v0.2.2 (LTS)

1. **REP ID for everyone.** Each user has a short unique ID (e.g. `REP7K2M9Q`) on their profile. A gym invites a member or trainer by REP ID; nothing is granted until they accept (in-app notification + Invitations list).
2. **One identity, two codes.** Members join with the gym code, trainers with `TR-<gym code>`. Owners no longer create member or trainer accounts; onboarding is just Gym owner or Individual.
3. **Notifications and email.** In-app notifications now work in personal mode; dashboards ask unverified users to verify their email with a code.
4. **Shop.** Amazon and Nutrabay products with merchant, featured, search, more categories, Amazon disclosure and click stats (`/shop/admin/stats`).
5. **Fixes.** Activities stuck "waiting to upload", no food/water logs on future dates, profile/gym settings links, compact AI allowance, super admin bootstrap from `SUPERADMIN_EMAIL`/`SUPERADMIN_PASSWORD`.

## New in v0.2.1

1. **Workout status.** A plan day shows In progress after your first set and Completed once you finish, instead of Start again.
2. **AI plans match your choices.** 4 days with full body gives 4 full-body days; the app's answers are no longer rejected.
3. **Analytics by period.** Workout volume by day, week, month or year.
4. **Trainers join gyms.** An independent trainer asks with the gym code ("Join as trainer"); owners approve, or add a trainer by their REPSI ID.
5. **Fixes.** Goal editing ("Unknown focus area"), CRM stage names, gym name on the switch screen, dark-mode text, water edit on Nutrition, AI plan layout. New `scripts.make_superadmin`.

## New in v0.2.0

1. **Reliable GPS tracking.** The app reconnects on its own when the signal drops, switches between fused and raw GPS, and asks for a battery-optimisation exemption on Android.
2. **Weekly planner.** Plan each weekday with one or more workout days (for example "Monday: Chest + Biceps") and get split suggestions.
3. **Easier workout editing.** Add, replace, reorder or swipe to remove exercises. Exercise search fixes typos ("Did you mean…?").
4. **Water editing and Settings.** Remove a wrong entry, add any amount and change your goal. Settings covers theme, language and updates.
5. **Owner tools in the app, plus an AI coach you drive with options.** The coach answers questions you pick from a list instead of a free-text chat. The app also tells you when a new version is out.

## Tech stack

| Part | Stack |
|---|---|
| API | FastAPI, SQLAlchemy 2, Pydantic 2. PostgreSQL in production, SQLite in dev and tests |
| App (Android, web PWA, desktop) | Flutter, Riverpod, go_router |
| Marketing site and classic web | Next.js 16, React 19, Tailwind 4 |
| Desktop shell | Tauri |
| Ops | Docker Compose on a VPS, GitHub Actions |

## Repository layout

```text
app/api       FastAPI backend (tests in app/api/tests)
app/mobile    Flutter app: Android, the my.repsi.app PWA, Windows and Linux
app/web       Next.js site and web dashboard
app/desktop   Tauri desktop wrapper
deploy/       VPS deploy scripts (API and PWA)
docs/         Runbooks and feature docs
.github/      CI, API deploy, PWA deploy and release workflows
```

## Getting started

### API
```bash
cd app/api
uv sync
uv run uvicorn app.main:app --reload --port 8000
uv run pytest -q
```
Do not run the API against `app/api/.env` as-is, because it points at production. For local runs, set `DATABASE_URL` to a SQLite file and `ENVIRONMENT=development`.

### Flutter app
```bash
cd app/mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
flutter analyze && flutter test
```

### Web
```bash
cd app/web
npm install
npm run dev
npx eslint . && npx tsc --noEmit && npm run build
```

## Releases and deploys

- **API:** a push to `master` runs CI, then `Deploy API` ships to the VPS.
- **my.repsi.app (PWA):** a push that changes `app/mobile` runs `Deploy my.repsi.app`.
- **Apps:** pushing a tag `vX.Y.Z` runs `Release`, which builds the APK, Windows, Linux and web zip.

```bash
git tag -a v0.3.0 -m "v0.3.0 LTS"
git push repsi-core v0.3.0
```

When you release, bump `LATEST` in `app/api/app/api/v1/app_release.py` so installed apps show the update prompt.

Operations: [docs/RUNBOOK_OPERATIONS.md](docs/RUNBOOK_OPERATIONS.md) and [docs/RUNBOOK_VPS_DEPLOY.md](docs/RUNBOOK_VPS_DEPLOY.md).

## Contact

- **Phone / WhatsApp:** 8667783321 ([WhatsApp](https://wa.me/918667783321))
- **Email:** [contact@repsi.app](mailto:contact@repsi.app)
- **Instagram:** [@repsi.app](https://instagram.com/repsi.app) · **LinkedIn:** [repsi](https://linkedin.com/company/repsi)

## License

Proprietary. All rights reserved.
