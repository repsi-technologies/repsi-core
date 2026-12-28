"use client";

import { useTranslation } from "@/lib/i18n";
import { INCLUDED } from "@/lib/plans";

/** Every feature, as a plain ruled list. All plans have all of them. */
export function IncludedList({ className = "" }: { className?: string }) {
  const { t } = useTranslation();
  return (
    <ul className={`grid border-t border-[var(--border-strong)] sm:grid-cols-2 sm:gap-x-10 ${className}`}>
      {INCLUDED.map(([id, name]) => (
        <li key={id} className="flex min-h-14 items-center border-b border-[var(--border)] py-2.5 font-display text-[21px] font-semibold leading-tight">{t(`plans.has_${id}`, name)}</li>
      ))}
    </ul>
  );
}
