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
      className="bg-[#F5F5F5] dark:bg-[#111111] text-[#111111] dark:text-[#F5F5F5] py-16 sm:py-24 border-b border-[#E0E0E0] dark:border-[#2E2E2E]"
    >
      <div className="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 xl:px-10 grid grid-cols-1 lg:grid-cols-12 gap-10 lg:gap-12 items-start">
        {/* Left Sticky Intro */}
        <div className="lg:col-span-4 lg:sticky lg:top-28">
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-lg text-[11px] font-mono font-bold tracking-[0.14em] uppercase text-[var(--brand-text)] bg-[#EDEDED] dark:bg-[#FF5A1F]/15 border border-[#E0E0E0] dark:border-[#FF5A1F]/30 mb-4">
            FAQ
          </span>
          <h2
            id="home-faq-title"
            className="font-heading text-2xl sm:text-3xl lg:text-4xl font-extrabold tracking-tight text-[#111111] dark:text-[#F5F5F5] leading-[1.14]"
          >
            {t("home_faq.title", "Gym management software — common questions")}
          </h2>
          <p className="mt-3 text-sm text-[#595959] dark:text-[#B0B0B0] leading-relaxed">
            Clear answers about setup, billing, CSV imports, multi-branch roles, and mobile access.
          </p>
          <Link
            href="/contact"
            className="group inline-flex items-center gap-1.5 mt-5 text-xs sm:text-sm font-semibold text-[var(--brand-text)] hover:text-[#E04A12] transition-colors"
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
              className="group rounded-2xl border border-[#E0E0E0] dark:border-[#2E2E2E] bg-white dark:bg-[#191919] px-5 sm:px-6 py-4 open:pb-5 open:border-[#FF5A1F]/60 transition-colors shadow-2xs"
            >
              <summary className="flex cursor-pointer list-none items-center justify-between gap-4 text-left text-sm sm:text-base font-semibold text-[#111111] dark:text-[#F5F5F5] [&::-webkit-details-marker]:hidden">
                <h3 className="text-sm sm:text-base font-semibold leading-snug">
                  {t(`home_faq.${f.id}_q`, f.question)}
                </h3>
                <span className="w-7 h-7 rounded-full bg-[#F5F5F5] dark:bg-[#111111] border border-[#E0E0E0] dark:border-[#2E2E2E] flex items-center justify-center shrink-0 text-[#595959] dark:text-[#B0B0B0] group-open:bg-[#EDEDED] dark:group-open:bg-[#FF5A1F]/15 group-open:text-[var(--brand-text)] transition-colors">
                  <ChevronDown
                    className="h-4 w-4 transition-transform duration-200 group-open:rotate-180"
                    aria-hidden
                  />
                </span>
              </summary>
              <p className="mt-3 text-xs sm:text-sm leading-relaxed text-[#595959] dark:text-[#B0B0B0] pr-6">
                {t(`home_faq.${f.id}_a`, f.answer)}
              </p>
            </details>
          ))}
        </div>
      </div>
    </section>
  );
}
