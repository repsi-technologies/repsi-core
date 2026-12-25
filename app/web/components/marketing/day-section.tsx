"use client";

import { useState } from "react";
import Link from "next/link";

import { H2, WRAP } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";
import { cn } from "@/lib/utils";

// Example numbers for one made-up day, to show what each part of the app tells you.
const DAY = [
  {
    id: "checkin", title: "Check-in", text: "Members scan and walk in. Expired plans are flagged at the door.",
    big: "34", note: "people inside at 7:10 am",
    rows: [["Priya N", "Plan valid to 14 Jan"], ["Arjun D", "Plan valid to 2 Mar"], ["Karthik S", "Expired 2 days ago"]],
  },
  {
    id: "payments", title: "Payments", text: "Record UPI and cash, send receipts, chase dues on WhatsApp.",
    big: "₹18,450", note: "collected today, 9 members still due",
    rows: [["Sanjay R", "₹1,499 by UPI"], ["Divya M", "₹2,999 due today"], ["Karthik S", "Reminder sent"]],
  },
  {
    id: "training", title: "Training", text: "Trainers build workouts and diets. Members follow them in the app.",
    big: "12", note: "clients on a plan with Coach Nisha",
    rows: [["Anand R", "Push day done"], ["Sana F", "New diet plan"], ["Latha K", "Form video to review"]],
  },
] as const;

export function DaySection() {
  const { t } = useTranslation();
  const [at, setAt] = useState(0);
  const day = DAY[at];
  const s = (key: string, fallback: string) => t(`home.day_${day.id}_${key}`, fallback);
  return (
    <section id="why-repsi" className={`${WRAP} flex scroll-mt-20 flex-wrap items-center gap-x-[72px] gap-y-10 pt-24 sm:pt-36`}>
      <div className="min-w-0 flex-[1_1_380px]">
        <h2 className={H2}>{t("home.day_title", "See a day at your gym")}</h2>
        <div className="mt-6 flex flex-col gap-2">
          {DAY.map((d, i) => (
            <button key={d.id} type="button" aria-pressed={i === at} onClick={() => setAt(i)}
              className={cn("rounded-[26px] px-5 py-4 text-left transition-colors", i === at ? "bg-[var(--primary-soft)]" : "hover:bg-[var(--surface-hover)]")}>
              <span className="block font-display text-[22px]">{t(`home.day_${d.id}`, d.title)}</span>
              <span className="text-[17px]">{t(`home.day_${d.id}_text`, d.text)}</span>
            </button>
          ))}
        </div>
        <Link href="/features" className="mt-5 inline-block px-5 py-2 font-semibold text-[var(--brand-text)] underline underline-offset-4">{t("home.tour_all", "See every feature")}</Link>
      </div>
      <div aria-live="polite" className="flex min-h-[400px] min-w-0 flex-[1_1_440px] flex-col justify-center rounded-[36px] bg-[var(--primary)] px-6 py-10 text-white sm:rounded-[48px] sm:px-8">
        <p className="sr-only">{t("home.example", "Example")}</p>
        <p className="font-display text-[clamp(3.25rem,7vw,5.75rem)] leading-[0.95]">{day.big}</p>
        <p className="mb-7 mt-2.5 text-xl text-[#CFE3E1]">{s("note", day.note)}</p>
        <ul className="flex flex-col gap-2.5">
          {day.rows.map(([who, what], i) => (
            <li key={who} className="flex min-h-14 items-center gap-3.5 rounded-[28px] bg-white px-5 py-2.5 text-[#0F3336]">
              <strong className="flex-1 font-semibold">{who}</strong>
              <span className="text-right text-[15px] text-[#4A6668]">{s(`row${i + 1}`, what)}</span>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
