"""SaaS plan catalogue: the single backend source for REPSI subscription plans, prices and entitlements.

Described in docs/payments/pricing.md. After an edit run `python -m scripts.export_plan_catalog` (the website's
price list). The database copy is refreshed when the API starts, or with `python -m scripts.sync_saas_plans`.
Amounts are integer minor units (paise/cents) and are the total for one billing period, with no tax added.
"""

# Currencies the payment provider may charge. The others are shown on the price list, but can't be paid
# online until international payments are switched on with the provider.
ENABLED_CURRENCIES = {"INR"}
PRICE_CURRENCIES = ("INR", "USD", "EUR", "GBP")

# The three plans on sale. Every one has every feature; they differ in size, branches and support.
# The codes end in _v2 because "growth" and "pro" already belong to retired packages.
TIER_CODES = ("basic_v2", "growth_v2", "pro_v2")
TIER_CYCLES = {"monthly": 1, "annual": 12}
# code: {currency: (monthly, yearly)}
TIER_PRICES = {
    "basic_v2": {"INR": (29900, 299900), "USD": (1900, 19000), "EUR": (1700, 17000), "GBP": (1500, 15000)},
    "growth_v2": {"INR": (49900, 499900), "USD": (3900, 39000), "EUR": (3500, 35000), "GBP": (2900, 29000)},
    "pro_v2": {"INR": (99900, 999900), "USD": (7900, 79000), "EUR": (6900, 69000), "GBP": (5900, 59000)},
}
# Each branch after the first, on the plans that allow more than one. The first BRANCH_STEP extra branches
# cost the first price; every branch after those costs the second.
# code: {currency: ((monthly, yearly), (monthly, yearly))}
BRANCH_STEP = 4
BRANCH_PRICES = {
    "growth_v2": {"INR": ((34900, 349900), (24900, 249900)), "USD": ((2700, 27000), (1900, 19000)),
                  "EUR": ((2400, 24000), (1700, 17000)), "GBP": ((2000, 20000), (1500, 15000))},
    "pro_v2": {"INR": ((69900, 699900), (49900, 499900)), "USD": ((5500, 55000), (3900, 39000)),
               "EUR": ((4900, 49000), (3500, 35000)), "GBP": ((3900, 39000), (2900, 29000))},
}
MAX_EXTRA_BRANCHES = 199
# Setting up the account and bringing in the member list: a one-time charge with the first payment, for a business
# that has never paid Repsi before. Plans not listed here have free setup. Only rupees are decided so far.
SETUP_CODE = "setup"
SETUP_FEES = {"basic_v2": {"INR": 49900}}
PRIORITY_SUPPORT = ("pro_v2",)

# Pick-your-own plan (0.3.1 to 1.0.0): a smaller Basic plan plus the extras in ADDONS below. Retired.
FLEX_PLAN_CODE = "flex"

# code: (name, rank, public). Everything that isn't public is retired: a gym already paying for it keeps
# renewing it. Moving to a higher rank starts now for the price difference; a lower one waits for the renewal.
PLANS = {
    "flex": ("Basic (2026)", 5, False),
    "basic_v2": ("Basic", 6, True),
    "growth_v2": ("Growth", 7, True),
    "pro_v2": ("Pro", 8, True),
    "lite": ("Lite", 10, False),
    "starter": ("Starter", 20, False),
    "growth": ("Growth (2026)", 30, False),
    "pro": ("Pro (2026)", 40, False),
    "enterprise": ("Enterprise", 50, False),
}

# Limits: -1 = unlimited. For the plans on sale these are per branch: each extra branch adds them again.
LIMITS = {
    "basic_v2": {"members": 100, "trainers": 2, "staff": 2, "branches": 1},
    "growth_v2": {"members": -1, "trainers": 10, "staff": 10, "branches": 1},
    "pro_v2": {"members": -1, "trainers": -1, "staff": -1, "branches": 1},
    # Raised from 50 members when the plans changed, so nobody pays the same for less.
    "flex": {"members": 100, "trainers": 3, "staff": 3, "branches": 1},
    "lite": {"members": 20, "trainers": 1, "staff": 1, "branches": 1},
    "starter": {"members": 50, "trainers": 3, "staff": 3, "branches": 1},
    "growth": {"members": 150, "trainers": 10, "staff": 10, "branches": 1},
    "pro": {"members": 400, "trainers": 30, "staff": 30, "branches": 3},
    "enterprise": {"members": -1, "trainers": -1, "staff": -1, "branches": -1},
}

