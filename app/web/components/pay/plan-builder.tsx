"use client";

import { useId } from "react";
import { Check, Minus, Plus } from "lucide-react";

import { FeaturePicture } from "@/components/pay/feature-picture";
import {
  BASIC_INCLUDES, CYCLE_NAMES, limitsWith, perMonth, setExtra,
  type Extras, type FlexCatalog, type FlexExtra,
} from "@/lib/flex-plan";
import type { BillingCycle } from "@/lib/saas-billing";
import { cn } from "@/lib/utils";

const GROUPS: { title: string; codes: string[] }[] = [
  { title: "Room to grow", codes: ["members_50", "members_unlimited", "team_5", "branch"] },
  { title: "Extra tools", codes: ["crm", "website", "diet", "classes", "broadcasts", "ai_insights", "expenses"] },
];

const count = (n: number, one: string, many: string) => (n < 0 ? `Unlimited ${many}` : `${n} ${n === 1 ? one : many}`);

export function limitSentence(limits: Record<string, number>): string {
  return [
    count(limits.members, "member", "members"),
    count(limits.trainers, "trainer", "trainers"),
    count(limits.staff, "staff sign-in", "staff sign-ins"),
    count(limits.branches, "branch", "branches"),
  ].join(", ");
}

export function CyclePicker({ catalog, value, onChange, disabled }: {
  catalog: FlexCatalog; value: BillingCycle; onChange: (c: BillingCycle) => void; disabled?: boolean;
}) {
  return (
    <div role="radiogroup" aria-label="How often you pay" className="grid grid-cols-2 gap-px border border-[var(--border-strong)] bg-[var(--border-strong)] sm:grid-cols-4">
      {catalog.cycles.map((c) => {
        const on = c.code === value;
        return (
          <button
            key={c.code}
            type="button"
            role="radio"
            aria-checked={on}
            disabled={disabled && !on}
            onClick={() => onChange(c.code)}
            className={cn(
              "flex min-h-12 flex-col items-center justify-center px-3 py-2 text-sm font-semibold transition-colors focus-visible:relative focus-visible:z-10 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)] disabled:cursor-not-allowed disabled:opacity-45",
              on ? "bg-[var(--primary)] text-[var(--primary-foreground)]" : "bg-[var(--surface)] text-[var(--text)] hover:bg-[var(--surface-hover)]",
            )}
          >
            {CYCLE_NAMES[c.code]}
            <span className={cn("text-xs font-normal", on ? "opacity-80" : "text-[var(--text-secondary)]")}>
              {c.discount_percent ? `Save ${c.discount_percent}%` : "No commitment"}
            </span>
          </button>
        );
      })}
    </div>
  );
}

function Price({ extra, cycle, qty }: { extra: FlexExtra; cycle: BillingCycle; qty: number }) {
  return (
    <span className="whitespace-nowrap text-sm font-semibold tabular-nums text-[var(--text)]">
      {perMonth(extra.prices[cycle] * Math.max(1, qty), cycle)}
      <span className="font-normal text-[var(--text-secondary)]">/month</span>
    </span>
  );
}

function Stepper({ extra, qty, onQty, disabled }: { extra: FlexExtra; qty: number; onQty: (n: number) => void; disabled?: boolean }) {
  const btn =
    "grid size-10 place-items-center text-[var(--text)] transition-colors hover:bg-[var(--surface-hover)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-inset focus-visible:ring-[var(--ring)] disabled:opacity-35 disabled:hover:bg-transparent";
  return (
    <div className="flex items-center border border-[var(--border-strong)]">
      <button type="button" className={btn} disabled={disabled || qty === 0} onClick={() => onQty(qty - 1)} aria-label={`Remove one: ${extra.name}`}>
        <Minus className="size-4" aria-hidden />
      </button>
      <span className="w-8 text-center text-sm font-semibold tabular-nums" aria-live="polite" aria-label={`${extra.name}: ${qty}`}>{qty}</span>
      <button type="button" className={btn} disabled={disabled || qty >= extra.max_qty} onClick={() => onQty(qty + 1)} aria-label={`Add one: ${extra.name}`}>
        <Plus className="size-4" aria-hidden />
      </button>
    </div>
  );
}

