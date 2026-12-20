"""SaaS plan catalogue: the single backend source for REPSI subscription plans, prices and entitlements.

Mirrors docs/payments/pricing.md (prices taken from app/web/lib/pricing-data.ts). Edit here, then run
`python -m scripts.sync_saas_plans`. Amounts are integer minor units (paise/cents), tax-inclusive totals
per billing period. Only INR is enabled; other currencies stay disabled until provider/tax approval.
"""

ENABLED_CURRENCIES = {"INR"}

# Pick-your-own plan (0.3.1): a Basic plan plus the extras in ADDONS below. It is the only plan sold.
# Its code is "flex", not "basic", because the legacy catalogue already used "basic" for something else.
FLEX_PLAN_CODE = "flex"

# code: (name, rank, public). The packages are retired: gyms already paying for one keep renewing it.
PLANS = {
    "flex": ("Basic", 5, True),
    "lite": ("Lite", 10, False),
    "starter": ("Starter", 20, False),
    "growth": ("Growth", 30, False),
    "pro": ("Pro", 40, False),
    "enterprise": ("Enterprise", 50, False),
}

# Limits: -1 = unlimited.
LIMITS = {
    "flex": {"members": 50, "trainers": 3, "staff": 3, "branches": 1},
    "lite": {"members": 20, "trainers": 1, "staff": 1, "branches": 1},
    "starter": {"members": 50, "trainers": 3, "staff": 3, "branches": 1},
    "growth": {"members": 150, "trainers": 10, "staff": 10, "branches": 1},
    "pro": {"members": 400, "trainers": 30, "staff": 30, "branches": 3},
    "enterprise": {"members": -1, "trainers": -1, "staff": -1, "branches": -1},
}

_PACKAGES = ("lite", "starter", "growth", "pro", "enterprise")
_ALL = ("flex",) + _PACKAGES
_GROWTH_UP = ("growth", "pro", "enterprise")
_PRO_UP = ("pro", "enterprise")
# feature key -> plans that include it. Keys match require_feature(...) call sites.
FEATURE_PLANS = {
    "member_management": _ALL,
    "qr_attendance": _ALL,
    "payment_records": _ALL,
    "basic_workouts": _ALL,
    "basic_dashboard": _ALL,
    "membership_reminders": _ALL,
    "data_export": _ALL,  # never withheld
    "trainer_management": _ALL,
    "ai_assistant": _ALL,
    "ai_workouts": _ALL,
    "member_portal": ("flex", "starter") + _GROWTH_UP,
    "growth_analytics": ("flex", "starter") + _GROWTH_UP,
    "ai_insights": _GROWTH_UP,
    "member_broadcasts": _GROWTH_UP,
    "structured_workouts": ("flex",) + _GROWTH_UP,
    "diet_plans": _GROWTH_UP,
    "sales_crm": _GROWTH_UP,
    "classes": _GROWTH_UP,
    "expense_tracking": _GROWTH_UP,
    "gym_website": _PACKAGES,
    "multi_branch": _PRO_UP,
    "advanced_analytics": _PRO_UP,
    "whatsapp_automation": _PRO_UP,
    "custom_domain": ("enterprise",),
    "api_access": ("enterprise",),
}

# --- extras ---------------------------------------------------------------------------------------
# Extras a gym can add to the Basic plan. `monthly` is paise per unit per month; longer billing uses
# CYCLES. `limits` are added to the Basic limits per unit (-1 = unlimited); `features` are switched on.
# Codes are stored on subscriptions and orders: rename the label freely, never the code.
# After a change, run `python -m scripts.export_flex_catalog` to refresh the website's price list.
ADDONS = {
    "members_50": {"name": "50 more members", "monthly": 9900, "max_qty": 15, "limits": {"members": 50},
                   "about": "Add as many packs as you need, up to 800 members."},
    "members_unlimited": {"name": "Unlimited members", "monthly": 149900, "limits": {"members": -1},
                          "about": "No member limit. Replaces the packs of 50."},
    "team_5": {"name": "5 more trainers and 5 more staff", "monthly": 9900, "max_qty": 20,
               "limits": {"trainers": 5, "staff": 5}, "about": "Each person gets their own sign-in."},
    "branch": {"name": "Extra branch", "monthly": 29900, "max_qty": 50, "limits": {"branches": 1},
               "features": ("multi_branch",), "about": "Run another location from the same account."},
    "crm": {"name": "CRM and leads", "monthly": 19900, "features": ("sales_crm",),
            "about": "Track enquiries, follow-ups and trials until they join."},
    "website": {"name": "Gym website", "monthly": 19900, "features": ("gym_website", "custom_domain"),
                "about": "Your own public page with plans, photos and an enquiry form."},
    "diet": {"name": "Diet plans", "monthly": 14900, "features": ("diet_plans",),
             "about": "Build meal plans and assign them to members."},
    "classes": {"name": "Classes and batches", "monthly": 14900, "features": ("classes",),
                "about": "Timetables, bookings and waiting lists."},
    "broadcasts": {"name": "Broadcast messages", "monthly": 14900, "features": ("member_broadcasts",),
                   "about": "Send one message to a group of members."},
    "ai_insights": {"name": "AI insights", "monthly": 14900, "features": ("ai_insights",),
                    "about": "Plain-language summaries of how the gym is doing."},
    "expenses": {"name": "Expenses and profit", "monthly": 9900, "features": ("expense_tracking",),
                 "about": "Record costs and see monthly profit."},
}
FLEX_MONTHLY = 29900

# cycle: (months, percent of the monthly price paid per month)
CYCLES = {"monthly": (1, 100), "quarterly": (3, 90), "half_yearly": (6, 75), "annual": (12, 65)}


def cycle_amount(monthly_minor: int, cycle: str) -> int:
    """Total for one billing period in paise: the discounted monthly price in whole rupees x months."""
    months, percent = CYCLES[cycle]
    return (monthly_minor // 100 * percent + 50) // 100 * 100 * months


def flex_catalog() -> dict:
    """The Basic plan and every extra with a price for each billing period, as the API and website show it."""
    def prices(monthly):
        return {cycle: cycle_amount(monthly, cycle) for cycle in CYCLES}

    return {
        "currency": "INR",
        "cycles": [{"code": c, "months": m, "discount_percent": 100 - p} for c, (m, p) in CYCLES.items()],
        "base": {"code": FLEX_PLAN_CODE, "name": PLANS[FLEX_PLAN_CODE][0], "limits": LIMITS[FLEX_PLAN_CODE],
                 "prices": prices(FLEX_MONTHLY)},
        "addons": [{"code": code, "name": a["name"], "about": a["about"], "max_qty": a.get("max_qty", 1),
                    "limits": a.get("limits", {}), "features": list(a.get("features", ())),
                    "prices": prices(a["monthly"])} for code, a in ADDONS.items()],
    }


# The 14-day trial and grandfathered gyms get this plan's entitlements.
TRIAL_PLAN_CODE = "growth"

# code -> [(billing_cycle, period_months, currency, amount_minor)]
PRICES = {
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
