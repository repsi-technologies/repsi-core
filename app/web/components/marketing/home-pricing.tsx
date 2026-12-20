"use client";

import { useState } from "react";
import Link from "next/link";
import { Check, Plus } from "lucide-react";

import { CTA } from "@/components/marketing/home-hero";
import { FeaturePicture } from "@/components/pay/feature-picture";
import { FLEX_CATALOG, perMonth, previewTotal, rememberChoice, setExtra, type Extras } from "@/lib/flex-plan";
import { useTranslation } from "@/lib/i18n";
import { cn } from "@/lib/utils";

// A taste of the full builder on /pricing: tap to add, watch the total.
const PICKS = ["crm", "website", "diet", "classes", "members_50", "team_5", "broadcasts", "expenses"];

export function HomePricing() {
  const { t } = useTranslation();
  const [extras, setExtras] = useState<Extras>({});
  const [shown, setShown] = useState("crm"); // the extra whose picture is on screen
  const about = FLEX_CATALOG.addons.find((a) => a.code === shown);
  const total = previewTotal(FLEX_CATALOG, "monthly", extras);
  return (
    <section id="pricing" className="scroll-mt-20 border-t border-[#E0E0E0] bg-white py-20 sm:py-28">
      <div className="mx-auto grid max-w-[1240px] items-start gap-12 px-5 sm:px-8 lg:grid-cols-[minmax(0,1fr)_400px] lg:gap-20">
        <div>
          <h2 className="text-[clamp(2.25rem,4.2vw,3.25rem)] text-[#111111]">{t("home.price_title", "Pay only for what you use")}</h2>
          <p className="mt-4 max-w-xl text-lg text-[#444444]">
            {t("home.price_text", "Already have a CRM? Don't pay for ours. Start with Basic and tap the extras your gym needs.")}
          </p>
          <ul className="mt-8 flex flex-wrap gap-3">
            {PICKS.map((code) => {
              const extra = FLEX_CATALOG.addons.find((a) => a.code === code);
              if (!extra) return null;
              const on = !!extras[code];
              return (
                <li key={code}>
                  <button
                    type="button"
                    aria-pressed={on}
                    onClick={() => { setShown(code); setExtras((e) => setExtra(e, code, on ? 0 : 1)); }}
                    onPointerEnter={(e) => { if (e.pointerType === "mouse") setShown(code); }}
                    onFocus={() => setShown(code)}
                    className={cn(
                      "flex min-h-12 items-center gap-3 border px-4 py-2 text-left font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F] focus-visible:ring-offset-2",
                      on ? "border-[#111111] bg-[#111111] text-white" : "border-[#B5B5B5] bg-white text-[#111111] hover:border-[#111111]",
                    )}
                  >
                    {on ? <Check className="size-4 text-[#FF5A1F]" strokeWidth={3} aria-hidden /> : <Plus className="size-4" aria-hidden />}
                    {extra.name}
                    <span className={cn("tabular-nums", on ? "text-white/75" : "text-[#595959]")}>{perMonth(extra.prices.monthly, "monthly")}</span>
                  </button>
                </li>
              );
            })}
          </ul>
          {about && (
            <div className="mt-8 grid border border-[#D6D6D6] sm:grid-cols-[minmax(0,1.3fr)_minmax(0,1fr)]">
              <FeaturePicture code={shown} className="h-48" />
              <div className="flex flex-col justify-center border-t border-[#D6D6D6] p-5 sm:border-l sm:border-t-0">
                <p className="text-lg font-semibold text-[#111111]">{about.name}</p>
                <p className="mt-1 text-[#444444]">{about.about}</p>
              </div>
            </div>
          )}
        </div>
        <div className="border border-[#D6D6D6] bg-white shadow-[0_20px_40px_-24px_rgba(17,17,17,0.3)] p-6 sm:p-8">
          <p className="text-lg font-semibold text-[#111111]">
            {Object.keys(extras).length
              ? t("home.price_with", "Basic with {count} extras", { count: Object.keys(extras).length })
              : t("home.price_basic", "Basic")}
          </p>
          <p className="mt-2 flex items-baseline gap-2 text-[#111111]" aria-live="polite">
            <span className="font-display text-6xl font-bold leading-none tabular-nums">{perMonth(total, "monthly")}</span>
            <span className="text-[#444444]">{t("home.price_month", "a month")}</span>
          </p>
          <p className="mt-4 text-[#444444]">
            {t("home.price_includes", "50 members, 3 trainers, check-in, payments, reminders, workouts, reports and the member app.")}
          </p>
          <p className="mt-2 text-[#444444]">{t("home.price_save", "Pay yearly and save 35%.")}</p>
          <div className="mt-6 grid gap-3">
            <Link href="/signup" onClick={() => rememberChoice("monthly", extras)} className={CTA}>{t("home.start_trial", "Start free trial")}</Link>
            <Link href="/pricing" className="py-2 text-center font-semibold text-[#111111] underline underline-offset-4">{t("home.price_all", "See all extras and prices")}</Link>
          </div>
        </div>
      </div>
    </section>
  );
}
