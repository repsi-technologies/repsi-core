"use client";

import Link from "next/link";
import { ArrowRight, ChevronDown } from "lucide-react";
import { HOME_FAQS } from "@/lib/home-faq";
import { useTranslation } from "@/lib/i18n";

/** Plain <details> keeps every answer in the server HTML, so crawlers and answer engines can read it. */
export function HomeFaqSection() {
  const { t } = useTranslation();
  return (
    <section
      aria-labelledby="home-faq-title"
      className="bg-[#FAF9F6] dark:bg-[#17191C] text-[#17191C] dark:text-[#F7F7F5] py-16 sm:py-24 border-b border-[#E4E2DC] dark:border-[#3A3F45]"
    >
      <div className="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 xl:px-10 grid grid-cols-1 lg:grid-cols-12 gap-10 lg:gap-12 items-start">
        {/* Left Sticky Intro */}
        <div className="lg:col-span-4 lg:sticky lg:top-28">
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-[11px] font-mono font-bold tracking-[0.14em] uppercase text-[#E25822] bg-[#FDF1EB] dark:bg-[#E25822]/15 border border-[#FACBB7] dark:border-[#E25822]/30 mb-4">
            FAQ
          </span>
          <h2
            id="home-faq-title"
            className="font-heading text-2xl sm:text-3xl lg:text-4xl font-extrabold tracking-tight text-[#17191C] dark:text-[#F7F7F5] leading-[1.14]"
          >
            {t("home_faq.title", "Gym management software — common questions")}
          </h2>
          <p className="mt-3 text-sm text-[#6B6F76] dark:text-[#A6A8AC] leading-relaxed">
            Clear answers about setup, billing, CSV imports, multi-branch roles, and mobile access.
          </p>
          <Link
            href="/contact"
            className="group inline-flex items-center gap-1.5 mt-5 text-xs sm:text-sm font-semibold text-[#E25822] hover:text-[#C94715] transition-colors"
          >
            <span>Have a specific workflow question? Talk to us</span>
            <ArrowRight className="w-3.5 h-3.5 transition-transform group-hover:translate-x-1" aria-hidden />
          </Link>
        </div>

        {/* Right SSR-friendly Accordion */}
        <div className="lg:col-span-8 space-y-3">
          {HOME_FAQS.map((f) => (
            <details
              key={f.id}
              className="group rounded-2xl border border-[#E4E2DC] dark:border-[#3A3F45] bg-white dark:bg-[#24272B] px-5 sm:px-6 py-4 open:pb-5 open:border-[#E25822]/60 transition-colors shadow-2xs"
            >
              <summary className="flex cursor-pointer list-none items-center justify-between gap-4 text-left text-sm sm:text-base font-semibold text-[#17191C] dark:text-[#F7F7F5] [&::-webkit-details-marker]:hidden">
                <h3 className="text-sm sm:text-base font-semibold leading-snug">
                  {t(`home_faq.${f.id}_q`, f.question)}
                </h3>
                <span className="w-7 h-7 rounded-full bg-[#FAF9F6] dark:bg-[#17191C] border border-[#E4E2DC] dark:border-[#3A3F45] flex items-center justify-center shrink-0 text-[#6B6F76] dark:text-[#A6A8AC] group-open:bg-[#FDF1EB] dark:group-open:bg-[#E25822]/15 group-open:text-[#E25822] transition-colors">
                  <ChevronDown
                    className="h-4 w-4 transition-transform duration-200 group-open:rotate-180"
                    aria-hidden
                  />
                </span>
              </summary>
              <p className="mt-3 text-xs sm:text-sm leading-relaxed text-[#6B6F76] dark:text-[#A6A8AC] pr-6">
                {t(`home_faq.${f.id}_a`, f.answer)}
              </p>
            </details>
          ))}
        </div>
      </div>
    </section>
  );
}
