/** Plan prices (lib/plans-data.ts) plus what only the browser knows: the visitor's currency and their choice. */
import { useSyncExternalStore } from "react";

import { CATALOG, planByCode, type Currency, type PlanCycle } from "@/lib/plans-data";

export * from "@/lib/plans-data";

// --- the visitor's currency ----------------------------------------------------------------------

const CURRENCY_KEY = "repsi-currency";
const EVENT = "repsi-currency-change";
const EURO_ZONES = new Set(
  ("Amsterdam Athens Berlin Bratislava Brussels Busingen Dublin Helsinki Lisbon Ljubljana Luxembourg Madrid Malta "
    + "Mariehamn Monaco Paris Riga Rome San_Marino Tallinn Vaduz Vatican Vienna Vilnius Zagreb Sofia Podgorica Andorra")
    .split(" ").map((city) => `Europe/${city}`).concat("Asia/Nicosia", "Atlantic/Canary", "Atlantic/Madeira", "Africa/Ceuta"),
);

/** A sensible first guess from the device's time zone. Nothing is sent anywhere, and visitors can change it. */
export function currencyForTimeZone(zone: string): Currency {
  if (zone === "Asia/Kolkata" || zone === "Asia/Calcutta") return "INR";
  if (["Europe/London", "Europe/Belfast", "Europe/Jersey", "Europe/Guernsey", "Europe/Isle_of_Man"].includes(zone)) return "GBP";
  return EURO_ZONES.has(zone) ? "EUR" : "USD";
}

function readCurrency(): Currency {
  try {
    const saved = localStorage.getItem(CURRENCY_KEY);
    if (CATALOG.currencies.some((c) => c.code === saved)) return saved as Currency;
  } catch {
    // Storage blocked: fall through to the guess.
  }
  return currencyForTimeZone(Intl.DateTimeFormat().resolvedOptions().timeZone ?? "");
}

function subscribe(onChange: () => void) {
  window.addEventListener(EVENT, onChange);
  return () => window.removeEventListener(EVENT, onChange);
}

/** The server renders dollars; the browser switches to the visitor's own currency right after. */
export function useCurrency(): [Currency, (c: Currency) => void] {
  const currency = useSyncExternalStore<Currency>(subscribe, readCurrency, () => "USD");
  const set = (c: Currency) => {
    try {
      localStorage.setItem(CURRENCY_KEY, c);
    } catch {
      return;
    }
    window.dispatchEvent(new Event(EVENT));
  };
  return [currency, set];
}

// --- the choice made on the public site follows the visitor to checkout ----------------------------

const CHOICE_KEY = "repsi-plan-choice";
export interface Choice { plan: string; cycle: PlanCycle; extra: number }

export function rememberChoice({ plan, cycle, extra }: Choice): void {
  try {
    localStorage.setItem(CHOICE_KEY, `${plan}|${cycle}|${extra}`);
  } catch {
    // Storage blocked: checkout simply starts from Basic.
  }
}

export function recallChoice(): Choice | null {
  try {
    const [plan, cycle, extra] = (localStorage.getItem(CHOICE_KEY) ?? "").split("|");
    if (!planByCode(plan) || (cycle !== "monthly" && cycle !== "annual")) return null;
    const n = Number(extra);
    return { plan, cycle, extra: planByCode(plan)!.branch_prices && Number.isInteger(n) && n > 0 ? Math.min(n, CATALOG.max_extra_branches) : 0 };
  } catch {
    return null;
  }
}
