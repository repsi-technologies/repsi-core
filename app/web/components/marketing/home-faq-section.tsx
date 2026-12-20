"use client";

import Link from "next/link";
import { ChevronDown } from "lucide-react";

import { HOME_FAQS } from "@/lib/home-faq";
import { useTranslation } from "@/lib/i18n";

/** Plain <details> keeps every answer in the server HTML, so crawlers and answer engines can read it. */
export function HomeFaqSection() {
  const { t } = useTranslation();
  return (
    <section aria-labelledby="home-faq-title" className="bg-white py-20 sm:py-28">
      <div className="mx-auto grid max-w-[1240px] gap-10 px-5 sm:px-8 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.8fr)] lg:gap-16">
        <div>
          <h2 id="home-faq-title" className="text-[clamp(2.25rem,4.2vw,3.25rem)] text-[#111111]">{t("home.faq_title", "Common questions")}</h2>
          <p className="mt-4 text-lg text-[#444444]">
            {t("home.faq_text", "Something else?")}{" "}
            <Link href="/contact" className="font-semibold text-[var(--brand-text)] underline underline-offset-4">{t("home.faq_contact", "Ask us")}</Link>
          </p>
        </div>
        <div className="divide-y divide-[#D6D6D6] border-y border-[#D6D6D6]">
          {HOME_FAQS.map((f) => (
            <details key={f.id} className="group">
              <summary className="flex min-h-16 cursor-pointer list-none items-center justify-between gap-4 py-4 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F] [&::-webkit-details-marker]:hidden">
                <h3 className="text-lg font-semibold text-[#111111]">{f.question}</h3>
                <ChevronDown className="size-5 shrink-0 transition-transform duration-200 group-open:rotate-180" aria-hidden />
              </summary>
              <p className="max-w-2xl pb-6 leading-relaxed text-[#444444]">{f.answer}</p>
            </details>
          ))}
        </div>
      </div>
    </section>
  );
}
