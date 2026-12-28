"use client";

import { H2, WRAP } from "@/components/marketing/home-hero";
import { IncludedList } from "@/components/marketing/included-list";
import { PlanPicker } from "@/components/marketing/plan-table";
import { useTranslation } from "@/lib/i18n";

/** Everything the app does, then what it costs. */
export function HomePricing() {
  const { t } = useTranslation();
  return (
    <section id="pricing" className={`${WRAP} scroll-mt-20 pt-20 sm:pt-28`}>
      <div className="grid gap-x-16 gap-y-8 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.7fr)]">
        <div>
          <h2 className={H2}>{t("home.all_title", "Every feature in every plan")}</h2>
          <p className="mt-4 text-lg text-[var(--text-secondary)]">{t("home.all_text", "Nothing is sold separately. The plans differ only in how many people and branches they cover, and in setup and support.")}</p>
        </div>
        <IncludedList />
      </div>
      <div className="mt-14"><PlanPicker /></div>
    </section>
  );
}
