"use client";

import Link from "next/link";
import { Fragment, useEffect, useMemo, useState, type ReactNode } from "react";
import {
  Activity, BarChart3, Bell, Calendar, Check, ChevronDown, ClipboardList, Clock, Dumbbell, Flag, HelpCircle,
  Home, Layers, Link2, Printer, QrCode, RotateCcw, Rocket, Salad, Search, Settings, Smartphone, Sparkles,
  Users, Wallet, X, type LucideIcon,
} from "lucide-react";
import { GUIDES, GUIDE_ORDER, type Guide, type GuideBlock, type GuideIcon, type GuideSection } from "@/lib/guides-data";

const ICONS: Record<GuideIcon, LucideIcon> = {
  rocket: Rocket, layers: Layers, users: Users, wallet: Wallet, dumbbell: Dumbbell, calendar: Calendar,
  chart: BarChart3, settings: Settings, smartphone: Smartphone, help: HelpCircle, qr: QrCode,
  clipboard: ClipboardList, salad: Salad, activity: Activity, home: Home, bell: Bell, sparkles: Sparkles,
  flag: Flag, clock: Clock,
};

const APP_URL = "https://my.repsi.app";
const rupees = new Intl.NumberFormat("en-IN", { style: "currency", currency: "INR", maximumFractionDigits: 0 });

/** Every searchable word in a section, lower-cased once. */
function sectionText(section: GuideSection): string {
  const parts: string[] = [section.title, section.summary];
  for (const b of section.blocks) {
    if (b.type === "text" || b.type === "tip" || b.type === "warn") parts.push(b.text);
    else if (b.type === "list") parts.push(...b.items);
    else if (b.type === "steps") b.items.forEach((s) => parts.push(s.title, s.body ?? ""));
    else if (b.type === "table") parts.push(...b.head, ...b.rows.flat());
    else if (b.type === "checklist") parts.push(b.title, ...b.items);
    else if (b.type === "faq") b.items.forEach((f) => parts.push(f.q, f.a));
    else if (b.type === "feeCalculator") parts.push("fee calculator section fee months plan price amount due");
  }
  return parts.join(" ").toLowerCase();
}

function highlight(text: string, query: string): ReactNode {
  const q = query.trim();
  if (q.length < 2) return text;
  const lower = text.toLowerCase();
  const needle = q.toLowerCase();
  const out: ReactNode[] = [];
  let from = 0;
  let at = lower.indexOf(needle);
  while (at !== -1) {
    if (at > from) out.push(text.slice(from, at));
    out.push(
      <mark key={at} className="rounded bg-[var(--primary-soft)] px-0.5 text-[var(--text)]">
        {text.slice(at, at + q.length)}
      </mark>,
    );
    from = at + q.length;
    at = lower.indexOf(needle, from);
  }
  if (from < text.length) out.push(text.slice(from));
  return out;
}

/** `**bold**` plus search highlighting; nothing else is parsed. */
function Rich({ text, query }: { text: string; query: string }) {
  return (
    <>
      {text.split(/(\*\*[^*]+\*\*)/g).map((part, i) =>
        part.startsWith("**") && part.endsWith("**") ? (
          <strong key={i} className="font-semibold text-[var(--text)]">
            {highlight(part.slice(2, -2), query)}
          </strong>
        ) : (
          <Fragment key={i}>{highlight(part, query)}</Fragment>
        ),
      )}
    </>
  );
}

function useChecklist(id: string, size: number) {
  const key = `repsi-guide:${id}`;
  const [done, setDone] = useState<boolean[]>(() => Array(size).fill(false));
  // Read after mount so the server render and the first client render match.
  useEffect(() => {
    try {
      const saved = JSON.parse(localStorage.getItem(key) ?? "null");
      if (Array.isArray(saved)) setDone(Array.from({ length: size }, (_, i) => saved[i] === true));
    } catch {
      /* private mode or bad JSON: start empty */
    }
  }, [key, size]);
  const update = (next: boolean[]) => {
    setDone(next);
    try {
      localStorage.setItem(key, JSON.stringify(next));
    } catch {
      /* not saved, still works for this visit */
    }
  };
  return {
    done,
    toggle: (i: number) => update(done.map((d, j) => (j === i ? !d : d))),
    reset: () => update(Array(size).fill(false)),
  };
}

