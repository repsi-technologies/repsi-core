# Dashboard migration: Next.js → Flutter (web + desktop)

Goal: one Flutter app (`app/mobile`) serves members, trainers, owners/staff, independent users and superadmins on Android, iOS (PWA), Web and Windows/Linux. Next.js keeps only the public marketing site and the public pay/site pages.

Starting point (2026-12-03): Next.js has ~100 workspace/app routes and a 3.5k-line `lib/api.ts`. Flutter already covers the member, trainer, personal and auth flows (~180 files, 25 routes), plus thin owner screens (dashboard, members, finance, staff, admin).

**Decision (2026-12-03):** the Flutter app at my.repsi.app is the single signed-in experience. repsi.app's Log in / Sign up hand over to it (`app/web/middleware.ts`; `?web=1` or a `redirect=` param keeps the classic web login for screens not ported yet). The owner sidebar lists every web-only screen under "On the web" (`ClassicWeb` in `app/mobile/lib/core/web/classic_web.dart`); delete each link as its screen is ported, and delete the Next.js dashboard routes once the list is empty.

Rule for every phase: a Next.js screen is deleted only after its Flutter replacement is at parity, tested, and used in production for one release.

## Phase 0 — Foundation (blocks everything)
- [x] Responsive app shell: `RepsiAdaptiveScaffold` (`shared/navigation/repsi_adaptive_scaffold.dart`): bottom bar <720px, icon rail 720–1023px, labelled sidebar ≥1024px. Used by the owner, trainer, member and admin shells.
- [x] Sidebar shortcuts (`RepsiSideLink`): owner gets Add member, Business insights, Notifications.
- [ ] Grow the sidebar to the full Next menu (memberships, payments, classes, reports, settings…) as those screens get ported.
- [x] `maxBodyWidth` caps phone-first pages on wide screens (member 840, trainer 1080, owner/admin 1280).
- [x] Path URL strategy (`/members/42`, no `#`); `tool/serve_web.py` (launch config `flutter-web`, port 5180) serves the build locally with the same index.html fallback as Caddy.
- [x] Deep links survive session restore and sign-in via `?from=` (`RouteNames.withReturnTo` / `returnTo`, same-app paths only). `/` and unknown URLs go to the splash.
- [x] `?from=` survives the OTP, Google and complete-profile steps (`rememberReturnTo`/`takeReturnTo` in `features/auth/post_sign_in.dart`). Owners without an active gym pick one first.
- [ ] Decide on workspace-prefixed URLs (`/:workspace/members/:id`, like Next) before porting more screens, so old Next links can redirect 1:1.
- [ ] Web auth: token storage on web (secure_storage falls back to localStorage, so harden it: short-lived access token + refresh), Google sign-in on web, `session_hint`/personal-mode handling, workspace switcher (`POST /auth/switch-workspace`).
- [ ] Shared UI kit from `app/web/DESIGN.md`: buttons, inputs, dialogs, sheets, toasts, empty/loading/error states, status badges, date-range picker.
- [x] Data table: `RepsiDataTable` (`shared/widgets/repsi_data_table.dart`): server-side sort and pagination callbacks, row selection with select-all, selectable cell text, card layout on phones. No new package.
- [ ] Table extras: column picker, sticky header for long pages, filter bar component.
- [ ] Form framework: validation, dirty-state guard, keyboard (Tab/Enter) behaviour, autofill hints.
- [x] File export: `core/files/file_export.dart`: `saveFile` (browser download on web, Downloads/documents folder on native) and `saveCsv` (UTF-8 BOM, quoting, formula-injection guard).
- [ ] CSV/XLSX import and document upload on web (needs `file_picker`).
- [ ] PDF receipts and printing (`pdf` + `printing`).
- [ ] Charts for analytics (`fl_chart` already present).
- [ ] Renderer and performance: today `main.dart.js` is 5.8 MB (1.6 MB gzipped) plus CanvasKit. Add deferred imports per role, consider `--wasm`, and make sure Caddy serves gzip/zstd.
- [ ] Desktop: enable Flutter Windows + Linux targets and replace the Tauri wrapper (`app/desktop`, which currently ships the Next build).
- [ ] CI: `flutter analyze`, unit/widget tests, `integration_test` on Chrome; web build artefact + deploy to the dashboard subdomain (Caddy).

