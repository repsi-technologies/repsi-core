"use client";

import Image from "next/image";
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
    <section className="bg-white">
      <div className="mx-auto grid max-w-[1240px] items-center gap-x-14 gap-y-12 px-5 pb-16 pt-24 sm:px-8 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.05fr)] lg:pb-24">
        <div>
          <h1 className="display-heading text-[clamp(2.875rem,5.6vw,4.75rem)] text-[#111111]">
            <span className="sr-only">{t("hero.seo_h1", "Gym management software for gyms, studios & personal trainers")}: </span>
            {t("home.hero_title", "Know who's in, who's paid and who's due")}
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
        <div className="relative lg:pb-6 lg:pl-28">
          <div className="relative aspect-[4/3] overflow-hidden bg-[#EDEDED] lg:aspect-[12/13]">
            <Image
              src="/images/gym/dumbbell.webp"
              alt={t("home.hero_photo_alt", "A member training with dumbbells at a gym in India")}
              fill
              priority
              sizes="(min-width: 1024px) 520px, 100vw"
              className="object-cover object-[50%_32%]"
            />
          </div>
          <div className="relative z-10 mx-4 -mt-16 sm:mx-10 lg:absolute lg:bottom-0 lg:left-0 lg:mx-0 lg:mt-0 lg:w-[350px]">
            <FrontDeskDemo />
          </div>
        </div>
      </div>
    </section>
  );
}
