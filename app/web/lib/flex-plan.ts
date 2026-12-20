/**
 * The Basic plan and its extras. `flex-catalog.json` is written by the API (`python -m scripts.export_flex_catalog`)
 * and an API test fails if the two differ. These helpers only preview a price: the server decides every charge.
 */
import data from "@/lib/flex-catalog.json";
import { formatMoney, type BillingCycle } from "@/lib/saas-billing";

export interface FlexExtra {
  code: string;
  name: string;
  about: string;
  max_qty: number;
  limits: Record<string, number>;
  features: string[];
  prices: Record<BillingCycle, number>;
}

export interface FlexCatalog {
  currency: string;
  cycles: { code: BillingCycle; months: number; discount_percent: number }[];
  base: { code: string; name: string; limits: Record<string, number>; prices: Record<BillingCycle, number> };
  addons: FlexExtra[];
}

/** Chosen extras: {code: quantity}. */
export type Extras = Record<string, number>;

export const FLEX_CATALOG = data as unknown as FlexCatalog;

export const CYCLE_NAMES: Record<BillingCycle, string> = {
  monthly: "Monthly",
  quarterly: "3 months",
  half_yearly: "6 months",
  annual: "1 year",
};

/** What every gym gets on Basic, in the words used on the site. */
export const BASIC_INCLUDES = [
  "Member profiles with photos",
  "Check-in by QR, tablet or mobile number",
  "Payments, dues and receipts",
  "Renewal reminders",
  "Workout plans",
  "Reports and data export",
  "Member app",
];

export function monthsIn(cycle: BillingCycle): number {
  return FLEX_CATALOG.cycles.find((c) => c.code === cycle)?.months ?? 1;
}

export function setExtra(extras: Extras, code: string, qty: number): Extras {
  const next = { ...extras };
  if (qty > 0) next[code] = qty;
  else delete next[code];
  if (next.members_unlimited) delete next.members_50;
  return next;
}

export function previewTotal(catalog: FlexCatalog, cycle: BillingCycle, extras: Extras): number {
  return catalog.addons.reduce((sum, a) => sum + a.prices[cycle] * (extras[a.code] ?? 0), catalog.base.prices[cycle]);
}

export function limitsWith(catalog: FlexCatalog, extras: Extras): Record<string, number> {
  const limits = { ...catalog.base.limits };
  for (const a of catalog.addons) {
    const qty = extras[a.code] ?? 0;
    if (!qty) continue;
    for (const [key, extra] of Object.entries(a.limits)) {
      limits[key] = extra < 0 || limits[key] < 0 ? -1 : (limits[key] ?? 0) + extra * qty;
    }
  }
  return limits;
}

/** Adds only what is missing so the plan covers `usage`. Extras already chosen stay. */
export function coverUsage(catalog: FlexCatalog, extras: Extras, usage: Record<string, number>): Extras {
  let next = extras;
  for (const code of ["members_50", "team_5", "branch"]) {
    const extra = catalog.addons.find((a) => a.code === code);
    const fits = () => {
      const limits = limitsWith(catalog, next);
      return Object.keys(extra!.limits).every((k) => limits[k] < 0 || (usage[k] ?? 0) <= limits[k]);
    };
    while (extra && !fits() && (next[code] ?? 0) < extra.max_qty) next = setExtra(next, code, (next[code] ?? 0) + 1);
    if (code === "members_50" && extra && !fits()) next = setExtra(next, "members_unlimited", 1);
  }
  return next;
}

/** "₹299" per month for a price that covers `cycle`. */
export function perMonth(amountMinor: number, cycle: BillingCycle): string {
  return formatMoney(Math.round(amountMinor / monthsIn(cycle)), FLEX_CATALOG.currency);
}

export function sameExtras(a: Extras, b: Extras): boolean {
  const keys = new Set([...Object.keys(a), ...Object.keys(b)]);
  return [...keys].every((k) => (a[k] ?? 0) === (b[k] ?? 0));
}

// The choice made on the public pricing page follows the visitor to checkout: "crm:1,members_50:2".
const CHOICE_KEY = "repsi-plan-choice";

export function encodeExtras(extras: Extras): string {
  return Object.entries(extras).map(([code, qty]) => `${code}:${qty}`).join(",");
}

export function decodeExtras(raw: string | null | undefined): Extras {
  let extras: Extras = {};
  for (const part of (raw ?? "").split(",")) {
    const [code, qty] = part.split(":");
    const known = FLEX_CATALOG.addons.find((a) => a.code === code);
    const n = Number(qty);
    if (known && Number.isInteger(n) && n > 0) extras = setExtra(extras, code, Math.min(n, known.max_qty));
  }
  return extras;
}

export function rememberChoice(cycle: BillingCycle, extras: Extras): void {
  try {
    localStorage.setItem(CHOICE_KEY, `${cycle}|${encodeExtras(extras)}`);
  } catch {
    // Storage blocked: checkout simply starts from Basic.
  }
}

export function recallChoice(): { cycle: BillingCycle; extras: Extras } | null {
  try {
    const [cycle, extras] = (localStorage.getItem(CHOICE_KEY) ?? "").split("|");
    if (!FLEX_CATALOG.cycles.some((c) => c.code === cycle)) return null;
    return { cycle: cycle as BillingCycle, extras: decodeExtras(extras) };
  } catch {
    return null;
  }
}
