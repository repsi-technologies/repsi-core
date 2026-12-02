"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { BookOpen, BrainCircuit, Dumbbell, Footprints, House, ShoppingBag, TrendingUp, UserRound, Utensils } from "lucide-react";
import { cn } from "@/lib/utils";

const navigation = [
  { href: "/independent", label: "Home", icon: House },
  { href: "/independent/activity", label: "Activity", icon: Footprints },
  { href: "/independent/workouts", label: "Workouts", icon: Dumbbell },
  { href: "/independent/nutrition", label: "Nutrition", icon: Utensils },
  { href: "/independent/exercises", label: "Exercises", icon: BookOpen },
  { href: "/independent/progress", label: "Progress", icon: TrendingUp },
  { href: "/independent/ai-coach", label: "AI Coach", icon: BrainCircuit },
  { href: "/independent/profile", label: "Profile", icon: UserRound },
  { href: "/independent/shop", label: "Shop", icon: ShoppingBag },
];

export function IndependentShell({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();

  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] pb-16 md:pb-0">
      <a
        href="#main-content"
        className="sr-only z-50 rounded-md bg-[var(--surface)] p-3 text-sm font-medium text-[var(--text)] focus:not-sr-only focus:fixed focus:left-4 focus:top-4 focus:ring-2 focus:ring-[var(--ring)]"
      >
        Skip to content
      </a>
      <header className="border-b border-[var(--border)] bg-[var(--surface)]">
        <div className="mx-auto flex min-h-16 max-w-7xl items-center justify-between gap-4 px-4 sm:px-6">
          <Link href="/independent" className="shrink-0 text-lg font-bold tracking-tight text-[var(--text)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]">
            REPSI
            <span className="ml-2 hidden text-xs font-medium text-[var(--text-muted)] sm:inline">Personal Fitness · Free</span>
          </Link>
          <nav aria-label="Personal fitness navigation" className="hidden md:flex min-w-0 gap-1 overflow-x-auto py-2">
            {navigation.map(({ href, label, icon: Icon }) => {
              const active = pathname === href || (href !== "/independent" && pathname.startsWith(`${href}/`));
              return (
                <Link
                  key={href}
                  href={href}
                  aria-current={active ? "page" : undefined}
                  className={cn(
                    "inline-flex min-h-10 shrink-0 items-center gap-2 rounded-lg px-3 text-sm font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]",
                    active
                      ? "bg-[var(--primary-soft)] text-[var(--primary-dark)]"
                      : "text-[var(--text-secondary)] hover:bg-[var(--surface-hover)] hover:text-[var(--text)]",
                  )}
                >
                  <Icon className="h-4 w-4" aria-hidden="true" />
                  {label}
                </Link>
              );
            })}
          </nav>
        </div>
      </header>
      <main id="main-content" className="mx-auto w-full max-w-7xl px-4 py-6 sm:px-6 sm:py-8">
        {children}
      </main>
      {/* Mobile bottom bar matching the 5 core independent tabs */}
      <nav
        aria-label="Mobile personal navigation"
        className="fixed inset-x-0 bottom-0 z-40 grid grid-cols-5 border-t border-[var(--border)] bg-[var(--surface)] md:hidden"
      >
        {[
          navigation[0],
          navigation[1],
          navigation[2],
          navigation[3],
          navigation[7],
        ].map(({ href, label, icon: Icon }) => {
          const active = pathname === href || (href !== "/independent" && pathname.startsWith(`${href}/`));
          return (
            <Link
              key={href}
              href={href}
              aria-current={active ? "page" : undefined}
              className={cn(
                "flex min-h-14 flex-col items-center justify-center gap-1 text-[11px] font-medium",
                active ? "text-[var(--primary-dark)]" : "text-[var(--text-secondary)]",
              )}
            >
              <Icon className="h-4 w-4" aria-hidden="true" />
              <span>{label}</span>
            </Link>
          );
        })}
      </nav>
    </div>
  );
}
