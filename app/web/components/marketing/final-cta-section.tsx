"use client";

import Link from "next/link";

import { CTA } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

export function FinalCtaSection() {
  const { t } = useTranslation();
  return (
    <section className="bg-[#FF5A1F] text-[#111111]">
      <div className="mx-auto flex max-w-[1240px] flex-wrap items-end justify-between gap-8 px-5 py-16 sm:px-8 sm:py-20">
        <div>
          <h2 className="max-w-2xl text-[clamp(2.75rem,6vw,5rem)]">{t("home.final_title", "Try it with your own members")}</h2>
          <p className="mt-4 text-lg">{t("home.trial_note", "Free for 14 days. No card needed.")}</p>
        </div>
        <Link href="/signup" className={CTA}>{t("home.start_trial", "Start free trial")}</Link>
      </div>
    </section>
  );
}
