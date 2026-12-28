"use client";

import Image from "next/image";
import Link from "next/link";
import { Check } from "lucide-react";

import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { CTA, CTA_QUIET } from "@/components/marketing/home-hero";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { FeaturePicture } from "@/components/pay/feature-picture";
import { useTranslation } from "@/lib/i18n";
import { cn } from "@/lib/utils";

// Only what the product does today. No numbers about speed, customers or results unless we can show where they come from.
const DAILY = [
  {
    id: "checkin",
    title: "Check-in at the door",
    text: "Members scan a QR code or type their mobile number on a tablet. Staff can check people in from the desk too.",
    points: ["See who is inside right now", "The tablet shows when a plan has ended", "Visit history for every member"],
  },
  {
    id: "members",
    title: "Members and renewals",
    text: "One list with photos, plans, notes and history. Find the people whose plan ends this week and remind them on WhatsApp.",
    points: ["Freeze, renew or change a plan", "Add your current members from a spreadsheet", "Members see their own plan in the app"],
  },
  {
    id: "payments",
    title: "Payments and dues",
    text: "Record cash, card, UPI and bank payments in your own currency, give a numbered receipt and see what each member still owes.",
    points: ["Part payments and balances", "Refunds keep the original record", "Count the cash drawer and close the day"],
  },
  {
    id: "reports",
    title: "Reports",
    text: "Income, dues, visits and expenses for any period. Download them as Excel or PDF for your accountant.",
    points: ["Peak hours", "Members who stopped coming", "Income by payment method"],
  },
];

const MORE = [
  { code: "classes", name: "Classes and bookings", about: "A weekly timetable. Members book, and a waiting list fills the gaps." },
  { code: "diet", name: "Workout and diet plans", about: "Write a plan once and give it to one member or many." },
  { code: "crm", name: "Leads and follow-ups", about: "Everyone who asked about joining, and who to call today." },
  { code: "website", name: "Your own website", about: "Your plans, photos and timings, with a form to join." },
  { code: "broadcasts", name: "Messages to members", about: "Tell everyone, or just one group, by app and email." },
  { code: "expenses", name: "Expenses and profit", about: "Rent, salaries and repairs next to what you earned." },
  { code: "ai_insights", name: "Weekly insights", about: "What changed this week and who has stopped coming." },
  { code: "branch", name: "More than one branch", about: "Every location in one account, side by side. On Growth and Pro." },
];

export function FeaturesView() {
  const { t } = useTranslation();
  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)]">
      <MarketingNav />
      <main>
        <section className="mx-auto max-w-[1200px] px-5 pb-12 pt-10 sm:px-6 sm:pt-16">
          <h1 className="max-w-4xl text-[clamp(2.75rem,6.5vw,5rem)]">{t("marketing_features.hero_title", "Everything your fitness business does, in one place")}</h1>
          <p className="mt-5 max-w-2xl text-lg text-[var(--text-secondary)]">
            {t("marketing_features.hero_subtitle", "Check-in, members, payments, classes, workouts and reports. Every plan has all of it.")}
          </p>
          <div className="mt-8 flex flex-wrap gap-3">
            <Link href="/signup" className={CTA}>{t("home.start_trial", "Start free trial")}</Link>
            <Link href="/pricing" className={CTA_QUIET}>{t("home.price_all", "See plans and prices")}</Link>
          </div>
        </section>

        {DAILY.map((f, i) => (
          <section key={f.id} aria-labelledby={`feature-${f.id}`}>
            <div className={cn("mx-auto grid max-w-[1200px] items-center gap-8 px-5 py-14 sm:px-6 sm:py-20 lg:gap-16", i % 2 ? "lg:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]" : "lg:grid-cols-[minmax(0,2fr)_minmax(0,3fr)]")}>
              <div className={cn(i % 2 === 1 && "lg:order-2")}>
                <h2 id={`feature-${f.id}`} className="text-4xl sm:text-5xl">{f.title}</h2>
                <p className="mt-4 text-lg text-[var(--text-secondary)]">{f.text}</p>
                <ul className="mt-6 space-y-3">
                  {f.points.map((p) => (
                    <li key={p} className="flex gap-3"><Check className="mt-1 size-4 shrink-0 text-[var(--link)]" strokeWidth={3} aria-hidden />{p}</li>
                  ))}
                </ul>
              </div>
              <div className="overflow-hidden rounded-xl bg-[#0A0A0A] pl-5 pt-5 sm:pl-8 sm:pt-8">
                <Image src={`/images/product/${f.id}.webp`} alt={`${f.title} in Repsi, with example data`} width={1800} height={1125} sizes="(min-width: 1024px) 700px, 100vw" className="h-auto w-full rounded-tl-lg" />
              </div>
            </div>
          </section>
        ))}

        <section aria-labelledby="extras-title" className="bg-[var(--background)]">
          <div className="mx-auto max-w-[1200px] px-5 py-16 sm:px-6 sm:py-24">
            <h2 id="extras-title" className="text-4xl sm:text-5xl">The rest is included too</h2>
            <p className="mt-4 max-w-2xl text-lg text-[var(--text-secondary)]">Turn on what you use and leave the rest off. The price stays the same.</p>
            <ul className="mt-10 grid gap-5 sm:grid-cols-2 lg:grid-cols-4">
              {MORE.map((m) => (
                <li key={m.code} className="overflow-hidden rounded-xl border border-[var(--border)] bg-[var(--surface)]">
                  <FeaturePicture code={m.code} />
                  <div className="p-5">
                    <h3 className="text-xl">{m.name}</h3>
                    <p className="mt-1 text-[var(--text-secondary)]">{m.about}</p>
                  </div>
                </li>
              ))}
            </ul>
            <Link href="/pricing" className={cn(CTA, "mt-10")}>{t("home.price_all", "See plans and prices")}</Link>
          </div>
        </section>
      </main>
      <MarketingFooter />
    </div>
  );
}
