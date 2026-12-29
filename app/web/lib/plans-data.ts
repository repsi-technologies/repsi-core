/**
 * The plans on sale: Basic, Growth and Pro. `plan-catalog.json` is written by the API
 * (`python -m scripts.export_plan_catalog`) and an API test fails if the two differ. These helpers only
 * preview a price: the server decides every charge.
 */
import data from "@/lib/plan-catalog.json";
import { formatMoney } from "@/lib/saas-billing";

export type Currency = "INR" | "USD" | "EUR" | "GBP";
/** How the plans on sale are billed. Older plans may still renew for 3 or 6 months. */
export type PlanCycle = "monthly" | "annual";
type Prices = Record<PlanCycle, number>;

export interface Plan {
  code: string;
  name: string;
  /** Per branch; -1 is unlimited. */
  limits: Record<string, number>;
  prices: Record<Currency, Prices>;
  /** Each extra branch: the first `branch_step` of them, then every one after. Null: one branch only. */
  branch_prices: Record<Currency, [Prices, Prices]> | null;
  free_setup: boolean;
  /** Paid once, with a business's first payment, where a price is set. Null: setup is free. */
  setup_fee: Partial<Record<Currency, number>> | null;
  priority_support: boolean;
}

export interface PlanCatalog {
  currencies: { code: Currency; payable: boolean }[];
  branch_step: number;
  max_extra_branches: number;
  plans: Plan[];
}

export const CATALOG = data as unknown as PlanCatalog;
export const PLANS = CATALOG.plans;
/** The plan most gyms fit, shown first in the branch calculator and drawn a little stronger. */
export const MAIN_PLAN = "growth_v2";

export const planByCode = (code: string) => PLANS.find((p) => p.code === code);
export const canPay = (currency: Currency) => !!CATALOG.currencies.find((c) => c.code === currency)?.payable;

/** What every plan has. The names are translated under `plans.has_<id>`. */
export const INCLUDED = [
  ["apps", "Member app and admin app"],
  ["checkin", "QR check-in"],
  ["renewals", "Plans and renewals"],
  ["payments", "Payments, dues and receipts"],
  ["workouts", "Workout and diet plans"],
  ["classes", "Classes and bookings"],
  ["leads", "Leads and follow-ups"],
  ["expenses", "Expenses and profit"],
  ["staff", "Staff attendance"],
  ["events", "Events"],
  ["messages", "Messages by app and email"],
  ["reports", "Reports and analytics"],
  ["website", "Your own website"],
  ["export", "Data export"],
] as const;

/** Price for one billing period in minor units, with `extra` branches after the first. */
export function planTotal(plan: Plan, currency: Currency, cycle: PlanCycle, extra = 0): number {
  const base = plan.prices[currency][cycle];
  if (!plan.branch_prices || extra <= 0) return base;
  const [first, later] = plan.branch_prices[currency];
  const step = CATALOG.branch_step;
  return base + Math.min(extra, step) * first[cycle] + Math.max(0, extra - step) * later[cycle];
}

export const money = (minor: number, currency: Currency) => formatMoney(minor, currency);
