"use client";

import React, { useState } from "react";
import Link from "next/link";
import { motion, useReducedMotion } from "framer-motion";
import { Check, ArrowRight, SlidersHorizontal, CheckCircle2 } from "lucide-react";
import {
  CURRENCIES,
  CurrencyCode,
  BillingCycle,
  GLOBAL_PLANS,
} from "@/lib/pricing-data";
import { useTranslation } from "@/lib/i18n";

// The homepage shows the three most-chosen paid plans; Lite and Enterprise stay on /pricing.
const HOME_PLAN_IDS = ["starter", "growth", "pro"];
const HOME_PLANS = HOME_PLAN_IDS.map((id) => GLOBAL_PLANS.find((p) => p.id === id)).filter(
  (p): p is (typeof GLOBAL_PLANS)[number] => Boolean(p),
);

export function PricingPreviewSection() {
  const { t } = useTranslation();
  const [currency, setCurrency] = useState<CurrencyCode>("INR");
  const [billingCycle, setBillingCycle] = useState<BillingCycle>("yearly");
  const shouldReduceMotion = useReducedMotion();

  const curr = CURRENCIES[currency];

  return (
    <section
      id="pricing"
      className="relative w-full bg-[#F5F5F5] dark:bg-[#111111] text-[#111111] dark:text-[#F5F5F5] py-16 sm:py-24 lg:py-28 border-b border-[#E0E0E0] dark:border-[#2E2E2E] overflow-hidden font-sans"
    >
      <div className="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto mb-10 sm:mb-12">
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-lg text-[11px] font-mono font-bold tracking-[0.14em] uppercase text-[var(--brand-text)] bg-[#EDEDED] dark:bg-[#FF5A1F]/15 border border-[#E0E0E0] dark:border-[#FF5A1F]/30 mb-4">
            Transparent Pricing
          </span>
          <motion.h2
            initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 14 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.45 }}
            className="font-heading font-extrabold text-3xl sm:text-4xl lg:text-[44px] text-[#111111] dark:text-[#F5F5F5] tracking-tight leading-[1.12] mb-3"
          >
            {t("pricing_preview.headline", "Predictable gym software starting at")}{" "}
            <span className="text-[var(--brand-text)] tabular-nums">
              {curr.symbol}
              {GLOBAL_PLANS.find((p) => p.id === "lite")?.pricing[currency].yearly.perMonth}
              {t("pricing_preview.per_month", "/month")}
            </span>
          </motion.h2>

          <motion.p
            initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 12 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.45, delay: 0.08 }}
            className="text-sm sm:text-base lg:text-lg text-[#595959] dark:text-[#B0B0B0] max-w-2xl mx-auto leading-relaxed font-normal"
          >
            {curr.taxNote}{" "}
            {t("pricing_preview.tax_note_suffix", "Only active members count, with a 10% grace cap and zero check-in blocks.")}
          </motion.p>

          {/* Currency & Billing Switchers */}
          <div className="mt-7 flex flex-col items-center gap-3">
            <div className="flex flex-wrap items-center justify-center gap-1 p-1 bg-white dark:bg-[#191919] border border-[#E0E0E0] dark:border-[#2E2E2E] rounded-none shadow-2xs">
              {(Object.keys(CURRENCIES) as CurrencyCode[]).map((cKey) => {
                const cItem = CURRENCIES[cKey];
                const isSelected = currency === cKey;
                return (
                  <button
                    key={cKey}
                    type="button"
                    onClick={() => setCurrency(cKey)}
                    className={`px-3.5 py-1.5 rounded-lg text-xs font-semibold transition-all cursor-pointer flex items-center gap-1 ${
                      isSelected
                        ? "bg-[#111111] dark:bg-[#FF5A1F] text-white shadow-xs"
                        : "text-[#595959] dark:text-[#B0B0B0] hover:text-[#111111] dark:hover:text-[#F5F5F5]"
                    }`}
                  >
                    <span>{cItem.symbol}</span>
                    <span>{cKey}</span>
                  </button>
                );
              })}
            </div>

            <div className="flex flex-wrap items-center justify-center gap-1.5 p-1.5 bg-white dark:bg-[#191919] border border-[#E0E0E0] dark:border-[#2E2E2E] rounded-none shadow-2xs">
              <button
                type="button"
                onClick={() => setBillingCycle("monthly")}
                className={`px-3.5 py-1.5 rounded-lg text-xs font-semibold transition-all cursor-pointer ${
                  billingCycle === "monthly"
                    ? "bg-[#111111] dark:bg-white text-white dark:text-black shadow-xs"
                    : "text-[#595959] dark:text-[#B0B0B0] hover:text-[#111111] dark:hover:text-[#F5F5F5]"
                }`}
              >
                {t("pricing_preview.cycle_monthly", "Monthly")}
              </button>
              <button
                type="button"
                onClick={() => setBillingCycle("3months")}
                className={`px-3.5 py-1.5 rounded-lg text-xs font-semibold transition-all cursor-pointer flex items-center gap-1 ${
                  billingCycle === "3months"
                    ? "bg-[#111111] dark:bg-white text-white dark:text-black shadow-xs"
                    : "text-[#595959] dark:text-[#B0B0B0] hover:text-[#111111] dark:hover:text-[#F5F5F5]"
                }`}
              >
                <span>{t("pricing_preview.cycle_3months", "3 Months")}</span>
                <span className="text-[10px] text-[var(--brand-text)] font-bold">10% OFF</span>
              </button>
              <button
                type="button"
                onClick={() => setBillingCycle("6months")}
                className={`px-3.5 py-1.5 rounded-lg text-xs font-semibold transition-all cursor-pointer flex items-center gap-1 ${
                  billingCycle === "6months"
                    ? "bg-[#111111] dark:bg-white text-white dark:text-black shadow-xs"
                    : "text-[#595959] dark:text-[#B0B0B0] hover:text-[#111111] dark:hover:text-[#F5F5F5]"
                }`}
              >
                <span>{t("pricing_preview.cycle_6months", "6 Months")}</span>
                <span className="text-[10px] text-[var(--brand-text)] font-bold">25% OFF</span>
              </button>
              <button
                type="button"
                onClick={() => setBillingCycle("yearly")}
                className={`px-4 py-1.5 rounded-lg text-xs font-semibold transition-all cursor-pointer flex items-center gap-1.5 ${
                  billingCycle === "yearly"
                    ? "bg-[var(--primary)] text-[var(--primary-foreground)] shadow-sm"
                    : "text-[#595959] dark:text-[#B0B0B0] hover:text-[#111111] dark:hover:text-[#F5F5F5]"
                }`}
              >
                <span>{t("pricing_preview.cycle_yearly", "1 Year")}</span>
                <span
                  className={`text-[10px] font-bold px-1.5 py-0.5 rounded-lg ${
                    billingCycle === "yearly"
                      ? "bg-white/20 text-white"
                      : "bg-[#EDEDED] dark:bg-[#FF5A1F]/15 text-[var(--brand-text)]"
                  }`}
                >
                  {t("pricing_preview.save_35", "Save 35%")}
                </span>
              </button>
            </div>

            <div className="text-xs font-medium text-[#595959] dark:text-[#B0B0B0]">
              ⚡ Founder Offer: First 50 gyms worldwide lock these prices for life.
            </div>
          </div>
        </div>

        {/* Plan Cards Grid */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 sm:gap-7 items-stretch mb-12">
          {HOME_PLANS.map((plan, index) => {
            const pricingInfo = plan.pricing[currency][billingCycle];
            const isFree = plan.id === "free_trial";

            return (
              <motion.div
                key={plan.id}
                initial={shouldReduceMotion ? false : { opacity: 0, y: 20 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: "-60px" }}
                transition={{ duration: 0.5, delay: index * 0.06, ease: [0.22, 1, 0.36, 1] }}
                className={`rounded-3xl p-6 sm:p-7 flex flex-col justify-between relative transition-all duration-200 hover:-translate-y-1 ${
                  plan.popular
                    ? "bg-white dark:bg-[#191919] text-[#111111] dark:text-[#F5F5F5] shadow-xl border-2 border-[#FF5A1F]"
                    : "bg-white dark:bg-[#191919] text-[#111111] dark:text-[#F5F5F5] shadow-xs border border-[#E0E0E0] dark:border-[#2E2E2E] hover:shadow-lg"
                }`}
              >
                {plan.badge && (
                  <div className="absolute -top-3.5 left-1/2 -translate-x-1/2 text-[10.5px] font-bold tracking-wider uppercase px-3.5 py-0.5 rounded-lg shadow-xs whitespace-nowrap bg-[var(--primary)] text-[var(--primary-foreground)]">
                    {plan.badge}
                  </div>
                )}

                <div>
                  <div className="mb-2">
                    <h3 className="font-heading font-extrabold text-2xl tracking-tight">
                      {plan.name}
                    </h3>
                    <div className="text-xs font-mono font-semibold text-[#595959] dark:text-[#B0B0B0] mt-0.5">
                      {plan.memberCapacity}
                    </div>
                  </div>

                  <p className="text-xs sm:text-[13px] text-[#595959] dark:text-[#B0B0B0] mb-5 leading-relaxed min-h-[38px]">
                    {plan.tagline}
                  </p>

                  <div className="mb-5 pb-5 border-b border-[#E0E0E0] dark:border-[#2E2E2E]">
                    <div className="flex items-baseline gap-1.5">
                      <span className="text-4xl font-heading font-extrabold tracking-tight tabular-nums">
                        {isFree ? `${curr.symbol}0` : `${curr.symbol}${pricingInfo.perMonth.toLocaleString()}`}
                      </span>
                      <span className="text-xs font-medium text-[#595959] dark:text-[#B0B0B0]">
                        {isFree ? "for 14 days" : "/ month"}
                      </span>
                    </div>
                    <div className="text-[11px] mt-1 font-mono text-[#595959] dark:text-[#B0B0B0]">
                      {pricingInfo.note}
                    </div>
                  </div>

                  <div className="space-y-2.5 mb-6 text-xs">
                    <div className="text-[11px] font-bold uppercase tracking-wider text-[#595959] dark:text-[#B0B0B0]">
                      Included Features
                    </div>
                    {plan.features.map((feat) => (
                      <div key={feat} className="flex items-start gap-2.5">
                        <Check className="w-3.5 h-3.5 shrink-0 mt-0.5 text-[var(--brand-text)]" />
                        <span className="leading-snug">{feat}</span>
                      </div>
                    ))}
                  </div>
                </div>

                <div className="pt-2">
                  <Link
                    href={
                      plan.id === "enterprise"
                        ? "/contact"
                        : `/signup?plan=${plan.id}&billing=${billingCycle}&currency=${currency}`
                    }
                    className={`group w-full inline-flex items-center justify-center gap-2 h-11 rounded-none text-xs sm:text-sm font-semibold transition-all duration-200 active:scale-95 ${
                      plan.popular
                        ? "bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)]"
                        : "bg-[#F5F5F5] dark:bg-[#111111] hover:bg-[#EDEDED] dark:hover:bg-[#262626] text-[#111111] dark:text-[#F5F5F5] border border-[#E0E0E0] dark:border-[#2E2E2E]"
                    }`}
                  >
                    <span>{plan.ctaText}</span>
                    <ArrowRight className="w-3.5 h-3.5 transition-transform duration-200 group-hover:translate-x-1" />
                  </Link>
                </div>
              </motion.div>
            );
          })}
        </div>

        {/* Full Comparison Banner */}
        <div className="rounded-3xl bg-white dark:bg-[#191919] border border-[#E0E0E0] dark:border-[#2E2E2E] p-6 sm:p-8 flex flex-col lg:flex-row items-center justify-between gap-6 shadow-xs">
          <div className="space-y-2 text-center lg:text-left max-w-2xl">
            <h3 className="font-heading font-extrabold text-xl sm:text-2xl">
              Compare all 245 features, limits & add-ons
            </h3>
            <p className="text-xs sm:text-sm text-[#595959] dark:text-[#B0B0B0] leading-relaxed">
              Explore the complete side-by-side comparison matrix, add-on packs (+50 member packs, extra branches, WhatsApp), and multi-currency pricing. Existing gym owners can manage subscriptions directly via <strong>Settings → Billing</strong>.
            </p>
            <div className="flex flex-wrap items-center justify-center lg:justify-start gap-4 pt-1 text-xs font-medium text-[#595959] dark:text-[#B0B0B0]">
              <span className="flex items-center gap-1.5">
                <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400" />
                Fixed prices per currency
              </span>
              <span className="flex items-center gap-1.5">
                <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400" />
                10% Grace over cap
              </span>
              <span className="flex items-center gap-1.5">
                <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400" />
                Online checkout on Dashboard
              </span>
            </div>
          </div>

          <div className="shrink-0 w-full lg:w-auto">
            <Link
              href="/pricing"
              className="w-full lg:w-auto inline-flex items-center justify-center gap-2 h-11 px-7 rounded-lg bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] text-xs sm:text-sm font-semibold shadow-sm transition-all active:scale-95"
            >
              <SlidersHorizontal className="w-4 h-4" />
              <span>Compare all plans & features</span>
              <ArrowRight className="w-4 h-4" />
            </Link>
          </div>
        </div>
      </div>
    </section>
  );
}