# Every plan has every feature, the retired ones too. Keys match require_feature(...) call sites.
_ALL = tuple(PLANS)
FEATURE_PLANS = {key: _ALL for key in (
    "member_management", "qr_attendance", "payment_records", "basic_workouts", "basic_dashboard", "membership_reminders",
    "data_export", "trainer_management", "ai_assistant", "ai_workouts", "member_portal", "growth_analytics", "ai_insights",
    "member_broadcasts", "structured_workouts", "diet_plans", "sales_crm", "classes", "expense_tracking", "gym_website",
    "multi_branch", "advanced_analytics", "custom_domain")}
# Not part of the plans on sale: only the retired packages that listed them.
FEATURE_PLANS["whatsapp_automation"] = ("pro", "enterprise")
FEATURE_PLANS["api_access"] = ("enterprise",)

# --- extras on the retired pick-your-own plan --------------------------------------------------------
# Only sizes are still charged for. The tools once sold as extras (CRM, website, diet plans...) are part of
# every plan now, so a gym that bought one keeps it and its next renewal no longer includes the price.
# `monthly` is paise per unit per month; longer billing uses CYCLES. Codes are stored on subscriptions and orders.
ADDONS = {
    "members_50": {"name": "50 more members", "monthly": 9900, "max_qty": 15, "limits": {"members": 50}},
    "members_unlimited": {"name": "Unlimited members", "monthly": 149900, "limits": {"members": -1}},
    "team_5": {"name": "5 more trainers and 5 more staff", "monthly": 9900, "max_qty": 20,
               "limits": {"trainers": 5, "staff": 5}},
    "branch": {"name": "Extra branch", "monthly": 29900, "max_qty": 50, "limits": {"branches": 1}},
}
# code: what it used to cost a month, so a gym that switches plans is credited for what it already paid.
INCLUDED_ADDONS = {"crm": 19900, "website": 19900, "diet": 14900, "classes": 14900, "broadcasts": 14900,
                   "ai_insights": 14900, "expenses": 9900}
FLEX_MONTHLY = 29900

# cycle: (months, percent of the monthly price paid per month)
CYCLES = {"monthly": (1, 100), "quarterly": (3, 90), "half_yearly": (6, 75), "annual": (12, 65)}


