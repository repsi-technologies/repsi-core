"use client";

import { useState } from "react";
import Link from "next/link";

import { FaqList } from "@/components/marketing/home-faq-section";
import { CTA, H2, WRAP } from "@/components/marketing/home-hero";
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
      <section className={`${WRAP} pb-10 pt-10 sm:pt-16`}>
        <h1 className="max-w-3xl text-[clamp(2.75rem,6.5vw,5rem)]">{t("pricing_page.headline", "Pay only for what your gym uses")}</h1>
        <p className="mt-5 max-w-2xl text-lg text-[var(--text-secondary)]">
          {t("pricing_page.subheadline", "Start with Basic at ₹299 a month. Add a CRM, a website, more members or other tools only if you need them.")}
        </p>
      </section>

      <section aria-label="Build your plan" className={`${WRAP} pb-24`}>
        <PlanBuilder catalog={FLEX_CATALOG} cycle={cycle} onCycle={setCycle} extras={extras} onExtras={setExtras} total={`${perMonth(total, cycle)} a month`}>
          <div id="plan-total" className="scroll-mt-24 rounded-[36px] bg-[var(--surface)] p-6 sm:p-7">
            <h2 className="text-3xl">Your plan</h2>
            <p className="mt-3 flex items-baseline gap-2" aria-live="polite">
              <span className="font-display text-6xl leading-none">{perMonth(total, cycle)}</span>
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
              className={`${CTA} mt-6 w-full`}
            >
              {t("pricing_preview.cta_start", "Start 14-day Free Trial")}
            </Link>
            <p className="mt-3 text-sm text-[var(--text-secondary)]">
              The trial includes every extra and needs no card. No GST is added. Have a coupon code? Enter it when you pay.
            </p>
          </div>
        </PlanBuilder>
      </section>

      <section aria-labelledby="pricing-faq" className={`${WRAP} pb-24 sm:pb-32`}>
        <div className="mx-auto max-w-3xl">
          <h2 id="pricing-faq" className={`${H2} mb-8`}>{t("pricing_page.faqs_title", "Frequently Asked Questions")}</h2>
          <FaqList items={PRICING_FAQS} />
          <p className="mt-8 text-[var(--text-secondary)]">
            More than 5 branches, or paying from outside India?{" "}
            <Link href="/contact" className="font-semibold text-[var(--link)] underline underline-offset-4">Talk to us</Link>.
          </p>
        </div>
      </section>
    </>
  );
}
