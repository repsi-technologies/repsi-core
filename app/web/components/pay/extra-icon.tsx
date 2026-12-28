import {
  Building2, CalendarDays, Globe, Infinity as NoLimit, Lightbulb, Megaphone, Plus, Salad, Target, UserPlus, UsersRound, Wallet,
  type LucideIcon,
} from "lucide-react";

import { cn } from "@/lib/utils";

const ICONS: Record<string, LucideIcon> = {
  crm: Target, website: Globe, diet: Salad, classes: CalendarDays, broadcasts: Megaphone, ai_insights: Lightbulb, expenses: Wallet,
  members_50: UserPlus, members_unlimited: NoLimit, team_5: UsersRound, branch: Building2,
};

/** One small picture per extra. Decorative: the name next to it says the same. */
export function ExtraIcon({ code, on }: { code: string; on?: boolean }) {
  const Icon = ICONS[code] ?? Plus;
  return (
    <span
      aria-hidden
      className={cn(
        "grid size-12 shrink-0 place-items-center rounded-full transition-colors",
        on ? "bg-[var(--accent)] text-[var(--accent-foreground)]" : "bg-[var(--teal-soft)] text-[var(--text)]",
      )}
    >
      <Icon className="size-6" strokeWidth={1.75} />
    </span>
  );
}
