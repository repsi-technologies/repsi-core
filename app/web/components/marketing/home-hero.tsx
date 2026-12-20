"use client";

import Image from "next/image";
import Link from "next/link";
import { ArrowRight, Check } from "lucide-react";
import { FrontDeskDemo } from "@/components/marketing/front-desk-demo";
import { useTranslation } from "@/lib/i18n";

export const CTA =
  "inline-flex h-[52px] items-center justify-center gap-2 bg-[#FF5A1F] px-7 text-base font-semibold text-[#111111] transition-colors hover:bg-[#FF7A47] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#111111] focus-visible:ring-offset-2";
export const CTA_QUIET =
  "inline-flex h-[52px] items-center justify-center border border-[#111111] bg-white px-7 text-base font-semibold text-[#111111] transition-colors hover:bg-[#F5F5F5] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F] focus-visible:ring-offset-2";

/** "Start free trial": the one orange button on each screen. Signing up happens in the app, so this is a plain link. */
export function TrialButton({ label, onClick, className = "" }: { label: string; onClick?: () => void; className?: string }) {
  return (
    <a href="/signup" onClick={onClick} className={`group ${CTA} ${className}`}>
      {label}
      <ArrowRight className="size-5 transition-transform duration-200 group-hover:translate-x-1 motion-reduce:transition-none" aria-hidden />
    </a>
  );
}

/** The headline is plain server-rendered text because it is the largest thing the browser paints first. */
export function HomeHero() {
  const { t } = useTranslation();
  return (
    <section className="bg-white">
      <div className="mx-auto grid max-w-[1240px] items-center gap-x-14 gap-y-12 px-5 pb-16 pt-24 sm:px-8 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.05fr)] lg:pb-24">
        <div className="hero-rise">
          <h1 className="display-heading text-[clamp(2.875rem,5.6vw,4.75rem)] text-[#111111]">
            <span className="sr-only">{t("hero.seo_h1", "Gym management software for gyms, studios & personal trainers")}: </span>
            {t("home.hero_title", "Know who's in, who's paid and who's due")}
          </h1>
          <p className="mt-6 max-w-[34rem] text-lg leading-relaxed text-[#444444]">
            {t("home.hero_text", "REPSI runs your gym's front desk, memberships, payments and training from one place. Pay for the basics and add only what you need.")}
          </p>
          <div className="mt-8 flex flex-wrap gap-3">
            <TrialButton label={t("home.start_trial", "Start free trial")} />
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
              className="hero-photo object-cover object-[50%_32%]"
            />
          </div>
          <div className="hero-toast absolute right-3 top-3 z-10 hidden items-center gap-3 border border-[#D6D6D6] bg-white px-4 py-3 text-[#111111] shadow-[0_16px_32px_-20px_rgba(17,17,17,0.5)] sm:flex lg:-right-4 lg:top-10">
            <span className="grid size-8 place-items-center bg-[#116B35] text-white"><Check className="size-5" strokeWidth={3} aria-hidden /></span>
            <span className="text-sm font-semibold">{t("home.hero_toast", "₹1,499 received by UPI")}</span>
          </div>
          <div className="relative z-10 mx-4 -mt-16 sm:mx-10 lg:absolute lg:bottom-0 lg:left-0 lg:mx-0 lg:mt-0 lg:w-[350px]">
            <FrontDeskDemo />
          </div>
        </div>
      </div>
    </section>
  );
}
