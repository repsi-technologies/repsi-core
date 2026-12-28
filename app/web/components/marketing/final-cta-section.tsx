"use client";

import { H2, WRAP } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

/** The last thing before the footer: one full orange band, black on orange. */
export function FinalCtaSection() {
  const { t } = useTranslation();
  return (
    <section className="bg-[var(--accent)] text-[#0A0A0A]">
      <div className={`${WRAP} flex flex-wrap items-center gap-x-12 gap-y-6 py-14 sm:py-16`}>
        <div className="flex-[999_1_380px]">
          <h2 className={H2}>{t("home.final_title", "Try it with your own members")}</h2>
          <p className="mt-2 text-lg font-medium">{t("home.trial_note", "Free for 14 days. No card needed.")}</p>
        </div>
        <a href="/signup" className="inline-flex h-14 items-center justify-center rounded-lg bg-[#0A0A0A] px-7 text-[17px] font-bold text-white transition-colors hover:bg-[#2B2B2B] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#0A0A0A]">
          {t("home.start_trial", "Start free trial")}
        </a>
      </div>
    </section>
  );
}
