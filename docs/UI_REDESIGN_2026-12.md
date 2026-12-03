# REPSI Flutter redesign: entry, onboarding, desktop (Dec 2026)

Scope of this pass: phases 1–3 of the redesign brief (public entry, auth routing, two onboarding
journeys) plus desktop fixes for owner, admin and the shared sidebar. Screenshots:
`docs/screenshots/2026-12-redesign/`.

## What changed

**Entry**
- `/welcome` landing page (`features/public/landing/`): desktop split hero with product previews,
  two entry points (*I'm a Gym Owner* / *I'm an Individual*), Log in / Get started; stacked on phones.
- `/get-started`: "How will you use REPSI?" Signed out it picks the sign-up journey; signed in with
  no gym and no personal mode (e.g. a new Google account) it picks gym setup, personal fitness or
  joining a gym. Returning users never see it.
- Sign-in screens get a brand panel on the left at ≥1024px (`AuthLayout`).
- The old 3-slide intro carousel is gone; `/onboarding` redirects to `/welcome`.

**Two onboarding journeys**
- Sign-up is per journey: `/auth/signup?as=owner|individual` (`RouteNames.signupAs`). The choice rides
  through the WhatsApp-code and complete-profile steps (`rememberSignupIntent`).
- Gym owner: new `/owner/onboarding` wizard (`features/gym_owner/onboarding/`) on the existing
  `/onboarding/*` API: welcome → gym details (creates the gym, adopts the gym-scoped session) →
  hours & region → logo (optional) → launch. Progress is server-side, so it resumes after refresh,
  sign-out or on another device. Desktop: step rail + form; phone: progress bar + full-screen steps.
- Individual: personal onboarding is now 4 short steps (about you → goal → experience →
  preferences); editing from Profile keeps the single page.

**Routing (authentication ≠ authorization ≠ onboarding)**
- `homeFor(auth)` in `post_sign_in.dart` decides the landing page from the server's account data:
  unfinished gym → owner onboarding; no gym/no personal mode → get-started; else the role home.
- Bug fixed: `UserModel.needsModeChoice` could never be true (`hasGym` counts every non-independent
  USER as a member), so new accounts without a gym landed on an empty member dashboard. It now uses
  the server's `onboarding_required`.
- Owners with an unfinished gym are sent to setup instead of the gym pages.
- A failed submit on "Almost there" no longer bounces back to sign-in (router refresh lost `extra`).

**Google sign-in on the web**
- Web now requests an access token straight from Google Identity Services
  (`features/auth/google/`) instead of the deprecated `GoogleSignIn.signIn()`, which also fetched the
  People API profile and failed with the generic "Google Sign-In failed" message. Closing the
  window is a silent cancel; blocked pop-ups and server rejections show their real message.
- **Production config to check:** the API accepts a Google token only if its audience is in
  `GOOGLE_CLIENT_ID` / `GOOGLE_MOBILE_CLIENT_IDS`. The web client in `web/index.html` is
  `767151061908-1lgcr6hp1prujk4q7im1sn9q0gnqpfq6.apps.googleusercontent.com`; the production API's
  `GOOGLE_CLIENT_ID` must equal it (with `ENVIRONMENT=production` and it unset, `/auth/google`
  answers 503 "not configured"), and `https://my.repsi.app` must be an Authorized JavaScript origin
  of that client in Google Cloud. Android/iOS client IDs go in `GOOGLE_MOBILE_CLIENT_IDS`.

**Desktop**
- Shared breakpoints `core/responsive/responsive.dart`: mobile <600, tablet 600–1023 (icon rail),
  desktop ≥1024 (labelled sidebar), wide ≥1440.
- Sidebar shows who is signed in (name, role, gym) and opens the account menu (all roles).
- Owner dashboard: two-column grid on desktop (revenue, check-ins, inside now | today, quick
  actions, needs attention); phones unchanged.
- Platform admin: dashboard, Gyms, Users and Analytics were hardcoded sample numbers; they now read
  `/superadmin/overview`, `/system-health`, `/workspaces`, `/users`, `/revenue`, with tables on
  desktop and cards on phones.

## Not done yet (next passes)
- Member and trainer home screens are still phone layouts centred on desktop (capped width).
- Owner pages that open the classic web dashboard (trainers, classes, reports, settings) are not
  ported.
- Gym-member "join request" flow from get-started reuses the existing join-by-code screen.