def cycle_amount(monthly_minor: int, cycle: str) -> int:
    """Total for one billing period in paise: the discounted monthly price in whole rupees x months."""
    months, percent = CYCLES[cycle]
    return (monthly_minor // 100 * percent + 50) // 100 * 100 * months


def branch_total(plan_code: str, currency: str, cycle: str, extra: int) -> int:
    """Price of `extra` branches after the first, for one billing period."""
    at = 0 if cycle == "monthly" else 1
    first, later = BRANCH_PRICES[plan_code][currency]
    return min(extra, BRANCH_STEP) * first[at] + max(0, extra - BRANCH_STEP) * later[at]


def plan_catalog() -> dict:
    """The plans on sale with their prices in each currency, as the API and website show them."""
    def pair(p):
        return {"monthly": p[0], "annual": p[1]}

    return {
        "currencies": [{"code": c, "payable": c in ENABLED_CURRENCIES} for c in PRICE_CURRENCIES],
        "branch_step": BRANCH_STEP,
        "max_extra_branches": MAX_EXTRA_BRANCHES,
        "plans": [{
            "code": code, "name": PLANS[code][0], "limits": LIMITS[code],
            "prices": {c: pair(TIER_PRICES[code][c]) for c in PRICE_CURRENCIES},
            "branch_prices": ({c: [pair(p) for p in BRANCH_PRICES[code][c]] for c in PRICE_CURRENCIES}
                              if code in BRANCH_PRICES else None),
            "free_setup": code not in SETUP_FEES, "setup_fee": SETUP_FEES.get(code),
            "priority_support": code in PRIORITY_SUPPORT,
        } for code in TIER_CODES],
    }


# The 14-day trial and grandfathered gyms get this plan's entitlements.
TRIAL_PLAN_CODE = "growth_v2"

# code -> [(billing_cycle, period_months, currency, amount_minor)]
PRICES = {
    **{code: [(cycle, months, currency, pair[i]) for currency, pair in prices.items()
              for i, (cycle, months) in enumerate(TIER_CYCLES.items())] for code, prices in TIER_PRICES.items()},
    "flex": [(cycle, months, "INR", cycle_amount(FLEX_MONTHLY, cycle)) for cycle, (months, _) in CYCLES.items()],
    "lite": [
        ("monthly", 1, "INR", 19900),
        ("quarterly", 3, "INR", 53700),
        ("half_yearly", 6, "INR", 89400),
        ("annual", 12, "INR", 154800),
        ("monthly", 1, "USD", 900),
        ("quarterly", 3, "USD", 2400),
        ("half_yearly", 6, "USD", 4000),
        ("annual", 12, "USD", 7000),
        ("monthly", 1, "EUR", 800),
        ("quarterly", 3, "EUR", 2200),
        ("half_yearly", 6, "EUR", 3600),
        ("annual", 12, "EUR", 6200),
        ("monthly", 1, "GBP", 700),
        ("quarterly", 3, "GBP", 1900),
        ("half_yearly", 6, "GBP", 3200),
        ("annual", 12, "GBP", 5500),
        ("monthly", 1, "AED", 3300),
        ("quarterly", 3, "AED", 8900),
        ("half_yearly", 6, "AED", 14900),
        ("annual", 12, "AED", 25700),
    ],
    "starter": [
        ("monthly", 1, "INR", 49900),
        ("quarterly", 3, "INR", 134700),
        ("half_yearly", 6, "INR", 225000),
        ("annual", 12, "INR", 390000),
        ("monthly", 1, "USD", 1900),
        ("quarterly", 3, "USD", 5100),
        ("half_yearly", 6, "USD", 8500),
        ("annual", 12, "USD", 14800),
        ("monthly", 1, "EUR", 1600),
        ("quarterly", 3, "EUR", 4300),
        ("half_yearly", 6, "EUR", 7200),
        ("annual", 12, "EUR", 12500),
        ("monthly", 1, "GBP", 1400),
        ("quarterly", 3, "GBP", 3800),
        ("half_yearly", 6, "GBP", 6300),
        ("annual", 12, "GBP", 10900),
        ("monthly", 1, "AED", 6900),
        ("quarterly", 3, "AED", 18600),
        ("half_yearly", 6, "AED", 31100),
        ("annual", 12, "AED", 53800),
    ],
    "growth": [
        ("monthly", 1, "INR", 99900),
        ("quarterly", 3, "INR", 269700),
        ("half_yearly", 6, "INR", 449400),
        ("annual", 12, "INR", 778800),
        ("monthly", 1, "USD", 3900),
        ("quarterly", 3, "USD", 10500),
        ("half_yearly", 6, "USD", 17500),
        ("annual", 12, "USD", 30400),
        ("monthly", 1, "EUR", 3400),
        ("quarterly", 3, "EUR", 9200),
        ("half_yearly", 6, "EUR", 15300),
        ("annual", 12, "EUR", 26500),
        ("monthly", 1, "GBP", 2900),
        ("quarterly", 3, "GBP", 7800),
        ("half_yearly", 6, "GBP", 13100),
        ("annual", 12, "GBP", 22600),
        ("monthly", 1, "AED", 14500),
        ("quarterly", 3, "AED", 39200),
        ("half_yearly", 6, "AED", 65300),
        ("annual", 12, "AED", 113100),
    ],
    "pro": [
        ("monthly", 1, "INR", 199900),
        ("quarterly", 3, "INR", 539700),
        ("half_yearly", 6, "INR", 899400),
        ("annual", 12, "INR", 1558800),
        ("monthly", 1, "USD", 7900),
        ("quarterly", 3, "USD", 21300),
        ("half_yearly", 6, "USD", 35500),
        ("annual", 12, "USD", 61600),
        ("monthly", 1, "EUR", 6800),
        ("quarterly", 3, "EUR", 18400),
        ("half_yearly", 6, "EUR", 30600),
        ("annual", 12, "EUR", 53000),
        ("monthly", 1, "GBP", 5800),
        ("quarterly", 3, "GBP", 15700),
        ("half_yearly", 6, "GBP", 26100),
        ("annual", 12, "GBP", 45200),
        ("monthly", 1, "AED", 28900),
        ("quarterly", 3, "AED", 78000),
        ("half_yearly", 6, "AED", 130100),
        ("annual", 12, "AED", 225400),
    ],
    "enterprise": [
        ("monthly", 1, "INR", 399900),
        ("quarterly", 3, "INR", 1079700),
        ("half_yearly", 6, "INR", 1799400),
        ("annual", 12, "INR", 3118800),
        ("monthly", 1, "USD", 14900),
        ("quarterly", 3, "USD", 40200),
        ("half_yearly", 6, "USD", 67200),
        ("annual", 12, "USD", 116400),
        ("monthly", 1, "EUR", 12900),
        ("quarterly", 3, "EUR", 34800),
        ("half_yearly", 6, "EUR", 58200),
        ("annual", 12, "EUR", 100800),
        ("monthly", 1, "GBP", 10900),
        ("quarterly", 3, "GBP", 29400),
        ("half_yearly", 6, "GBP", 49200),
        ("annual", 12, "GBP", 85200),
        ("monthly", 1, "AED", 54900),
        ("quarterly", 3, "AED", 148200),
        ("half_yearly", 6, "AED", 247200),
        ("annual", 12, "AED", 428400),
    ],
}
