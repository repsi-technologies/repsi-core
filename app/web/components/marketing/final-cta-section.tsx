"use client";

import { H2, TrialButton, WRAP } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

/** The last thing before the footer, on the footer's own teal. */
export function FinalCtaSection() {
  const { t } = useTranslation();
  return (
    <section className="on-ink bg-[#0F4A4C] text-white">
      <div className={`${WRAP} flex flex-wrap items-center gap-x-12 gap-y-6 pb-4 pt-16`}>
        <div className="flex-[999_1_380px]">
          <h2 className={H2}>{t("home.final_title", "Try it with your own members")}</h2>
          <p className="mt-2 text-lg text-[#CFE3E1]">{t("home.trial_note", "Free for 14 days. No card needed.")}</p>
        </div>
        <TrialButton label={t("home.start_trial", "Start free trial")} />
      </div>
    </section>
  );
}
