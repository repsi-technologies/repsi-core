"use client";

import Image from "next/image";
import Link from "next/link";
import { Check, Video } from "lucide-react";

import { FaqList } from "@/components/marketing/home-faq-section";
import { CTA_QUIET, H2, TrialButton, WRAP } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";
import { PLANS, money, useCurrency } from "@/lib/plans";
import { cn } from "@/lib/utils";

// An example day. The people are made up.
const DAY = [
  { time: "6:30", who: "Anand R", what: "Legs, at the park", online: false },
  { time: "8:00", who: "Sana F", what: "Video call", online: true },
  { time: "18:00", who: "Latha K", what: "Push day, at home", online: false },
];
const DOES = [
  { title: "Your clients", text: "Add people by phone number, Repsi ID or an invitation link. They say yes before you see anything about them." },
  { title: "Workout and diet plans", text: "Write a plan once and give it to one client or many. They tick off sets and meals in their app." },
  { title: "Sessions and video calls", text: "Put sessions on the calendar. Save your Google Meet or Zoom link once and it goes on every online session." },
  { title: "Payments", text: "Sell packs of sessions or months, record the payment and send a receipt. In India, show your UPI QR." },
  { title: "Progress and form checks", text: "See weight, measurements and finished workouts. Clients share a video link of an exercise and you write back what to change." },
  { title: "Reminders", text: "The app reminds clients about sessions and payments. One tap opens WhatsApp with the message written." },
];
const FAQ = [
  { q: "Do I need a gym?", a: "No. You get your own space, with only the tools a trainer needs. If you also work at a gym that uses Repsi, you switch between the two in the same app." },
  { q: "What does it cost?", a: "The Basic plan, with every feature included, plus a one-time setup fee with your first payment (₹499 in India). The first 14 days are free and need no card." },
  { q: "Are video calls inside the app?", a: "You use your own Google Meet or Zoom link. Clients tap Join on the session and the call opens." },
  { q: "What can my clients see?", a: "Their own plans, sessions, payments and messages with you. Never another client's." },
];

export function TrainerPage() {
  const { t } = useTranslation();
  const [currency] = useCurrency();
  return (
    <>
      <section className="on-ink grid overflow-hidden bg-[#0A0A0A] text-white lg:min-h-[640px] lg:grid-cols-[minmax(0,1.15fr)_minmax(0,1fr)]">
        <div className="flex flex-col justify-end px-5 py-12 sm:px-6 lg:py-20 lg:pl-[max(24px,calc((100vw-1200px)/2+24px))] lg:pr-12">
          <h1 className="text-[clamp(2.75rem,5.4vw,4.75rem)] !leading-[1.02]"><span className="sr-only">Software for personal trainers and coaches: </span>You don&apos;t need a gym to run a training business</h1>
          <p className="mt-5 max-w-[34rem] text-[19px] leading-normal text-[#D6D6D6]">Clients, plans, video calls, reminders and payments, in an app made for trainers who work for themselves.</p>
          <div className="mt-7 flex flex-wrap items-center gap-x-5 gap-y-3">
            <TrialButton label={t("home.start_trial", "Start free trial")} />
            <span className="text-[15px] text-[#C4C4C4]">{t("home.trial_note", "Free for 14 days. No card needed.")}</span>
          </div>
        </div>
        <div className="relative min-h-[340px] lg:min-h-0"><Image src="/images/gym/wrist-wrap.webp" alt="A trainer in a dark gym wrapping his wrists" fill priority sizes="(min-width: 1024px) 46vw, 100vw" className="object-cover" style={{ objectPosition: "50% 20%" }} /></div>
      </section>

      <section className={`${WRAP} flex flex-wrap items-center gap-x-[72px] gap-y-10 pt-20 sm:pt-28`}>
        <div className="min-w-0 flex-[1_1_380px]">
          <h2 className={H2}>Your whole day on one screen</h2>
          <p className="mt-4 text-lg">Open the app in the morning and see who you train, where, and which plan they are on. Tap a video session to start the call.</p>
          <Link href="/trainer" className={cn(CTA_QUIET, "mt-7")}>Read the trainer guide</Link>
        </div>
        <div className="min-w-0 flex-[1_1_440px] rounded-xl bg-[#0A0A0A] px-6 py-9 text-white sm:px-8">
          <p className="font-display text-4xl">3 sessions today</p>
          <ul className="mt-6 flex flex-col gap-2.5">
            {DAY.map((d) => (
              <li key={d.time} className="flex min-h-16 items-center gap-4 rounded-lg bg-white px-5 py-2.5 text-[#0A0A0A]">
                <span className="w-14 font-display text-xl tabular-nums">{d.time}</span>
                <span className="flex-1"><strong className="block font-semibold">{d.who}</strong><span className="text-[15px] text-[#5C5C5C]">{d.what}</span></span>
                {d.online ? <span className="inline-flex items-center gap-1.5 rounded-lg bg-[#FF5A1F] px-4 py-2 font-bold text-[#0A0A0A]"><Video className="size-4" aria-hidden />Join</span> : <Check className="size-5 text-[#0F6B38]" strokeWidth={3} aria-hidden />}
              </li>
            ))}
          </ul>
        </div>
      </section>

      <section className={`${WRAP} pt-20 sm:pt-28`}>
        <h2 className={cn(H2, "max-w-2xl")}>Everything between &ldquo;can you train me?&rdquo; and &ldquo;same time next month&rdquo;</h2>
        <dl className="mt-10 grid gap-x-14 gap-y-9 sm:grid-cols-2 lg:grid-cols-3">
          {DOES.map((d) => (
            <div key={d.title}><dt className="font-display text-2xl">{d.title}</dt><dd className="mt-2 text-[17px] text-[var(--text-secondary)]">{d.text}</dd></div>
          ))}
        </dl>
      </section>

      <section className={`${WRAP} grid items-center gap-10 pt-20 sm:pt-28 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.2fr)] lg:gap-16`}>
        <div className="relative h-[320px] overflow-hidden rounded-xl sm:h-[420px]"><Image src="/images/gym/dumbbell.webp" alt="" fill sizes="(min-width: 1024px) 520px, 94vw" className="object-cover" style={{ objectPosition: "50% 20%" }} /></div>
        <div>
          <h2 className={H2}>{money(PLANS[0].prices[currency].monthly, currency)} a month</h2>
          <p className="mt-4 text-lg">The Basic plan, with every feature and room for 100 clients. A one-time setup fee is added to your first payment. You can stop whenever you like.</p>
          <TrialButton label={t("home.start_trial", "Start free trial")} className="mt-7" />
        </div>
      </section>

      <section className={`${WRAP} py-24 sm:py-32`}>
        <div className="mx-auto max-w-3xl"><h2 className={cn(H2, "mb-8")}>{t("home.faq_title", "Common questions")}</h2><FaqList items={FAQ} /></div>
      </section>
    </>
  );
}
