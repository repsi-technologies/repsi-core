# REPSI pricing: Basic, Growth and Pro

> Plan prices, limits and setup terms chosen by the owner in December 2026. The source of truth is
> `app/api/app/core/saas_catalog.py`. After a change run `python -m scripts.export_plan_catalog` (website price list).
> The database copy is refreshed when the API starts, or with `python -m scripts.sync_saas_plans`.
> **Extra-branch prices are drafts by Claude, still to be confirmed by the owner.**

Every plan has every feature. They differ in size, branches, setup and support.

| Monthly / yearly | Basic (`basic_v2`) | Growth (`growth_v2`) | Pro (`pro_v2`) |
|---|---:|---:|---:|
| INR | ₹299 / ₹2,999 | ₹499 / ₹4,999 | ₹999 / ₹9,999 |
| USD | $19 / $190 | $39 / $390 | $79 / $790 |
| EUR | €17 / €170 | €35 / €350 | €69 / €690 |
| GBP | £15 / £150 | £29 / £290 | £59 / £590 |
| Members per branch | 100 | unlimited | unlimited |
| Trainers / staff per branch | 2 / 2 | 10 / 10 | unlimited |
| Branches | 1 | any number | any number |
| Setup and member import | ₹499, once | free | free |
| Priority support | no | no | yes |

Extra branches a month, for the 2nd to 5th branch, then the 6th and later (draft):

| | Growth | Pro |
|---|---:|---:|
| INR | ₹349, then ₹249 | ₹699, then ₹499 |
| USD | $27, then $19 | $55, then $39 |
| EUR | €24, then €17 | €49, then €35 |
| GBP | £20, then £15 | £39, then £29 |

Paid yearly, a branch costs ten times the month (₹3,499 / ₹2,499 and ₹6,999 / ₹4,999 in rupees).

Only INR can be paid online today (`ENABLED_CURRENCIES`). The other currencies are shown on the website; charging them needs
international payments switched on with the payment provider. The server works out every total; the browser only sends
the plan, the cycle and the number of branches. 

### Setup on Basic
₹499 (`SETUP_FEES`), added to the first payment only, for a business that has never paid Repsi. It is its own line on the
checkout and the invoice (`setup`), is never part of a renewal, and is neither charged nor credited when moving up. An
unpaid order doesn't use it up. If two checkouts opened side by side are both paid, the second is marked for review so the
setup can be given back. The dollar, euro and pound amounts are not decided; the website only says there is a fee.

## Retired packages
New buyers can't choose these. A business already on one keeps it, at its price, until it switches. All of them now have
every feature, so only sizes are still charged for on the old pick-your-own plan.

### Pick-your-own (`flex`): ₹299 a month
100 members (raised from 50), 3 trainers, 3 staff and 1 branch.

| Extra (code) | Per month |
|---|---:|
| 50 more members (`members_50`), up to 15 packs | ₹99 |
| Unlimited members (`members_unlimited`) | ₹1,499 |
| 5 more trainers and 5 more staff (`team_5`) | ₹99 |
| Extra branch (`branch`) | ₹299 |

The tools once sold as extras (CRM, website, diet plans, classes, broadcasts, AI insights, expenses) are part of every plan.
They no longer add to a renewal, and what was paid for them counts as credit when switching.

Paying for 3 months saves 10%, 6 months 25%, a year 35%. The server works out every total and stores the chosen extras, with each
line's price, on the order. The browser only sends codes and quantities.

### Older packages
Amounts are totals per billing period in INR, GST-inclusive at whatever rate is set later. INR is the only enabled currency. USD, EUR, GBP and AED prices are stored but disabled.

| Plan (code) | Monthly | 3 months | 6 months | Annual |
|---|---:|---:|---:|---:|
| Lite (`lite`) | ₹199 | ₹537 | ₹894 | ₹1,548 |
| Starter (`starter`) | ₹499 | ₹1,347 | ₹2,250 | ₹3,900 |
| Growth (`growth`) | ₹999 | ₹2,697 | ₹4,494 | ₹7,788 |
| Pro (`pro`) | ₹1,999 | ₹5,397 | ₹8,994 | ₹15,588 |
| Enterprise (`enterprise`) | ₹3,999 | ₹10,797 | ₹17,994 | ₹31,188 |

## Limits (-1 = unlimited)
| Plan | Members | Trainers | Staff | Branches |
|---|---:|---:|---:|---:|
| Lite | 20 | 1 | 1 | 1 |
| Starter | 50 | 3 | 3 | 1 |
| Growth | 150 | 10 | 10 | 1 |
| Pro | 400 | 30 | 30 | 3 |
| Enterprise | -1 | -1 | -1 | -1 |

**Member grace:** the enforced limit is `floor(cap × 1.1)`, computed as `cap * 11 // 10` (so Lite allows 22 and Growth 165). Above that limit, only adding or reactivating members is blocked. Check-ins, renewals and payments always continue.

## Trial and lifecycle
- A 14-day trial with the new Growth plan and no card required. One trial per workspace and per owner; repeats are matched by email or phone.
- Grace lasts 7 days after `paid_until`, then the subscription goes `read_only`. A cancelled subscription goes straight to `read_only` at the period end.
- Existing gyms get grandfathered Growth trials until launch + 60 days.

## Read-only allowlist (writes still allowed)
Auth, attendance and check-ins, member payment records and payment-proof review, data export, billing (`/billing`, `/saas-billing`), notifications. All other writes return `402 SUBSCRIPTION_READ_ONLY`. Reads are never blocked.

## Refunds
Refunds are issued from the Cashfree dashboard only. The 7-day refund window applies to 6-month and annual plans, subject to the published terms. REPSI records refunds from verified webhooks.

## Changing a plan by hand

Super admin → Gym subscriptions → Plan puts a business on Basic, Growth or Pro, for example after a bank transfer
(`saas_billing.set_plan`). It changes the subscription that really limits the business and writes the reason to its history.

- Days already paid for are kept. A month or a year is added only when nothing is paid for now, or when "Add more paid time" is ticked.
- It records no payment, invoice or revenue, and the business pays no setup fee later.
- Refused: a plan too small for its members, trainers, staff or branches; a suspended business; one that is free for life.

The other buttons on that page change the same subscription (`suspend`, `restore`, `give_free_days`, `set_custom_limits`):

- **Suspend** makes a business read-only: people can look, and check-ins, member payments and exports still work. Paid and trial
  days keep running. **Restore** gives back only what those dates still allow.
- **Free access** adds days after the ones a business still has. A paying business stays a paying one with a later end date; any
  other is free until the days end, then read-only. "Free for life" is the same as on the business's own page.
- **Limits** can only raise the plan's limits (`saas_subscription.custom_limits`), so a bigger plan is never held back by them.
  Limits, suspensions and free access saved before December 2026 on the older record never took effect and still don't.
