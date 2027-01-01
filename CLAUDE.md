# REPSI

Multi-tenant gym management SaaS. Monorepo:

- `app/api` — FastAPI + SQLAlchemy 2 + Pydantic 2. SQLite in tests/dev, PostgreSQL in production.
- `app/web` — Next.js 16 (App Router) + React 19 + Tailwind 4 + Radix UI. Public site, gym pages (`/site/[slug]`), tablet check-in (`/kiosk`) and plan checkout (`/pay`) only. No sign-in, no gym/member dashboard and no super admin: those live in Flutter, and `middleware.ts` redirects old addresses to my.repsi.app. See `app/web/AGENTS.md`: this Next.js differs from training data; read `app/web/node_modules/next/dist/docs/` before writing Next code.
- `app/company` — repsitechnologies.in, the Repsi Technologies company site. Small static Next.js app, no API; released on its own. See its README.
- `app/mobile` (Flutter: Android, iOS, web at my.repsi.app) — the whole product for owners, staff, trainers, members and personal users, and the super admin control center (`/admin`, `lib/features/admin/`; the server still writes its links as `/superadmin/...`, and `adminPath` maps them). `app/desktop` (Tauri) is a window onto my.repsi.app.

## Independent mode (personal fitness without a gym)

Users can use REPSI with no gym workspace. Details: `docs/INDEPENDENT_FITNESS_IMPLEMENTATION.md`.

- Same `User` identity for everyone; `users.fitness_mode = "independent"` marks independent users. Sign-up paths take `account_type: "independent"` (`/auth/signup`, `/auth/register/member`, `/auth/google`).
- Personal mode is a token with `mode: "personal"` and no `workspace_id` (`issue_session(user, "__personal__")`). `TenantContext.personal_mode` / `session_hint` carry it; any re-issue or `describe_user` call must pass `tenant.session_hint`, or a user who also belongs to a gym silently drops back into the gym.
- Personal data (`app/models/personal.py`, `/api/v1/personal`, `PersonalFitnessService`) is owned by `user_id`, never `workspace_id`. Always filter by `tenant.user_id`. It survives joining/leaving gyms and is erased in `AuthService.delete_account`; add any new personal table there too.
- Joining a gym goes through `GymJoinRequest` approval or an invitation, never auto-granted. Switching: `POST /auth/switch-workspace` (`workspace_id: null` = personal).
- Never store an unverified phone in `users.phone`/`phone_e164`: OTP sign-in looks users up by those columns.
- App: `app/mobile/lib/features/personal/`. Tests: `tests/test_independent_fitness.py`, `tests/test_independent_regressions.py`.

## Commands

- API tests: `cd app/api && .venv/Scripts/python.exe -m pytest -q` (`uv run pytest` where `uv` is on PATH)
- Web lint / types / build: `cd app/web && npx eslint . && npx tsc --noEmit && npm run build`
- Company site: `cd app/company && npx eslint . && npx tsc --noEmit && npm run build` (dev on port 3100)
- Web end-to-end: `cd app/web && npx playwright test` (builds the site, then starts it with a scratch SQLite API; never uses `app/api/.env`'s database). Report: `npx playwright show-report`.
- Background jobs: `cd app/api && python -m scripts.run_jobs --list`; backups: `python -m scripts.backup`. See `docs/RUNBOOK_OPERATIONS.md`.
- Schema changes go through `app/api/app/core/migrations.py` (additive only; there is no Alembic history).

## Non-negotiables

- Every tenant-owned query is scoped by `workspace_id` from `TenantContext`, never from the request body. Role checks happen on the backend.
- Inspect and reuse existing models, repositories, services, `lib/api.ts` methods and `components/ui` before adding new ones. No parallel member/user identities.
- Preserve history: lifecycle, status, payment and plan changes append records; they don't overwrite them.
- Never commit secrets, log tokens/PII, fake a provider success, or claim a test passed without running it. Ask before destructive commands or data deletion.

Specialized procedures live in `.claude/skills/` (tenant access, members, memberships, payments, WhatsApp, migrations, backend APIs, dashboard UI, verification), plus testing (`repsi-testing`), browser automation (`playwright-cli`), UI review (`web-design-guidelines`), the design system (`repsi-design-system`, see `app/web/DESIGN.md`) and image-to-code (`repsi-image-to-code`). Setup and versions: `docs/CLAUDE_SKILLS.md`.
