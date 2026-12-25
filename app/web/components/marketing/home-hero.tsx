"use client";

import { useEffect, useState } from "react";
import Image from "next/image";
import { useReducedMotion } from "framer-motion";

import { useTranslation } from "@/lib/i18n";

/** The one orange button on a screen, and the quiet one next to it. */
export const CTA =
  "inline-flex h-14 items-center justify-center rounded-full bg-[var(--accent)] px-7 text-[17px] font-bold text-[var(--accent-foreground)] transition-colors hover:bg-[var(--accent-hover)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--ring)]";
export const CTA_QUIET =
  "inline-flex h-14 items-center justify-center rounded-full bg-[var(--teal-soft)] px-7 text-[17px] font-bold text-[var(--text)] transition-colors hover:bg-[var(--border)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--ring)]";
/** Page width and side padding, the same on every public page. */
export const WRAP = "mx-auto max-w-[1200px] px-5 sm:px-6";
export const H2 = "text-[clamp(2.125rem,4vw,3.125rem)]";

/** "Start free trial". Signing up happens in the app, so this is a plain link. */
export function TrialButton({ label, onClick, className = "" }: { label: string; onClick?: () => void; className?: string }) {
  return <a href="/signup" onClick={onClick} className={`${CTA} ${className}`}>{label}</a>;
}

const LAP = "M260 14H892a246 246 0 0 1 0 492H260a246 246 0 0 1 0-492Z";
// Example people, shown once each and then left alone.
const FEED = [
  { who: "Priya N", key: "checked_in", fallback: "checked in", inside: 34 },
  { who: "Sanjay R", key: "paid_upi", fallback: "paid ₹1,499 by UPI", inside: 34 },
  { who: "Meera K", key: "checked_in", fallback: "checked in", inside: 35 },
  { who: "Joel P", key: "finished", fallback: "finished leg day", inside: 34 },
] as const;

/** A photo inside a running track; the orange lap draws once when the page opens. */
export function TrackPhoto({ src, alt, position = "50% 50%", lap = 72, children }: { src: string; alt: string; position?: string; lap?: number; children?: React.ReactNode }) {
  return (
    <div className="relative">
      <svg aria-hidden viewBox="0 0 1152 520" preserveAspectRatio="none" fill="none" className="block h-auto min-h-[260px] w-full">
        <path d={LAP} stroke="var(--border)" strokeWidth="22" />
        <path d={LAP} pathLength={100} stroke="var(--accent)" strokeWidth="22" strokeLinecap="round" strokeDasharray={`${lap} 100`} className="track-lap" />
      </svg>
      <div className="absolute inset-x-[3.6%] inset-y-[8.5%] overflow-hidden rounded-full bg-[var(--primary)]">
        <Image src={src} alt={alt} fill priority sizes="(min-width: 1200px) 1070px, 94vw" className="object-cover" style={{ objectPosition: position }} />
      </div>
      {children}
    </div>
  );
}

/** The headline is plain server-rendered text because it is the largest thing the browser paints first. */
export function HomeHero() {
  const { t } = useTranslation();
  const still = useReducedMotion();
  const [at, setAt] = useState(0);
  useEffect(() => {
    if (still || at >= FEED.length - 1) return;
    const id = setTimeout(() => setAt(at + 1), 2800);
    return () => clearTimeout(id);
  }, [still, at]);
  const now = FEED[at];

  return (
    <section className={`${WRAP} pt-8 sm:pt-10`}>
      <div className="flex flex-wrap items-end gap-x-14 gap-y-6">
        <h1 className="display-heading flex-[999_1_520px] text-[clamp(2.75rem,6.5vw,5.25rem)] !leading-[0.98] [&:lang(hi)]:!leading-[1.25] [&:lang(ml)]:!leading-[1.25] [&:lang(ta)]:!leading-[1.25]">
          <span className="sr-only">{t("hero.seo_h1", "Gym management software for gyms, studios & personal trainers")}: </span>
          {t("home.hero_title", "Know who's in, who's paid and who's due")}
        </h1>
        <div className="flex-[1_1_320px]">
          <p className="text-[19px] leading-normal">
            {t("home.hero_lead", "Repsi runs your front desk, memberships, payments and training from one place. Start with the basics and add only what you need.")}
          </p>
          <div className="mt-5 flex flex-wrap items-center gap-x-4 gap-y-3">
            <TrialButton label={t("home.start_trial", "Start free trial")} />
            <span className="text-[15px] text-[var(--text-secondary)]">{t("home.trial_note", "Free for 14 days. No card needed.")}</span>
          </div>
        </div>
      </div>
      <div className="mt-12 pb-9">
        <TrackPhoto src="/images/gym/studio-class.webp" position="50% 58%" alt={t("home.hero_studio_alt", "A yoga class in a bright studio in Rishikesh")}>
          <div className="absolute -bottom-8 left-1/2 flex min-h-[68px] w-[min(560px,94%)] -translate-x-1/2 items-center gap-3.5 rounded-[34px] bg-[var(--surface)] px-5 py-3 text-base sm:text-[17px]">
            <span aria-hidden className="size-3.5 shrink-0 rounded-full bg-[#1F9D61]" />
            <span className="sr-only">{t("home.example", "Example")}: </span>
            <span className="min-w-0 flex-1"><strong className="font-semibold">{now.who}</strong> {t(`home.live_${now.key}`, now.fallback)}</span>
            <span className="whitespace-nowrap font-display text-lg sm:text-[22px]">{t("home.live_inside", "{count} inside", { count: now.inside })}</span>
          </div>
        </TrackPhoto>
      </div>
    </section>
  );
}
