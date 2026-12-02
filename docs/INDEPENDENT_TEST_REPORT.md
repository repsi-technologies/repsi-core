# Independent mode — review & test report (2026-12-02)

All testing used a scratch SQLite API (pytest / Playwright's own server). Nothing touched the production database that `app/api/.env` points at.

## Results

| Check | Result |
|---|---|
| API suite (`pytest -q`) | **391 passed** |
| Web `tsc --noEmit`, `eslint` (changed files), `npm run build` | passed |
| Web e2e `auth.spec.ts` + `independent.spec.ts` | 15 passed (after updating 1 test to the new phone rule) |
| Flutter `analyze` | 0 errors/warnings (1 pre-existing info in `login_view.dart:334`) |
| Flutter `test` | 116 passed |
| Manual run on a phone/emulator | **not done** |
| Live WhatsApp/Gemini providers | **not exercised** (tests use OTP test mode and mocked Gemini) |

## Bugs found and fixed

| # | Area | Bug | Fix |
|---|---|---|---|
| 1 | API | A gym member in personal mode was moved back to the gym by `/auth/session` refresh and `/auth/me` | Tokens carry personal mode through `TenantContext.session_hint` |
| 2 | API (security) | Email-only sign-up saved an unverified phone; the real owner of that number then signed into the attacker's account by WhatsApp OTP | Unverified numbers are never stored |
| 3 | API (privacy) | Account deletion left profile, measurements, GPS routes, food/water logs behind | Personal tables erased in `delete_account` |
| 4 | Mobile | WhatsApp sign-up was unreachable: login requests codes with `purpose: login` (404 for new numbers) and sign-up had no WhatsApp option | Sign-up screen now has "Send code on WhatsApp" (purpose `auth`) → verify → complete profile → independent account |
| 5 | Mobile | Resending a code on the verify screen always used `purpose: login`, failing for sign-ups | `VerifyOtpArgs.purpose` carried through |
| 6 | Web | Independent sign-up with a phone used email-only verification, so the phone was dropped | Entering a phone switches to WhatsApp + email verification |
| 7 | Web | Nutrition date and manual steps used the UTC date — logged to *yesterday* in India before 5:30 am | `localDateKey()` |

## New: sponsored partner Shop (revenue)

- API `/api/v1/shop`: users list active offers; outbound clicks are counted **anonymously** (no user id stored); super admins create/edit/deactivate offers and see click counts. Links must be `https://`. Every offer carries a "Sponsored" disclosure.
- REPSI never collects payment: "Visit store" opens the partner's own site/app.
- Mobile: **Shop** tile on the independent home. Web: **Shop** in the independent nav.
- No admin UI yet — offers are created via `POST /api/v1/shop/admin/offers`.

## Feature review (gaps vs. Strava / Hevy / MyFitnessPal)

- **Strava-like**: GPS walk/run tracking, privacy toggle and route wipe exist. Missing: segments, routes map export (GPX), weekly challenges, social feed/kudos.
- **Hevy-like**: sets/reps/weight logging, previous-set lookup, PRs, offline sync exist. Missing: rest timer notifications, supersets, plate calculator, routine sharing.
- **MyFitnessPal-like**: Indian/Tamil food catalog, custom foods, meal templates, water, calorie targets (Mifflin-St Jeor) exist. Missing: barcode scan, micronutrients beyond fibre (sodium, sugar, iron, calcium…), photo food logging.
- **Gemini**: AI coach (Q&A, substitutions, progress summary) with a medical safety guard already exists. Ideas: meal photo → calorie estimate, weekly AI plan adjustment from logged data.

## Revenue ideas

1. Affiliate/sponsored shop (done) → add contextual placement: protein offer after a strength session, electrolytes after a long run (clearly labelled).
2. Partner-funded challenges ("30-day protein challenge by X") with prize coupons.
3. REPSI Plus (optional, later): advanced analytics, unlimited AI, GPX export — keep core free.
4. Gym lead-gen: independent users near a gym get a "Try a free day" offer; charge gyms per qualified lead.
5. Brand-sponsored workout programs and recipe packs.

## Next review should cover

- Real-device pass (Android) of WhatsApp sign-up end to end with the live provider.
- Super-admin Shop management screen and partner click reporting.
- Light/dark visual pass and premium UI polish on the independent home, activity and nutrition screens.
- ASCI/consumer-law wording of the sponsored disclosure with a legal reviewer.