## Phase 1 — Owner daily operations (highest usage)
- [ ] Owner dashboard (`/:ws/dashboard`) — KPIs, expiring memberships, dues, today's check-ins.
- [ ] Members: directory, search/filter/sort, add member, duplicate detection, profile (notes, history, documents, status changes), CSV import/export.
- [x] Membership plans: create, edit, remove/deactivate, show inactive (`membership_plans_view.dart`).
- [ ] Memberships: assign/renew/extend/freeze/cancel from the member page, offers & coupons, history.
- [x] Manual payment review: list, search, receipt image, approve / reject with reason (`features/gym_admin/views/payment_approvals_view.dart`).
- [ ] Payments: record manual/partial payment, invoices + receipts (PDF/print), refunds, receipts & day close.
- [ ] Attendance: check-in (QR scanner + manual), kiosk display mode, history, reports.
- [ ] Notifications inbox.

## Phase 2 — Gym management
- [ ] Trainers: list, add, assign clients.
- [ ] Classes and schedule.
- [ ] Workouts and programs builder (`/workouts`, `/workouts/programs/:id`).
- [ ] Nutrition / diet plans.
- [ ] Expenses.
- [ ] Machines/equipment.
- [ ] Reports, analytics, insights, activity log (exports to CSV/PDF).
- [ ] CRM / leads.
- [ ] Broadcasts + WhatsApp templates, chat + chat reports.
- [ ] Settings: gym profile, team & roles, billing/subscription, payment gateway settings, support.
- [ ] Website builder (`/website`) — decide: port, or keep in Next (it edits the public site).

## Phase 3 — Remaining role surfaces (parity check against existing Flutter)
- [ ] Member portal (16 Next routes): confirm each exists in `features/member` on wide layouts: dashboard, membership, payments, QR, attendance, classes, workout, exercises, diet, progress, running, documents, trainer, AI coach, integrations, profile.
- [ ] Trainer portal (11 routes) vs `features/trainer` + `features/coaching`.
- [ ] Independent mode (10 routes incl. onboarding, shop) vs `features/personal`.
- [ ] Onboarding: signup, business/gym setup wizard, plans, team invites, completion.
- [ ] Auth extras: forgot/reset password, verify email, invite accept (web deep links from emails must open Flutter routes).
- [ ] Gym join requests and invitations.

## Phase 4 — Superadmin
- [ ] 14 routes: dashboard, gyms/workspaces, users, members, trainers, subscriptions, payments, notifications, support, AI, audit logs, content growth, health, settings. Separate route guard; consider a separate build entrypoint so the code isn't shipped to gyms.

## Phase 5 — Stays on the web stack
- [ ] Marketing (`app/(marketing)`, ~36 routes): keep Next.js, or convert to a static site. Needs SEO.
- [ ] Public gym sites (`/site/[slug]`) and payment pages (`/pay/*` — gateway redirects): keep as HTML.
- [x] Log in / Sign up on repsi.app redirect to my.repsi.app (`/auth/login`, `/auth/signup`; plan/UTM params kept).

## Phase 6 — Cutover and cleanup
- [ ] Redirect old Next dashboard URLs → Flutter URLs (Caddy rules) so bookmarks and email links keep working.
- [ ] Port Playwright e2e (`e2e/*.spec.ts`, incl. `independent.spec.ts`) to Flutter `integration_test`; keep API pytest unchanged.
- [ ] Delete migrated Next code: `app/(workspace)`, `app/independent`, `app/onboarding`, `app/superadmin`, `app/dashboard`, unused `features/*`, `lib/api.ts` methods, workspace-only components.
- [ ] Update `CLAUDE.md`, `app/web/AGENTS.md`, `.claude/skills/*` (dashboard UI, verification, testing), `docs/RUNBOOK_OPERATIONS.md`.
- [ ] Release: Android, Windows, Linux builds and the web dashboard from one tag.

## Risks to watch
- Text selection, Ctrl+F, browser autofill and accessibility are weaker in Flutter web: enable semantics and `SelectionArea` on data screens.
- First-load size on cheap phones.
- Printing receipts: needs a proper PDF path.
- Tokens in browser storage: XSS exposure is the same as now, but review it.
