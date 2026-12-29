"use client";

import { useState } from "react";
import { Minus, Plus } from "lucide-react";

import { useTranslation } from "@/lib/i18n";
import {
  CATALOG, MAIN_PLAN, PLANS, money, planByCode, planTotal, rememberChoice, useCurrency,
  type Currency, type Plan, type PlanCycle,
} from "@/lib/plans";
import { cn } from "@/lib/utils";

const CYCLES: PlanCycle[] = ["monthly", "annual"];
const CURRENCY_NAMES: Record<Currency, string> = { INR: "₹ INR", USD: "$ USD", EUR: "€ EUR", GBP: "£ GBP" };

export function CycleSwitch({ value, onChange, className }: { value: PlanCycle; onChange: (c: PlanCycle) => void; className?: string }) {
  const { t } = useTranslation();
  return (
    <div role="radiogroup" aria-label={t("plans.cycle", "How often you pay")} className={cn("grid grid-cols-2 gap-1 rounded-lg border border-[var(--border-strong)] bg-[var(--surface)] p-1", className)}>
      {CYCLES.map((c) => (
        <button key={c} type="button" role="radio" aria-checked={value === c} onClick={() => onChange(c)}
          className={cn("min-h-11 rounded-[5px] px-4 text-[15px] font-semibold transition-colors", value === c ? "bg-[var(--primary)] text-[var(--primary-foreground)]" : "hover:bg-[var(--surface-hover)]")}>
          {c === "monthly" ? t("plans.monthly", "Monthly") : t("plans.yearly", "Yearly")}
        </button>
      ))}
    </div>
  );
}

export function CurrencySelect({ value, onChange }: { value: Currency; onChange: (c: Currency) => void }) {
  const { t } = useTranslation();
  return (
    <label className="inline-flex items-center gap-2 text-[15px] font-semibold">
      {t("plans.currency", "Currency")}
      <select value={value} onChange={(e) => onChange(e.target.value as Currency)} className="h-[54px] rounded-lg border border-[var(--border-strong)] bg-[var(--surface)] px-3 text-base">
        {CATALOG.currencies.map((c) => <option key={c.code} value={c.code}>{CURRENCY_NAMES[c.code]}</option>)}
      </select>
    </label>
  );
}

/** "100 members", "Unlimited trainers"… */
export function usePlanLines() {
  const { t } = useTranslation();
  return (plan: Plan, branches = 1) => {
    const n = (key: "members" | "trainers" | "staff", name: string) =>
      plan.limits[key] < 0 ? t(`plans.${key}_any`, `Unlimited ${name}`) : t(`plans.${key}`, `{n} ${name}`, { n: (plan.limits[key] * branches).toLocaleString("en-US") });
    return [n("members", "members"), n("trainers", "trainers"), n("staff", "staff")];
  };
}

/** The three plans side by side, joined into one table. Every price comes from lib/plan-catalog.json. */
export function PlanTable({ cycle, currency }: { cycle: PlanCycle; currency: Currency }) {
  const { t } = useTranslation();
  const lines = usePlanLines();
  return (
    <ul className="grid overflow-hidden rounded-xl border border-[var(--border-strong)] bg-[var(--surface)] lg:grid-cols-3">
      {PLANS.map((plan) => {
        const main = plan.code === MAIN_PLAN;
        const rows = [
          ...lines(plan),
          plan.branch_prices ? t("plans.branches_any", "Any number of branches") : t("plans.branches_one", "1 branch"),
          plan.free_setup ? t("plans.setup_free", "Setup and member import free")
            : plan.setup_fee?.[currency] ? t("plans.setup_fee", "{price} setup, paid once", { price: money(plan.setup_fee[currency], currency) })
              : t("plans.setup_once", "Setup fee, paid once"),
          plan.priority_support ? t("plans.support_first", "Priority support: we answer you first") : t("plans.support", "Support by WhatsApp and email"),
        ];
        return (
          <li key={plan.code} className={cn("flex flex-col p-6 max-lg:border-b max-lg:last:border-b-0 lg:border-r lg:last:border-r-0 sm:p-8", main ? "on-ink border-[#0A0A0A] bg-[#0A0A0A] text-white" : "border-[var(--border-strong)]")}>
            <h3 className="text-3xl">{plan.name}</h3>
            <p className="mt-4 flex flex-wrap items-baseline gap-x-2">
              <span className="font-display text-[clamp(2.75rem,5vw,3.75rem)] font-bold leading-none tabular-nums">{money(plan.prices[currency][cycle], currency)}</span>
              <span className={main ? "text-[#C4C4C4]" : "text-[var(--text-secondary)]"}>{cycle === "monthly" ? t("plans.a_month", "a month") : t("plans.a_year", "a year")}</span>
            </p>
            <ul className="mt-6 flex-1">
              {rows.map((row) => <li key={row} className={cn("border-t py-2.5 text-[17px]", main ? "border-[#333333]" : "border-[var(--border)]")}>{row}</li>)}
            </ul>
            <a href="/signup" onClick={() => rememberChoice({ plan: plan.code, cycle, extra: 0 })}
              className={cn("mt-6 inline-flex h-14 items-center justify-center rounded-lg px-5 text-center text-[17px] font-bold transition-colors",
                main ? "bg-[var(--accent)] text-[var(--accent-foreground)] hover:bg-[var(--accent-hover)]" : "border border-[var(--border-strong)] hover:bg-[var(--surface-hover)]")}>
              {t("plans.try", "Try {plan} free", { plan: plan.name })}
            </a>
          </li>
        );
      })}
    </ul>
  );
}

