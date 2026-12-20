"use client";

import Link from "next/link";

import { FrontDeskDemo } from "@/components/marketing/front-desk-demo";
import { useTranslation } from "@/lib/i18n";

export const CTA =
  "inline-flex h-[52px] items-center justify-center bg-[#111111] px-7 text-base font-semibold text-white transition-colors hover:bg-[#3D3D3D] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F] focus-visible:ring-offset-2";
export const CTA_QUIET =
  "inline-flex h-[52px] items-center justify-center border border-[#111111] bg-white px-7 text-base font-semibold text-[#111111] transition-colors hover:bg-[#F5F5F5] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F] focus-visible:ring-offset-2";

/** The headline is plain server-rendered text because it is the largest thing the browser paints first. */
export function HomeHero() {
  const { t } = useTranslation();
  return (
    <section className="overflow-hidden border-b border-[#E0E0E0] bg-white">
      <div className="mx-auto grid max-w-[1240px] items-center gap-x-16 gap-y-16 px-5 pb-24 pt-28 sm:px-8 md:pt-36 lg:grid-cols-[minmax(0,1.1fr)_minmax(0,1fr)] lg:pb-32">
        <div>
          <h1 className="display-heading text-[clamp(3rem,7.2vw,5.75rem)] text-[#111111]">
            <span className="sr-only">{t("hero.seo_h1", "Gym management software for gyms, studios & personal trainers")}: </span>
            {t("home.hero_title", "Know who's in, who's paid and who's due")}
          </h1>
          <p className="mt-6 max-w-[34rem] text-lg leading-relaxed text-[#444444]">
            {t("home.hero_text", "REPSI runs your gym's front desk, memberships, payments and training from one place. Pay for the basics and add only what you need.")}
          </p>
          <div className="mt-8 flex flex-wrap gap-3">
            <Link href="/signup" className={CTA}>{t("home.start_trial", "Start free trial")}</Link>
            <Link href="/pricing" className={CTA_QUIET}>{t("home.see_prices", "See prices")}</Link>
          </div>
          <p className="mt-4 text-sm text-[#595959]">{t("home.trial_note", "Free for 14 days. No card needed.")}</p>
        </div>
        <FrontDeskDemo />
      </div>
    </section>
  );
}
