import { ArrowUpRight, ArrowDownRight } from "lucide-react";
import { cn, formatCurrency, formatNumber } from "@/lib/utils";

interface StatCardProps {
  label: string;
  sublabel?: string;
  value: number;
  change: number;
  changeType: "increase" | "decrease";
  isCurrency?: boolean;
  iconName?: "users" | "trending-up" | "calendar-check" | "alert-triangle";
}

// We render icons inline by name to keep this a server component
function StatIcon({ name }: { name?: StatCardProps["iconName"] }) {
  const cls = "h-4 w-4 stroke-[2.5]";
  // SVG paths for each icon (from Lucide)
  switch (name) {
    case "users":
      return (
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" className={cls}>
          <path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2" />
          <circle cx="9" cy="7" r="4" />
          <path d="M22 21v-2a4 4 0 0 0-3-3.87" />
          <path d="M16 3.13a4 4 0 0 1 0 7.75" />
        </svg>
      );
    case "trending-up":
      return (
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" className={cls}>
          <polyline points="22 7 13.5 15.5 8.5 10.5 2 17" />
          <polyline points="16 7 22 7 22 13" />
        </svg>
      );
    case "calendar-check":
      return (
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" className={cls}>
          <rect width="18" height="18" x="3" y="4" rx="2" ry="2" />
          <line x1="16" x2="16" y1="2" y2="6" />
          <line x1="8" x2="8" y1="2" y2="6" />
          <line x1="3" x2="21" y1="10" y2="10" />
          <path d="m9 16 2 2 4-4" />
        </svg>
      );
    case "alert-triangle":
      return (
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" className={cls}>
          <path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3" />
          <path d="M12 9v4" />
          <path d="M12 17h.01" />
        </svg>
      );
    default:
      return null;
  }
}

export function StatCard({
  label,
  sublabel,
  value,
  change,
  changeType,
  isCurrency = false,
  iconName,
}: StatCardProps) {
  const isPositive = changeType === "increase" && change > 0;
  const isNeutral = change === 0;
  const formattedValue = isCurrency ? formatCurrency(value) : formatNumber(value);
  const absChange = Math.abs(change);

  return (
    <div className="border border-[var(--border)] bg-[var(--surface)] p-4 sm:p-6">
      <div className="flex items-center justify-between gap-3">
        <span className="text-sm font-medium text-[var(--text-secondary)]">{label}</span>
        {iconName && <span className="shrink-0 text-[var(--text)]" aria-hidden><StatIcon name={iconName} /></span>}
      </div>

      <p className="font-display mt-2 text-5xl leading-none tabular-nums text-[var(--text)]">{formattedValue}</p>

      <div className="mt-3 flex items-center gap-2 text-xs">
        {!isNeutral && (
          <span className={cn("inline-flex items-center gap-0.5 font-bold", isPositive ? "text-[var(--success-foreground)]" : "text-[var(--error-foreground)]")}>
            {isPositive ? <ArrowUpRight className="h-3.5 w-3.5" aria-hidden /> : <ArrowDownRight className="h-3.5 w-3.5" aria-hidden />}
            {isPositive ? "+" : "-"}{absChange}%
          </span>
        )}
        {sublabel && <span className="truncate text-[var(--text-muted)]">{sublabel}</span>}
      </div>
    </div>
  );
}
