"use client";

import Image from "next/image";
import Link from "next/link";

import { CTA_QUIET } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

/** People who train without a gym (personal mode). */
export function IndependentSection() {
  const { t } = useTranslation();
  return (
    <section id="personal" className="scroll-mt-20 border-b border-[#E0E0E0] bg-white">
      <div className="mx-auto grid max-w-[1240px] items-center gap-10 px-5 py-20 sm:px-8 lg:grid-cols-2 lg:gap-16">
        <div className="relative aspect-[3/2]">
          <Image src="/images/gym/yoga.webp" alt={t("home.personal_photo_alt", "A woman doing yoga on a mat at home")} fill sizes="(min-width: 1024px) 560px, 100vw" className="object-cover" />
        </div>
        <div>
          <h2 className="text-[clamp(2.25rem,4.2vw,3.25rem)] text-[#111111]">{t("home.personal_title", "No gym? Use it on your own")}</h2>
          <p className="mt-4 max-w-lg text-lg text-[#444444]">
            {t("home.personal_text", "Log workouts, meals, water and measurements for free. If you join a gym on REPSI later, your history comes with you.")}
          </p>
          <Link href="/signup?mode=independent" className={`${CTA_QUIET} mt-7`}>{t("home.personal_cta", "Create a free personal account")}</Link>
        </div>
      </div>
    </section>
  );
}
