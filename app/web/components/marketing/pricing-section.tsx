"use client";

import Link from "next/link";

import { FaqList } from "@/components/marketing/home-faq-section";
import { H2, WRAP } from "@/components/marketing/home-hero";
import { IncludedList } from "@/components/marketing/included-list";
import { PlanPicker } from "@/components/marketing/plan-table";
import { useTranslation } from "@/lib/i18n";
import { PRICING_FAQS } from "@/lib/pricing-faq";

export function PricingSection() {
  const { t } = useTranslation();
  return (
    <>
      <section className={`${WRAP} pb-10 pt-10 sm:pt-16`}>
        <h1 className="max-w-4xl text-[clamp(2.5rem,6vw,4.5rem)]">{t("home.all_title", "Every feature in every plan")}</h1>
        <p className="mt-5 max-w-2xl text-lg text-[var(--text-secondary)]">
          {t("pricing_page.subheadline", "Pick the size that fits your business. Try it free for 14 days, no card needed, and change plan whenever you grow.")}
        </p>
      </section>
      <section aria-label={t("home.price_all", "See plans and prices")} className={`${WRAP} pb-20`}><PlanPicker /></section>
      <section className={`${WRAP} grid gap-x-16 gap-y-8 pb-20 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.7fr)]`}>
        <h2 className={H2}>{t("pricing_page.included", "What you get on all three")}</h2>
        <IncludedList />
      </section>
      <section aria-labelledby="pricing-faq" className={`${WRAP} grid gap-x-16 gap-y-8 pb-24 sm:pb-32 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.7fr)]`}>
        <div>
          <h2 id="pricing-faq" className={H2}>{t("home.faq_title", "Common questions")}</h2>
          <p className="mt-4 text-lg text-[var(--text-secondary)]">
            {t("home.faq_text", "Something else?")}{" "}
            <Link href="/contact" className="font-semibold text-[var(--link)] underline underline-offset-4">{t("home.faq_contact", "Ask us")}</Link>
          </p>
        </div>
        <FaqList items={PRICING_FAQS} />
      </section>
    </>
  );
}