function ExtraCard({ extra, cycle, qty, onQty, disabled, note }: {
  extra: FlexExtra; cycle: BillingCycle; qty: number; onQty: (n: number) => void; disabled?: boolean; note?: string;
}) {
  const id = useId();
  const on = qty > 0;
  const text = (
    <>
      <span className="block text-[15px] font-semibold text-[var(--text)]">{extra.name}</span>
      <span className="mt-0.5 block text-sm text-[var(--text-secondary)]">{extra.about}</span>
      {note && <span className="mt-1 block text-xs font-medium text-[var(--link)]">{note}</span>}
    </>
  );
  const card = cn("flex h-full flex-col border bg-[var(--surface)]", on ? "border-[var(--text)] outline outline-1 outline-[var(--text)]" : "border-[var(--border)]");
  const picture = <FeaturePicture code={extra.code} className="border-b border-[var(--border)]" />;
  if (extra.max_qty > 1)
    return (
      <li className={card}>
        {picture}
        <div className="flex flex-1 flex-col justify-between gap-4 p-4">
          <div>{text}</div>
          <div className="flex min-h-11 items-center justify-between gap-4">
            <Price extra={extra} cycle={cycle} qty={qty} />
            <Stepper extra={extra} qty={qty} onQty={onQty} disabled={disabled} />
          </div>
        </div>
      </li>
    );
  return (
    <li className={card}>
      <label htmlFor={id} className="group flex flex-1 cursor-pointer flex-col">
        {picture}
        <span className="flex flex-1 flex-col justify-between gap-4 p-4 transition-colors group-hover:bg-[var(--surface-hover)]">
          <span>{text}</span>
          <span className="flex min-h-11 items-center justify-between gap-4">
            <Price extra={extra} cycle={cycle} qty={1} />
            <input
              id={id}
              type="checkbox"
              className="peer sr-only"
              checked={on}
              aria-label={extra.name}
              onChange={(e) => onQty(e.target.checked ? 1 : 0)}
            />
            <span
              aria-hidden
              className={cn(
                "flex h-11 items-center gap-2 border px-4 text-sm font-semibold peer-focus-visible:ring-2 peer-focus-visible:ring-[var(--ring)] peer-focus-visible:ring-offset-2",
                on ? "border-[var(--primary)] bg-[var(--primary)] text-[var(--primary-foreground)]" : "border-[var(--border-strong)] bg-[var(--surface)]",
              )}
            >
              {on ? <Check className="size-4" strokeWidth={3} /> : <Plus className="size-4" />}
              {on ? "Added" : "Add"}
            </span>
          </span>
        </span>
      </label>
    </li>
  );
}

/** Basic plan + extras to pick. Controlled; the page next to it shows the total and the button. */
export function PlanBuilder({ catalog, cycle, onCycle, cycleLocked, extras, onExtras, owned, total, children }: {
  catalog: FlexCatalog;
  cycle: BillingCycle;
  onCycle: (c: BillingCycle) => void;
  /** Mid-period changes keep the billing length already paid for. */
  cycleLocked?: boolean;
  extras: Extras;
  onExtras: (e: Extras) => void;
  /** Extras already paid for, to mark removals that wait for the renewal. */
  owned?: Extras;
  /** Running total, kept in view on phones, where the summary sits below the list. */
  total: string;
  /** The summary panel. Give it id="plan-total". */
  children: React.ReactNode;
}) {
  const byCode = new Map(catalog.addons.map((a) => [a.code, a]));
  return (
    <div className="grid items-start gap-8 lg:grid-cols-[minmax(0,1fr)_360px]">
      <div className="min-w-0 space-y-8">
        <section aria-label="Billing period">
          <CyclePicker catalog={catalog} value={cycle} onChange={onCycle} disabled={cycleLocked} />
          {cycleLocked && (
            <p className="mt-2 text-sm text-[var(--text-secondary)]">You can change how often you pay when you renew.</p>
          )}
        </section>

        <section aria-labelledby="basic-title" className="border border-[var(--border)] bg-[var(--surface)] p-5 sm:p-6">
          <div className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1">
            <h3 id="basic-title" className="text-lg font-semibold text-[var(--text)]">{catalog.base.name}, always included</h3>
            <span className="text-lg font-semibold tabular-nums">
              {perMonth(catalog.base.prices[cycle], cycle)}
              <span className="text-sm font-normal text-[var(--text-secondary)]">/month</span>
            </span>
          </div>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">{limitSentence(catalog.base.limits)}</p>
          <ul className="mt-4 grid gap-x-6 gap-y-2 text-sm sm:grid-cols-2">
            {BASIC_INCLUDES.map((line) => (
              <li key={line} className="flex items-start gap-2">
                <Check className="mt-0.5 size-4 shrink-0 text-[var(--link)]" aria-hidden /> {line}
              </li>
            ))}
          </ul>
        </section>

        {GROUPS.map((g) => (
          <section key={g.title} aria-label={g.title}>
            <h3 className="mb-3 text-lg font-semibold text-[var(--text)]">{g.title}</h3>
            <ul className="grid gap-4 sm:grid-cols-2">
              {g.codes.map((code) => {
                const extra = byCode.get(code);
                if (!extra) return null;
                const qty = extras[code] ?? 0;
                const had = owned?.[code] ?? 0;
                const replaced = code === "members_50" && !!extras.members_unlimited;
                return (
                  <ExtraCard
                    key={code}
                    extra={extra}
                    cycle={cycle}
                    qty={qty}
                    disabled={replaced}
                    note={
                      replaced ? "Covered by unlimited members."
                        : had > qty ? "Paid for. Stays on until you renew."
                          : undefined
                    }
                    onQty={(n) => onExtras(setExtra(extras, code, n))}
                  />
                );
              })}
            </ul>
          </section>
        ))}
        <a href="#plan-total" data-plan-bar className="sticky bottom-0 z-30 -mx-4 flex min-h-14 items-center justify-between gap-4 border-t border-[var(--border)] bg-[var(--primary)] px-4 text-[var(--primary-foreground)] sm:mx-0 lg:hidden">
          <span className="text-lg font-semibold tabular-nums" aria-live="polite">{total}</span>
          <span className="text-sm font-semibold underline underline-offset-4">Review plan</span>
        </a>
      </div>
      <div className="lg:sticky lg:top-24">{children}</div>
    </div>
  );
}

/** "150 members, 3 trainers..." for a choice, shown in summaries. */
export function ChoiceLimits({ catalog, extras }: { catalog: FlexCatalog; extras: Extras }) {
  return <p className="text-sm text-[var(--text-secondary)]">{limitSentence(limitsWith(catalog, extras))}</p>;
}
