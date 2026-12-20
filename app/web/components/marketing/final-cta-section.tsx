"use client";

import Link from "next/link";

import { useTranslation } from "@/lib/i18n";

export function FinalCtaSection() {
  const { t } = useTranslation();
  return (
    <section className="on-ink bg-[#111111] text-white">
      <div className="mx-auto flex max-w-[1240px] flex-wrap items-center justify-between gap-8 px-5 py-16 sm:px-8 sm:py-20">
        <div>
          <h2 className="max-w-2xl text-[clamp(2.25rem,4.2vw,3.25rem)]">{t("home.final_title", "Try it with your own members")}</h2>
          <p className="mt-3 text-lg text-white/75">{t("home.trial_note", "Free for 14 days. No card needed.")}</p>
        </div>
        <Link
          href="/signup"
          className="inline-flex h-[52px] items-center justify-center bg-white px-7 text-base font-semibold text-[#111111] transition-colors hover:bg-[#E0E0E0] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F] focus-visible:ring-offset-2 focus-visible:ring-offset-[#111111]"
        >
          {t("home.start_trial", "Start free trial")}
        </Link>
      </div>
    </section>
  );
}
