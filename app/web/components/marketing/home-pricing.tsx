"use client";

import { useState } from "react";
import Link from "next/link";
import { Check } from "lucide-react";

import { H2, TrialButton, WRAP } from "@/components/marketing/home-hero";
import { FLEX_CATALOG, perMonth, previewTotal, rememberChoice, setExtra, type Extras } from "@/lib/flex-plan";
import { useTranslation } from "@/lib/i18n";
import { formatMoney, type BillingCycle } from "@/lib/saas-billing";
import { cn } from "@/lib/utils";

// A taste of the full builder on /pricing: tap to add, watch the total. The server decides every charge.
const PICKS = ["members_50", "crm", "website", "diet", "classes", "broadcasts", "expenses"];
const CYCLES: BillingCycle[] = ["monthly", "annual"];

export function HomePricing() {
  const { t } = useTranslation();
  const [cycle, setCycle] = useState<BillingCycle>("monthly");
  const [extras, setExtras] = useState<Extras>({});
  const total = previewTotal(FLEX_CATALOG, cycle, extras);
  const base = perMonth(FLEX_CATALOG.base.prices.monthly, "monthly");
  const saves = FLEX_CATALOG.cycles.find((c) => c.code === "annual")?.discount_percent ?? 0;
  return (
    <section id="pricing" className={`${WRAP} flex scroll-mt-20 flex-wrap items-start gap-x-[72px] gap-y-10 pt-24 sm:pt-32`}>
      <div className="min-w-0 flex-[1_1_340px]">
        <h2 className={H2}>{t("home.price_heading", "{price} a month for the basics", { price: base })}</h2>
        <p className="mb-7 mt-4 max-w-[470px] text-[17px]">
          {t("home.price_lead", "50 members, 3 trainers and 3 staff, with check-in, payments, receipts and workouts. Tap an extra to add it.")}
        </p>
        <div className="rounded-[36px] bg-[var(--surface)] p-6 sm:p-7">
          <div role="radiogroup" aria-label={t("home.price_cycle", "How often you pay")} className="grid grid-cols-2 gap-1.5 rounded-[26px] bg-[var(--surface-soft)] p-1.5">
            {CYCLES.map((c) => (
              <button key={c} type="button" role="radio" aria-checked={cycle === c} onClick={() => setCycle(c)}
                className={cn("min-h-11 rounded-[22px] px-2 text-[15px] font-bold transition-colors", cycle === c && "bg-[var(--surface)]")}>
                {c === "monthly" ? t("home.price_monthly", "Monthly") : t("home.price_yearly", "Yearly, {percent}% less", { percent: saves })}
              </button>
            ))}
          </div>
          <p aria-live="polite" className="mt-6">
            <span className="block font-display text-6xl leading-none">{formatMoney(total, FLEX_CATALOG.currency)}</span>
            <span className="mt-1.5 block text-[var(--text-secondary)]">
              {cycle === "monthly" ? t("home.price_per_month", "per month, no GST added") : t("home.price_per_year", "for 12 months, no GST added")}
            </span>
          </p>
          <TrialButton onClick={() => rememberChoice(cycle, extras)} label={t("home.start_trial", "Start free trial")} className="mt-6 w-full" />
          <p className="mt-3 text-center text-[15px] text-[var(--text-secondary)]">{t("home.price_coupon", "Have a coupon code? Enter it when you pay.")}</p>
        </div>
      </div>
      <div className="min-w-0 flex-[1_1_440px]">
        <ul className="flex flex-col gap-2.5">
          {PICKS.map((code) => {
            const extra = FLEX_CATALOG.addons.find((a) => a.code === code);
            if (!extra) return null;
            const on = !!extras[code];
            return (
              <li key={code}>
                <button type="button" aria-pressed={on} onClick={() => setExtras((e) => setExtra(e, code, on ? 0 : 1))}
                  className={cn("flex min-h-16 w-full items-center gap-3.5 rounded-[20px] px-4 py-2.5 text-left transition-colors", on ? "bg-[var(--primary-soft)]" : "bg-[var(--surface)] hover:bg-[var(--teal-soft)]")}>
                  <span aria-hidden className={cn("grid size-[26px] shrink-0 place-items-center rounded-full", on ? "bg-[var(--accent)] text-[var(--accent-foreground)]" : "bg-[#DCE7E5] text-transparent")}><Check className="size-4" strokeWidth={3.5} /></span>
                  <span className="min-w-0 flex-1">
                    <strong className="block font-semibold">{extra.name}</strong>
                    <span className="block text-sm text-[var(--text-secondary)]">{extra.about}</span>
                  </span>
                  <span className="whitespace-nowrap font-semibold tabular-nums">{perMonth(extra.prices[cycle], cycle)}</span>
                </button>
              </li>
            );
          })}
        </ul>
        <Link href="/pricing" className="mt-4 inline-block px-4 py-2 font-semibold text-[var(--brand-text)] underline underline-offset-4">{t("home.price_all", "See all extras and prices")}</Link>
      </div>
    </section>
  );
}
