"use client";

import Image from "next/image";

import { TrialButton } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

export function FinalCtaSection() {
  const { t } = useTranslation();
  return (
    <section className="on-ink relative overflow-hidden bg-[#111111] text-white">
      <Image src="/images/gym/kettlebells.webp" alt="" fill sizes="100vw" className="object-cover object-[50%_30%] opacity-30" />
      <div className="relative mx-auto flex max-w-[1240px] flex-wrap items-center justify-between gap-8 px-5 py-20 sm:px-8 sm:py-28">
        <div>
          <h2 className="max-w-2xl text-[clamp(2.25rem,4.2vw,3.25rem)]">{t("home.final_title", "Try it with your own members")}</h2>
          <p className="mt-3 text-lg text-white/75">{t("home.trial_note", "Free for 14 days. No card needed.")}</p>
        </div>
        <TrialButton label={t("home.start_trial", "Start free trial")} className="focus-visible:ring-white focus-visible:ring-offset-[#111111]" />
      </div>
    </section>
  );
}
