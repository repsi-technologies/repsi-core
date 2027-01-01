# Costs and traffic Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans. The owner said "Build it all", so it is
> carried out natively in one session, without a second sign-off.

**Goal:** One super admin page for Gemini spend, Fast2SMS wallet and messages, repsi.app traffic, alerts and profit.

**Architecture:** New tables hold anonymous facts (message, visit, wallet reading). `services/platform_costs.py` reads them
and the existing AI, payment and delivery tables; `/superadmin/control/costs*` serves one page. A 15-minute job reads the
wallet and raises alerts.

**Tech Stack:** FastAPI, SQLAlchemy 2, Next.js 16, recharts through `components/superadmin/kit.tsx`.

**Spec:** `docs/superpowers/specs/2027-01-01-costs-and-traffic-design.md`

## Global Constraints

- Never store or log a phone number, code, email address, IP address or API key in the new tables.
- Times are naive UTC, days are UTC, like the rest of the control center.
- New tables only (`create_all`); no column changes.
- Unknown figures are `null` and shown as "–" or "Not known".

## Review Focus

- Fast2SMS is down or answers oddly: the page still loads, with the last reading and a plain reason.
- A wallet top-up between readings must not count as negative spending.
- Range longer than 30 days: Fast2SMS totals are asked for in parts and added up.
- Bots and repeated posts to the public visit address don't fill the table or count as visitors.
- Logging a message fails (database error): sign-in still works.

## Tasks

- [ ] **1. Gemini cost.** `config.py` `AI_MODEL_PRICES`, `AI_USD_TO_INR=94`; `ai_core.estimate_cost_inr(tokens_in, tokens_out, model=None)`,
  `ai_core.COST_STATUSES`, `ai_core.cost_rows(db, since, until=None, by=None)`; `ai.py` usage endpoint uses them.
  Tests: price per model, backup AI is free, own key is free, thrown-away answers count, budget stops at the real cost.
- [ ] **2. Messages and wallet.** `models/platform_usage.py` (`MessageLog`, `WalletReading`, `SiteEvent`), `services/message_log.py`
  `record(db, channel, provider, purpose, status, error=None)`, `services/fast2sms.py` `read_wallet(db)`, `latest_wallet(db)`,
  `whatsapp_totals(start, end)`. Tests: success, rejection, uncertain, log failure, both summary shapes, chunks, top-up.
- [ ] **3. Visits.** `POST /site/event` (text body) in `site_content.py`, `services/site_traffic.py`; web `components/marketing/visit-counter.tsx`.
  Tests: first visit of the day, bots, bad input, size limit, no address stored, cleanup.
- [ ] **4. Page data, alerts, profit.** `services/platform_costs.py`, `platform_metrics.subscription_income`, job `cost_checks`, tasks list.
  Tests: permissions, money hidden without billing.read, refunds, alerts once per episode, funnel.
- [ ] **5. Web.** `/superadmin/costs`, Home cards, menu, old dashboard redirect, AI usage prices, privacy text, e2e test.
- [ ] **6. Verify.** Full pytest, eslint, tsc, build, Playwright, pictures before and after.