function Checklist({ block, query }: { block: Extract<GuideBlock, { type: "checklist" }>; query: string }) {
  const { done, toggle, reset } = useChecklist(block.id, block.items.length);
  const count = done.filter(Boolean).length;
  const all = count === block.items.length;
  return (
    <div className="rounded-2xl border border-[var(--border)] bg-[var(--background-secondary)] p-4 sm:p-5">
      <div className="flex items-center justify-between gap-3">
        <p className="font-semibold text-[var(--text)]">{block.title}</p>
        <div className="flex items-center gap-2 text-sm text-[var(--text-muted)]">
          <span aria-live="polite">
            {count} of {block.items.length} done
          </span>
          {count > 0 && (
            <button
              type="button"
              onClick={reset}
              className="inline-flex items-center gap-1 rounded-md px-2 py-1 hover:bg-[var(--nav-hover-bg)] hover:text-[var(--text)]"
            >
              <RotateCcw className="h-3.5 w-3.5" aria-hidden /> Reset
            </button>
          )}
        </div>
      </div>
      <div className="mt-3 h-1.5 overflow-hidden rounded-full bg-[var(--border)]" aria-hidden>
        <div
          className="h-full rounded-full bg-[var(--primary)] transition-[width] duration-500"
          style={{ width: `${(count / block.items.length) * 100}%` }}
        />
      </div>
      <ul className="mt-4 space-y-2">
        {block.items.map((item, i) => (
          <li key={item}>
            <label className="flex cursor-pointer items-start gap-3 rounded-xl p-2 hover:bg-[var(--nav-hover-bg)]">
              <input
                type="checkbox"
                checked={done[i]}
                onChange={() => toggle(i)}
                className="peer sr-only"
              />
              <span
                className={`mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-md border-2 transition-colors peer-focus-visible:ring-2 peer-focus-visible:ring-[var(--primary)] peer-focus-visible:ring-offset-2 ${
                  done[i] ? "border-[var(--primary)] bg-[var(--primary)] text-[var(--primary-foreground)]" : "border-[var(--border-strong)]"
                }`}
                aria-hidden
              >
                {done[i] && <Check className="h-3.5 w-3.5" strokeWidth={3} />}
              </span>
              <span className={done[i] ? "text-[var(--text-muted)] line-through" : "text-[var(--text)]"}>
                <Rich text={item} query={query} />
              </span>
            </label>
          </li>
        ))}
      </ul>
      {all && (
        <p className="mt-3 rounded-xl bg-[var(--success-soft)] px-3 py-2 text-sm font-medium text-[var(--success)]">
          All done. Nice work.
        </p>
      )}
    </div>
  );
}

function FeeCalculator() {
  const [fee, setFee] = useState("500");
  const [planPrice, setPlanPrice] = useState("1000");
  const [months, setMonths] = useState(3);
  const [noFee, setNoFee] = useState(false);
  const monthly = Number(fee);
  const hasFee = fee.trim() !== "" && Number.isFinite(monthly) && monthly >= 0;
  const due = noFee ? 0 : hasFee ? monthly * months : Math.max(0, Number(planPrice) || 0);
  const how = noFee
    ? "No fee section: never billed or reminded"
    : hasFee
      ? `${rupees.format(monthly)} a month × ${months} month${months > 1 ? "s" : ""}`
      : "No section fee, so the plan price is used";
  const field =
    "mt-1 w-full rounded-xl border border-[var(--border)] bg-[var(--background)] px-3 py-2 text-[var(--text)] outline-none focus:border-[var(--primary)] focus:ring-2 focus:ring-[var(--primary-soft)] disabled:opacity-50";
  return (
    <div className="rounded-2xl border border-[var(--border)] bg-[var(--background-secondary)] p-4 sm:p-5">
      <p className="font-semibold text-[var(--text)]">Try it: what will a member owe?</p>
      <div className="mt-4 grid gap-4 sm:grid-cols-2">
        <label className="text-sm text-[var(--text-muted)]">
          Section monthly fee (₹, leave empty for none)
          <input
            inputMode="numeric"
            value={fee}
            disabled={noFee}
            onChange={(e) => setFee(e.target.value.replace(/[^\d.]/g, ""))}
            className={field}
          />
        </label>
        <label className="text-sm text-[var(--text-muted)]">
          Plan price (₹)
          <input
            inputMode="numeric"
            value={planPrice}
            disabled={noFee || hasFee}
            onChange={(e) => setPlanPrice(e.target.value.replace(/[^\d.]/g, ""))}
            className={field}
          />
        </label>
      </div>
      <div className="mt-4 flex flex-wrap items-center gap-2">
        <span className="text-sm text-[var(--text-muted)]">Plan length</span>
        {[1, 3, 6, 12].map((m) => (
          <button
            key={m}
            type="button"
            onClick={() => setMonths(m)}
            aria-pressed={months === m}
            className={`rounded-lg border px-3 py-1 text-sm transition-colors ${
              months === m
                ? "border-[var(--primary)] bg-[var(--primary)] text-[var(--primary-foreground)]"
                : "border-[var(--border)] text-[var(--text)] hover:border-[var(--primary)]"
            }`}
          >
            {m} {m === 1 ? "month" : "months"}
          </button>
        ))}
        <label className="ml-auto inline-flex cursor-pointer items-center gap-2 text-sm text-[var(--text)]">
          <input type="checkbox" checked={noFee} onChange={(e) => setNoFee(e.target.checked)} className="accent-[var(--primary)]" />
          No fee section
        </label>
      </div>
      <div className="mt-4 flex flex-wrap items-baseline justify-between gap-2 rounded-xl bg-[var(--background)] px-4 py-3">
        <span className="text-sm text-[var(--text-muted)]">{how}</span>
        <span className="text-2xl font-black text-[var(--text)]" aria-live="polite">
          {rupees.format(due)}
        </span>
      </div>
    </div>
  );
}

