import Link from "next/link";
import { ArrowRight, Dumbbell, Building2, HeartPulse } from "lucide-react";
import { GUIDES, GUIDE_ORDER } from "@/lib/guides-data";

const ICON = { owner: Building2, trainer: Dumbbell, user: HeartPulse } as const;

/** Cards linking the three role guides, used by /docs and /help. */
export function GuideHub() {
  return (
    <div className="mx-auto mt-12 grid w-full max-w-5xl gap-4 text-left sm:grid-cols-3">
      {GUIDE_ORDER.map((role) => {
        const g = GUIDES[role];
        const Icon = ICON[role];
        return (
          <Link
            key={role}
            href={g.path}
            className="group flex flex-col rounded-3xl border border-[var(--border)] bg-[var(--background)] p-6 shadow-sm transition-all hover:-translate-y-0.5 hover:border-[var(--primary)] hover:shadow-md"
          >
            <span className="flex h-11 w-11 items-center justify-center rounded-xl bg-[var(--primary-soft)] text-[var(--primary)]">
              <Icon className="h-5 w-5" aria-hidden />
            </span>
            <p className="mt-4 text-sm font-semibold text-[var(--primary)]">For {g.label.toLowerCase()}</p>
            <p className="mt-1 text-lg font-bold text-[var(--text)]">{g.title}</p>
            <p className="mt-2 flex-1 text-sm leading-relaxed text-[var(--text-muted)]">{g.intro}</p>
            <span className="mt-4 inline-flex items-center gap-1 text-sm font-semibold text-[var(--text)]">
              Read the guide
              <ArrowRight className="h-4 w-4 transition-transform group-hover:translate-x-0.5" aria-hidden />
            </span>
          </Link>
        );
      })}
    </div>
  );
}
