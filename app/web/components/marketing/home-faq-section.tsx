"use client";

import Link from "next/link";
import { ChevronDown } from "lucide-react";

import { H2, WRAP } from "@/components/marketing/home-hero";
import { HOME_FAQS } from "@/lib/home-faq";
import { useTranslation } from "@/lib/i18n";

/** Questions as plain <details>, so every answer is in the server HTML for crawlers and answer engines. */
export function FaqList({ items }: { items: { q: string; a: string }[] }) {
  return (
    <div className="flex flex-col gap-2.5">
      {items.map((f) => (
        <details key={f.q} className="group rounded-[24px] bg-[var(--surface)] px-6 open:bg-[var(--primary-soft)]">
          <summary className="flex min-h-16 cursor-pointer list-none items-center justify-between gap-4 rounded-[24px] py-4 [&::-webkit-details-marker]:hidden">
            <h3 className="font-sans text-lg font-semibold leading-snug tracking-normal">{f.q}</h3>
            <ChevronDown className="size-5 shrink-0 transition-transform duration-200 group-open:rotate-180" aria-hidden />
          </summary>
          <p className="max-w-2xl pb-6 text-[17px] leading-relaxed">{f.a}</p>
        </details>
      ))}
    </div>
  );
}

export function HomeFaqSection() {
  const { t } = useTranslation();
  return (
    <section aria-labelledby="home-faq-title" className={`${WRAP} grid gap-10 py-24 sm:py-32 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.8fr)] lg:gap-16`}>
      <div>
        <h2 id="home-faq-title" className={H2}>{t("home.faq_title", "Common questions")}</h2>
        <p className="mt-4 text-lg text-[var(--text-secondary)]">
          {t("home.faq_text", "Something else?")}{" "}
          <Link href="/contact" className="font-semibold text-[var(--brand-text)] underline underline-offset-4">{t("home.faq_contact", "Ask us")}</Link>
        </p>
      </div>
      <FaqList items={HOME_FAQS.map((f) => ({ q: f.question, a: f.answer }))} />
    </section>
  );
}