function Block({ block, query }: { block: GuideBlock; query: string }) {
  switch (block.type) {
    case "text":
      return (
        <p className="leading-relaxed text-[var(--text-secondary)]">
          <Rich text={block.text} query={query} />
        </p>
      );
    case "list":
      return (
        <ul className="space-y-2.5">
          {block.items.map((item) => (
            <li key={item} className="flex gap-3 leading-relaxed text-[var(--text-secondary)]">
              <span className="mt-2.5 h-1.5 w-1.5 shrink-0 rounded-full bg-[var(--primary)]" aria-hidden />
              <span>
                <Rich text={item} query={query} />
              </span>
            </li>
          ))}
        </ul>
      );
    case "steps":
      return (
        <ol className="relative space-y-5">
          {block.items.map((step, i) => (
            <li key={step.title} className="relative flex gap-4">
              {i < block.items.length - 1 && (
                <span className="absolute left-4 top-9 bottom-[-1.25rem] w-px bg-[var(--border)]" aria-hidden />
              )}
              <span className="relative z-10 flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-[var(--primary-soft)] text-sm font-bold text-[var(--primary)]">
                {i + 1}
              </span>
              <div className="pt-1">
                <p className="font-semibold text-[var(--text)]">
                  <Rich text={step.title} query={query} />
                </p>
                {step.body && (
                  <p className="mt-1 leading-relaxed text-[var(--text-secondary)]">
                    <Rich text={step.body} query={query} />
                  </p>
                )}
              </div>
            </li>
          ))}
        </ol>
      );
    case "table":
      return (
        <div className="overflow-x-auto rounded-2xl border border-[var(--border)]">
          <table className="w-full min-w-[520px] text-left text-sm">
            <thead className="bg-[var(--background-secondary)] text-[var(--text)]">
              <tr>
                {block.head.map((h) => (
                  <th key={h} scope="col" className="px-4 py-3 font-semibold">
                    {h}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {block.rows.map((row) => (
                <tr key={row.join("|")} className="border-t border-[var(--border)] align-top">
                  {row.map((cell, i) => (
                    <td key={i} className={`px-4 py-3 ${i === 0 ? "font-medium text-[var(--text)]" : "text-[var(--text-secondary)]"}`}>
                      <Rich text={cell} query={query} />
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      );
    case "tip":
    case "warn":
      return (
        <div
          className={`rounded-2xl px-4 py-3 text-sm leading-relaxed ${
            block.type === "tip"
              ? "bg-[var(--info-soft)] text-[var(--info-foreground)]"
              : "bg-[var(--warning-soft)] text-[var(--warning-foreground)]"
          }`}
        >
          <span className="font-semibold">{block.type === "tip" ? "Tip: " : "Good to know: "}</span>
          <Rich text={block.text} query={query} />
        </div>
      );
    case "checklist":
      return <Checklist block={block} query={query} />;
    case "faq":
      return (
        <div className="divide-y divide-[var(--border)] rounded-2xl border border-[var(--border)]">
          {block.items.map((f) => (
            <details key={f.q} className="group px-4" open={query.trim().length >= 2 ? true : undefined}>
              <summary className="flex cursor-pointer list-none items-center justify-between gap-3 py-3 font-medium text-[var(--text)] [&::-webkit-details-marker]:hidden">
                <span>
                  <Rich text={f.q} query={query} />
                </span>
                <ChevronDown className="h-4 w-4 shrink-0 text-[var(--text-muted)] transition-transform group-open:rotate-180" aria-hidden />
              </summary>
              <p className="pb-4 leading-relaxed text-[var(--text-secondary)]">
                <Rich text={f.a} query={query} />
              </p>
            </details>
          ))}
        </div>
      );
    case "feeCalculator":
      return <FeeCalculator />;
  }
}

function CopyLink({ id }: { id: string }) {
  const [copied, setCopied] = useState(false);
  return (
    <button
      type="button"
      onClick={async () => {
        const url = `${window.location.origin}${window.location.pathname}#${id}`;
        try {
          await navigator.clipboard.writeText(url);
          setCopied(true);
          setTimeout(() => setCopied(false), 1500);
        } catch {
          window.location.hash = id;
        }
      }}
      className="inline-flex items-center gap-1 rounded-lg px-2 py-1 text-xs text-[var(--text-muted)] hover:bg-[var(--nav-hover-bg)] hover:text-[var(--text)] print:hidden"
      aria-label="Copy link to this section"
    >
      {copied ? <Check className="h-3.5 w-3.5" aria-hidden /> : <Link2 className="h-3.5 w-3.5" aria-hidden />}
      {copied ? "Copied" : "Link"}
    </button>
  );
}

export function RoleGuide({ guide }: { guide: Guide }) {
  const [query, setQuery] = useState("");
  const [active, setActive] = useState(guide.sections[0]?.id ?? "");
  const [progress, setProgress] = useState(0);

  const index = useMemo(() => guide.sections.map((s) => ({ id: s.id, text: sectionText(s) })), [guide]);
  const words = query.trim().toLowerCase().split(/\s+/).filter((w) => w.length > 1);
  const visible = new Set(
    words.length === 0 ? index.map((s) => s.id) : index.filter((s) => words.every((w) => s.text.includes(w))).map((s) => s.id),
  );
  const shown = guide.sections.filter((s) => visible.has(s.id));
  const shownKey = shown.map((s) => s.id).join(",");

  // Highlight the section being read in the contents list.
  useEffect(() => {
    const els = shownKey.split(",").map((id) => document.getElementById(id)).filter((el): el is HTMLElement => !!el);
    if (els.length === 0) return;
    const observer = new IntersectionObserver(
      (entries) => {
        const hit = entries.filter((e) => e.isIntersecting).sort((a, b) => a.boundingClientRect.top - b.boundingClientRect.top)[0];
        if (hit) setActive(hit.target.id);
      },
      { rootMargin: "-20% 0px -65% 0px" },
    );
    els.forEach((el) => observer.observe(el));
    return () => observer.disconnect();
  }, [shownKey]);

  // Reading progress along the top.
  useEffect(() => {
    const onScroll = () => {
      const max = document.documentElement.scrollHeight - window.innerHeight;
      setProgress(max > 0 ? Math.min(1, window.scrollY / max) : 0);
    };
    onScroll();
    window.addEventListener("scroll", onScroll, { passive: true });
    window.addEventListener("resize", onScroll);
    return () => {
      window.removeEventListener("scroll", onScroll);
      window.removeEventListener("resize", onScroll);
    };
  }, []);

  const others = GUIDE_ORDER.filter((r) => r !== guide.role).map((r) => GUIDES[r]);

  return (
    <div className="relative">
      <div className="fixed inset-x-0 top-0 z-50 h-1 print:hidden" aria-hidden>
        <div className="h-full bg-[var(--primary)] transition-[width] duration-150" style={{ width: `${progress * 100}%` }} />
      </div>

      {/* Hero */}
      <header className="relative overflow-hidden border-b border-[var(--border)] px-4 pb-10 pt-10 sm:px-8 sm:pt-16 lg:px-12">
        <div className="pointer-events-none absolute -top-40 left-1/2 -z-10 h-[480px] w-[480px] -translate-x-1/2 rounded-full bg-[var(--primary-soft)]/70 blur-[100px]" />
        <div className="mx-auto max-w-6xl">
          <nav aria-label="Choose a guide" className="flex flex-wrap gap-2 print:hidden">
            {GUIDE_ORDER.map((r) => {
              const g = GUIDES[r];
              const current = r === guide.role;
              return (
                <Link
                  key={r}
                  href={g.path}
                  aria-current={current ? "page" : undefined}
                  className={`rounded-lg border px-4 py-1.5 text-sm font-medium transition-colors ${
                    current
                      ? "border-[var(--primary)] bg-[var(--primary)] text-[var(--primary-foreground)]"
                      : "border-[var(--border)] bg-[var(--background)] text-[var(--text)] hover:border-[var(--primary)]"
                  }`}
                >
                  {g.label}
                </Link>
              );
            })}
          </nav>
          <p className="mt-8 text-sm font-semibold uppercase tracking-wider text-[var(--primary)]">REPSI guide for {guide.label.toLowerCase()}</p>
          <h1 className="mt-2 max-w-3xl text-4xl font-black tracking-tight text-[var(--text)] sm:text-5xl">{guide.title}</h1>
          <p className="mt-4 max-w-2xl text-lg leading-relaxed text-[var(--text-muted)]">{guide.intro}</p>
          <p className="mt-3 text-sm text-[var(--text-muted)]">
            {guide.sections.length} sections · about {guide.minutes} minutes
          </p>
          <div className="mt-6 flex flex-col gap-3 sm:flex-row sm:items-center print:hidden">
            <div className="relative w-full sm:max-w-md">
              <Search className="pointer-events-none absolute left-3.5 top-1/2 h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]" aria-hidden />
              <input
                type="search"
                value={query}
                onChange={(e) => setQuery(e.target.value)}
                placeholder="Search this guide, e.g. fees, QR, reminders"
                aria-label="Search this guide"
                className="w-full rounded-xl border border-[var(--border)] bg-[var(--background)] py-3 pl-10 pr-10 [&::-webkit-search-cancel-button]:appearance-none text-[var(--text)] outline-none focus:border-[var(--primary)] focus:ring-2 focus:ring-[var(--primary-soft)]"
              />
              {query && (
                <button
                  type="button"
                  onClick={() => setQuery("")}
                  aria-label="Clear search"
                  className="absolute right-2 top-1/2 -translate-y-1/2 rounded-md p-1.5 text-[var(--text-muted)] hover:text-[var(--text)]"
                >
                  <X className="h-4 w-4" />
                </button>
              )}
            </div>
            <a
              href={APP_URL}
              className="inline-flex items-center justify-center gap-2 rounded-xl bg-[var(--primary)] px-5 py-3 font-semibold text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)]"
            >
              <Smartphone className="h-4 w-4" aria-hidden /> Open REPSI
            </a>
            <button
              type="button"
              onClick={() => window.print()}
              className="inline-flex items-center justify-center gap-2 rounded-xl border border-[var(--border)] px-5 py-3 font-semibold text-[var(--text)] hover:bg-[var(--nav-hover-bg)]"
            >
              <Printer className="h-4 w-4" aria-hidden /> Print or save PDF
            </button>
          </div>
          {words.length > 0 && (
            <p className="mt-3 text-sm text-[var(--text-muted)]" aria-live="polite">
              {shown.length === 0 ? "No sections match." : `${shown.length} of ${guide.sections.length} sections match.`}
            </p>
          )}
        </div>
      </header>

      {/* Contents on phones: a sticky chip row under the site bar. */}
      <nav
        aria-label="Sections"
        className="sticky top-[64px] z-30 -mt-px flex gap-2 overflow-x-auto [scrollbar-width:none] [&::-webkit-scrollbar]:hidden border-b border-[var(--border)] bg-[var(--background)]/95 px-4 py-2 backdrop-blur md:top-0 lg:hidden print:hidden"
      >
        {shown.map((s) => (
          <a
            key={s.id}
            href={`#${s.id}`}
            className={`shrink-0 rounded-lg px-3 py-1.5 text-sm ${
              active === s.id ? "bg-[var(--primary-soft)] font-semibold text-[var(--primary)]" : "text-[var(--text-muted)]"
            }`}
          >
            {s.title}
          </a>
        ))}
      </nav>

      <div className="mx-auto grid max-w-6xl gap-10 px-4 py-10 sm:px-8 lg:grid-cols-[220px_1fr] lg:px-12">
        <aside className="hidden lg:block print:hidden">
          <nav aria-label="Sections" className="sticky top-8">
            <p className="mb-3 text-xs font-semibold uppercase tracking-wider text-[var(--text-muted)]">On this page</p>
            <ul className="space-y-1 border-l border-[var(--border)]">
              {guide.sections.map((s) => {
                const Icon = ICONS[s.icon];
                const on = visible.has(s.id);
                return (
                  <li key={s.id}>
                    <a
                      href={`#${s.id}`}
                      aria-current={active === s.id ? "true" : undefined}
                      className={`-ml-px flex items-center gap-2 border-l-2 py-1.5 pl-3 text-sm transition-colors ${
                        active === s.id
                          ? "border-[var(--primary)] font-semibold text-[var(--text)]"
                          : "border-transparent text-[var(--text-muted)] hover:text-[var(--text)]"
                      } ${on ? "" : "pointer-events-none opacity-35"}`}
                    >
                      <Icon className="h-4 w-4 shrink-0" aria-hidden />
                      {s.title}
                    </a>
                  </li>
                );
              })}
            </ul>
          </nav>
        </aside>

        <main className="min-w-0 space-y-8">
          {shown.length === 0 && (
            <div className="rounded-2xl border border-dashed border-[var(--border-strong)] p-8 text-center">
              <p className="font-semibold text-[var(--text)]">Nothing here matches “{query}”.</p>
              <p className="mt-1 text-[var(--text-muted)]">Try a shorter word, or another guide:</p>
              <div className="mt-4 flex justify-center gap-2">
                {others.map((g) => (
                  <Link key={g.role} href={g.path} className="rounded-lg border border-[var(--border)] px-4 py-1.5 text-sm hover:border-[var(--primary)]">
                    {g.label}
                  </Link>
                ))}
              </div>
            </div>
          )}
          {shown.map((s) => {
            const Icon = ICONS[s.icon];
            return (
              <section
                key={s.id}
                id={s.id}
                aria-labelledby={`${s.id}-title`}
                className="scroll-mt-28 rounded-3xl border border-[var(--border)] bg-[var(--background)] p-5 shadow-sm sm:p-7 lg:scroll-mt-8 print:break-inside-avoid print:shadow-none"
              >
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <div className="flex items-center gap-3">
                    <span className="flex h-10 w-10 items-center justify-center rounded-xl bg-[var(--primary-soft)] text-[var(--primary)]">
                      <Icon className="h-5 w-5" aria-hidden />
                    </span>
                    <h2 id={`${s.id}-title`} className="text-xl font-bold text-[var(--text)] sm:text-2xl">
                      {highlight(s.title, query)}
                    </h2>
                  </div>
                  <div className="flex items-center gap-1.5">
                    {s.where?.map((w) => (
                      <span key={w} className="rounded-lg bg-[var(--background-secondary)] px-2.5 py-1 text-xs font-medium text-[var(--text-muted)]">
                        {w}
                      </span>
                    ))}
                    <CopyLink id={s.id} />
                  </div>
                </div>
                <p className="mt-3 text-[var(--text-muted)]">{highlight(s.summary, query)}</p>
                <div className="mt-5 space-y-5">
                  {s.blocks.map((b, i) => (
                    <Block key={i} block={b} query={query} />
                  ))}
                </div>
              </section>
            );
          })}

          <section className="rounded-3xl bg-[var(--background-secondary)] p-6 sm:p-8 print:hidden">
            <h2 className="text-xl font-bold text-[var(--text)]">More guides</h2>
            <div className="mt-4 grid gap-3 sm:grid-cols-2">
              {others.map((g) => (
                <Link
                  key={g.role}
                  href={g.path}
                  className="group rounded-2xl border border-[var(--border)] bg-[var(--background)] p-5 transition-colors hover:border-[var(--primary)]"
                >
                  <p className="text-sm font-semibold text-[var(--primary)]">For {g.label.toLowerCase()}</p>
                  <p className="mt-1 font-bold text-[var(--text)]">{g.title}</p>
                  <p className="mt-1 text-sm text-[var(--text-muted)]">{g.sections.length} sections · about {g.minutes} minutes</p>
                </Link>
              ))}
            </div>
            <p className="mt-6 text-sm text-[var(--text-muted)]">
              Still stuck? Message us on{" "}
              <a href="https://wa.me/918667783321" className="font-medium text-[var(--link)] underline-offset-2 hover:underline">
                WhatsApp
              </a>{" "}
              or write to{" "}
              <a href="mailto:contact@repsi.app" className="font-medium text-[var(--link)] underline-offset-2 hover:underline">
                contact@repsi.app
              </a>
              .
            </p>
          </section>
        </main>
      </div>
    </div>
  );
}