export function BranchStepper({ value, onChange, max }: { value: number; onChange: (n: number) => void; max: number }) {
  const { t } = useTranslation();
  const btn = "grid size-14 place-items-center transition-colors hover:bg-[var(--surface-hover)] disabled:opacity-35 disabled:hover:bg-transparent";
  return (
    <div className="inline-flex items-center overflow-hidden rounded-lg border border-[var(--border-strong)] bg-[var(--surface)] text-[var(--text)]">
      <button type="button" className={btn} disabled={value <= 1} onClick={() => onChange(value - 1)} aria-label={t("plans.branch_less", "One branch fewer")}><Minus className="size-5" aria-hidden /></button>
      <input type="number" inputMode="numeric" min={1} max={max} value={value} aria-label={t("plans.branch_count", "Number of branches")}
        onChange={(e) => onChange(Math.min(max, Math.max(1, Math.floor(Number(e.target.value)) || 1)))}
        className="h-14 w-16 border-x border-[var(--border)] bg-transparent text-center font-display text-2xl tabular-nums [appearance:textfield] [&::-webkit-inner-spin-button]:appearance-none" />
      <button type="button" className={btn} disabled={value >= max} onClick={() => onChange(value + 1)} aria-label={t("plans.branch_more", "One more branch")}><Plus className="size-5" aria-hidden /></button>
    </div>
  );
}

/** What more than one location costs. The first branch is the plan; the rest get cheaper after the fifth. */
export function BranchCalculator({ cycle, currency }: { cycle: PlanCycle; currency: Currency }) {
  const { t } = useTranslation();
  const lines = usePlanLines();
  const many = PLANS.filter((p) => p.branch_prices);
  const [code, setCode] = useState(MAIN_PLAN);
  const [branches, setBranches] = useState(3);
  const plan = planByCode(code)!;
  const [first, later] = plan.branch_prices![currency];
  const per = cycle === "monthly" ? t("plans.a_month", "a month") : t("plans.a_year", "a year");
  return (
    <section aria-labelledby="branches-title" className="mt-4 grid gap-x-12 gap-y-8 rounded-xl border border-[var(--border-strong)] bg-[var(--surface)] p-6 sm:p-8 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)]">
      <div>
        <h3 id="branches-title" className="text-3xl">{t("plans.more_title", "More than one location?")}</h3>
        <p className="mt-3 text-[17px] text-[var(--text-secondary)]">
          {t("plans.more_text", "On {plan}, branches 2 to 5 cost {first} {per} each, and every branch after that costs {later}.",
            { plan: plan.name, first: money(first[cycle], currency), later: money(later[cycle], currency), per })}
        </p>
      </div>
      <div className="flex flex-col gap-5">
        <div className="flex flex-wrap items-center gap-4">
          <div role="radiogroup" aria-label={t("plans.plan", "Plan")} className="grid grid-cols-2 gap-1 rounded-lg border border-[var(--border-strong)] p-1">
            {many.map((p) => (
              <button key={p.code} type="button" role="radio" aria-checked={p.code === code} onClick={() => setCode(p.code)}
                className={cn("min-h-11 rounded-[5px] px-5 text-[15px] font-semibold transition-colors", p.code === code ? "bg-[var(--primary)] text-[var(--primary-foreground)]" : "hover:bg-[var(--surface-hover)]")}>{p.name}</button>
            ))}
          </div>
          <BranchStepper value={branches} onChange={setBranches} max={CATALOG.max_extra_branches + 1} />
        </div>
        <p aria-live="polite" className="border-t border-[var(--border)] pt-5">
          <span className="font-display text-5xl font-bold leading-none tabular-nums">{money(planTotal(plan, currency, cycle, branches - 1), currency)}</span>{" "}
          <span className="text-[var(--text-secondary)]">{per}</span>
          <span className="mt-2 block text-[17px]">{lines(plan, branches).join(", ")}</span>
        </p>
      </div>
    </section>
  );
}

/** Switches, plans and the branch calculator together, as on the home and pricing pages. */
export function PlanPicker() {
  const { t } = useTranslation();
  const [cycle, setCycle] = useState<PlanCycle>("annual");
  const [currency, setCurrency] = useCurrency();
  const saving = Math.round((1 - planTotal(PLANS[0], currency, "annual") / (planTotal(PLANS[0], currency, "monthly") * 12)) * 12);
  return (
    <>
      <div className="mb-6 flex flex-wrap items-center gap-x-6 gap-y-4">
        <CycleSwitch value={cycle} onChange={setCycle} />
        <p className="text-[17px] text-[var(--text-secondary)]">{t("plans.saving", "Pay yearly and get {n} months free.", { n: saving })}</p>
        <div className="sm:ml-auto"><CurrencySelect value={currency} onChange={setCurrency} /></div>
      </div>
      <PlanTable cycle={cycle} currency={currency} />
      <BranchCalculator cycle={cycle} currency={currency} />
      {!CATALOG.currencies.find((c) => c.code === currency)?.payable && (
        <p className="mt-4 text-[15px] text-[var(--text-secondary)]">
          {t("plans.abroad", "Outside India the trial works the same way. When it ends, write to us and we will set up your payment.")}
        </p>
      )}
    </>
  );
}
