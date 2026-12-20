"use client";

import { useState } from "react";
import Link from "next/link";
import { ChevronDown } from "lucide-react";

import { ChoiceLimits, PlanBuilder } from "@/components/pay/plan-builder";
import { CYCLE_NAMES, FLEX_CATALOG, monthsIn, perMonth, previewTotal, rememberChoice, type Extras } from "@/lib/flex-plan";
import { useTranslation } from "@/lib/i18n";
import { PRICING_FAQS } from "@/lib/pricing-faq";
import { formatMoney, type BillingCycle } from "@/lib/saas-billing";

export function PricingSection() {
  const { t } = useTranslation();
  const [cycle, setCycle] = useState<BillingCycle>("annual");
  const [extras, setExtras] = useState<Extras>({});
  const total = previewTotal(FLEX_CATALOG, cycle, extras);
  const chosen = FLEX_CATALOG.addons.filter((a) => extras[a.code]);

  return (
    <>
      <section className="mx-auto max-w-6xl px-4 pb-10 pt-12 sm:px-6 sm:pt-16">
        <h1 className="max-w-3xl text-5xl sm:text-6xl">{t("pricing_page.headline", "Pay only for what your gym uses")}</h1>
        <p className="mt-5 max-w-2xl text-lg text-[var(--text-secondary)]">
          {t("pricing_page.subheadline", "Start with Basic at ₹299 a month. Add a CRM, a website, more members or other tools only if you need them.")}
        </p>
      </section>

      <section aria-label="Build your plan" className="mx-auto max-w-6xl px-4 pb-20 sm:px-6">
        <PlanBuilder catalog={FLEX_CATALOG} cycle={cycle} onCycle={setCycle} extras={extras} onExtras={setExtras} total={`${perMonth(total, cycle)} a month`}>
          <div id="plan-total" className="scroll-mt-20 border border-[var(--text)] bg-[var(--surface)] p-5 sm:p-6">
            <h2 className="text-3xl">Your plan</h2>
            <p className="mt-3 flex items-baseline gap-2" aria-live="polite">
              <span className="font-display text-5xl font-extrabold tabular-nums">{perMonth(total, cycle)}</span>
              <span className="text-[var(--text-secondary)]">a month</span>
            </p>
            <p className="mt-1 text-sm text-[var(--text-secondary)]">
              {monthsIn(cycle) === 1
                ? "Paid monthly. Stop whenever you like."
                : `${formatMoney(total, FLEX_CATALOG.currency)} for ${CYCLE_NAMES[cycle]}, paid once.`}
            </p>
            <ul className="mt-5 space-y-2 border-t border-[var(--border)] pt-4 text-sm">
              {[{ code: "base", name: "Basic plan", amount: FLEX_CATALOG.base.prices[cycle], qty: 1 },
                ...chosen.map((a) => ({ code: a.code, name: a.name, amount: a.prices[cycle] * extras[a.code], qty: extras[a.code] }))]
                .map((i) => (
                  <li key={i.code} className="flex justify-between gap-4">
                    <span>{i.name}{i.qty > 1 && ` × ${i.qty}`}</span>
                    <span className="tabular-nums">{perMonth(i.amount, cycle)}</span>
                  </li>
                ))}
            </ul>
            <div className="mt-4 border-t border-[var(--border)] pt-4">
              <ChoiceLimits catalog={FLEX_CATALOG} extras={extras} />
            </div>
            <Link
              href="/signup"
              onClick={() => rememberChoice(cycle, extras)}
              className="mt-5 flex h-[52px] items-center justify-center bg-[var(--primary)] px-5 text-base font-semibold text-[var(--primary-foreground)] transition-colors hover:bg-[var(--primary-hover)]"
            >
              {t("pricing_preview.cta_start", "Start 14-day Free Trial")}
            </Link>
            <p className="mt-3 text-sm text-[var(--text-secondary)]">
              The trial includes every extra and needs no card. No GST is added.
            </p>
          </div>
        </PlanBuilder>
      </section>

      <section aria-labelledby="pricing-faq" className="border-t border-[var(--border)] bg-[var(--surface)] px-4 py-16 sm:px-6 sm:py-20">
        <div className="mx-auto max-w-3xl">
          <h2 id="pricing-faq" className="text-4xl sm:text-5xl">{t("pricing_page.faqs_title", "Frequently Asked Questions")}</h2>
          <div className="mt-8 divide-y divide-[var(--border)] border-y border-[var(--border)]">
            {PRICING_FAQS.map((f) => (
              <details key={f.q} className="group">
                <summary className="flex min-h-14 cursor-pointer list-none items-center justify-between gap-4 py-4 font-semibold focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)] [&::-webkit-details-marker]:hidden">
                  {f.q}
                  <ChevronDown className="size-5 shrink-0 transition-transform group-open:rotate-180" aria-hidden />
                </summary>
                <p className="max-w-2xl pb-5 text-[var(--text-secondary)]">{f.a}</p>
              </details>
            ))}
          </div>
          <p className="mt-8 text-[var(--text-secondary)]">
            More than 5 branches, or paying from outside India?{" "}
            <Link href="/contact" className="font-semibold text-[var(--link)] underline underline-offset-4">Talk to us</Link>.
          </p>
        </div>
      </section>
    </>
  );
}
