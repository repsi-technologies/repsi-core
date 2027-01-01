# Costs and traffic in super admin: design

Approved by the owner in chat on 1 January 2027 ("Build it all"). Starts from released 470b515.

**Why:** the owner wants to see, in one place, what Repsi spends on Gemini, what the Fast2SMS WhatsApp codes
cost and whether they arrive, and how many people visit repsi.app and press its buttons.

**Not in this version:** hosting costs, exact Google bills (Google offers no cost figure to an API key), visits
from before the release, tracking of my.repsi.app, `/site/[slug]` gym pages, `/pay` or the kiosk.

## Approaches

1. **Our own records plus Fast2SMS's reports (picked).** Uses the AI log that exists, adds a small message log and an
   anonymous visit counter. One page, no new accounts, no cookies.
2. Google Analytics and the Google Cloud billing export. Exact bill, but needs a BigQuery export, a service account
   and a cookie notice, and the numbers stay on other sites.
3. A hosted tool (Plausible, PostHog). Good charts, another bill, and nothing about Gemini or Fast2SMS.

## What is built

- **Gemini:** price per model ($0.30 / $2.50 for 3.5 Flash-Lite, $0.25 / $1.50 for 3.1 Flash-Lite, from Google's
  pricing page on 1 January 2027). Free backup AI costs 0. A person's own key costs 0. Tokens of answers we threw away
  count. The monthly ₹ limit uses the corrected cost.
- **Messages:** every sign-in code and account email leaves a row with channel, provider, purpose and result, never the
  phone, address or code. Totals add gym messages and super admin campaigns.
- **Fast2SMS:** wallet balance (`POST /dev/wallet`) and delivery totals (`GET /dev/whatsapp_summary`, at most 30 days per
  call). Cost is the owner's rate per message when set, else what left the wallet between readings.
- **repsi.app:** page visits, visitors per day, where they came from, phone or computer, and presses on Start free, Sign
  in, Download, Contact. No cookie, no stored network address; the code that tells two visitors apart changes daily and is
  erased the day after.
- **Alerts** (in "Needs you", as an admin notification and by email to super admins, once per episode): wallet under the
  owner's limit (₹100 to start), Gemini at 80% and 100% of the month's limit, and 3 or more failed WhatsApp codes in an
  hour that are at least 30% of those sent.
- **Customer steps:** visitors, pressed Start free, signed up (new gyms plus people training alone), first payment.
- **Monthly profit:** money received minus Gemini and Fast2SMS, six months. Shown only with the billing permission.
- **Home:** four small cards linking to the page. The old `/superadmin/dashboard` page, which showed made-up server
  numbers, now opens Home.

## Found on the way, fixed here

Home's "Revenue" read only the old payments table, which nothing writes any more. It now also counts paid subscription
orders, minus refunds.

## Rules

- `analytics.read` to see the page, `settings.write` to change rates and limits, `billing.read` for money received.
- A figure we don't have is shown as not known, never as 0.
- A failure to record a message or visit never stops a sign-in or a page.
- Colours, cards and fonts stay as they are.
