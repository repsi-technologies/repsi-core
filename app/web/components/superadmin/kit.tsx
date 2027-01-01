"use client";

/**
 * Shared building blocks for the super admin pages: toasts, dialogs, tables, filters, charts and
 * loading / empty / error states. Pages stay short and consistent by composing these.
 */
import React, { createContext, useCallback, useContext, useEffect, useId, useMemo, useRef, useState } from "react";
import { AlertTriangle, CheckCircle2, ChevronLeft, ChevronRight, Inbox, Loader2, RefreshCw, X } from "lucide-react";
import { Area, AreaChart, Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { Button } from "@/components/ui/button";
import { Skeleton } from "@/components/ui/skeleton";
import { cn } from "@/lib/utils";
import type { AdminMe } from "@/lib/superadmin-api";

// ─── Formatting ──────────────────────────────────────────────────────────

export const fmtNum = (n: number | null | undefined) => (n === null || n === undefined ? "–" : new Intl.NumberFormat("en-IN").format(n));
export const fmtMoney = (n: number | null | undefined, currency = "INR") =>
  n === null || n === undefined ? "–" : new Intl.NumberFormat("en-IN", { style: "currency", currency, maximumFractionDigits: 0 }).format(n);
/** Small sums, where the paise matter. */
export const fmtPaise = (n: number | null | undefined) =>
  n === null || n === undefined ? "–" : new Intl.NumberFormat("en-IN", { style: "currency", currency: "INR", maximumFractionDigits: 2, minimumFractionDigits: Number.isInteger(n) ? 0 : 2 }).format(n);
/** API timestamps are UTC without a zone suffix; make that explicit before formatting. */
export function toDate(v?: string | null): Date | null {
  if (!v) return null;
  return new Date(/[zZ]|[+-]\d\d:?\d\d$/.test(v) ? v : `${v}Z`);
}
export const fmtDate = (v?: string | null) => {
  const d = toDate(v);
  return d ? d.toLocaleDateString("en-IN", { day: "numeric", month: "short", year: "numeric" }) : "–";
};
export const fmtDateTime = (v?: string | null) => {
  const d = toDate(v);
  return d ? d.toLocaleString("en-IN", { day: "numeric", month: "short", year: "numeric", hour: "2-digit", minute: "2-digit" }) : "–";
};
export function timeAgo(v?: string | null): string {
  const d = toDate(v);
  if (!d) return "Never";
  const s = Math.max(0, (Date.now() - d.getTime()) / 1000);
  if (s < 60) return "Just now";
  if (s < 3600) return `${Math.floor(s / 60)} min ago`;
  if (s < 86400) return `${Math.floor(s / 3600)} h ago`;
  if (s < 86400 * 30) return `${Math.floor(s / 86400)} d ago`;
  return fmtDate(v);
}
export const initials = (name?: string) => (name || "?").split(/\s+/).slice(0, 2).map((p) => p[0]?.toUpperCase()).join("") || "?";

// ─── Permissions ─────────────────────────────────────────────────────────

const AdminCtx = createContext<{ me: AdminMe | null; can: (p: string) => boolean }>({ me: null, can: () => false });
export const AdminProvider = ({ me, children }: { me: AdminMe | null; children: React.ReactNode }) => {
  const value = useMemo(() => ({ me, can: (p: string) => !!me && (me.is_root || me.permissions.includes(p)) }), [me]);
  return <AdminCtx.Provider value={value}>{children}</AdminCtx.Provider>;
};
export const useAdmin = () => useContext(AdminCtx);

// ─── Toasts ──────────────────────────────────────────────────────────────

type Toast = { id: number; tone: "success" | "error" | "info"; text: string };
const ToastCtx = createContext<{ success: (t: string) => void; error: (t: string) => void; info: (t: string) => void }>({
  success: () => {},
  error: () => {},
  info: () => {},
});
export const useToast = () => useContext(ToastCtx);

export function ToastProvider({ children }: { children: React.ReactNode }) {
  const [items, setItems] = useState<Toast[]>([]);
  const seq = useRef(0);
  const push = useCallback((tone: Toast["tone"], text: string) => {
    const id = ++seq.current;
    setItems((s) => [...s.slice(-3), { id, tone, text }]);
    setTimeout(() => setItems((s) => s.filter((t) => t.id !== id)), tone === "error" ? 7000 : 4000);
  }, []);
  const api = useMemo(() => ({ success: (t: string) => push("success", t), error: (t: string) => push("error", t), info: (t: string) => push("info", t) }), [push]);
  return (
    <ToastCtx.Provider value={api}>
      {children}
      <div className="fixed bottom-20 md:bottom-6 right-4 z-[80] flex w-[min(92vw,380px)] flex-col gap-2" role="status" aria-live="polite">
        {items.map((t) => (
          <div
            key={t.id}
            className={cn(
              "flex items-start gap-2.5 rounded-lg border bg-[var(--surface)] p-3 text-sm shadow-lg",
              t.tone === "success" && "border-[var(--success)]",
              t.tone === "error" && "border-[var(--error)]",
              t.tone === "info" && "border-[var(--border-strong)]",
            )}
          >
            {t.tone === "success" ? <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0 text-[var(--success)]" /> : t.tone === "error" ? <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-[var(--error)]" /> : null}
            <span className="flex-1 text-[var(--text)]">{t.text}</span>
            <button aria-label="Dismiss" className="text-[var(--text-muted)] hover:text-[var(--text)]" onClick={() => setItems((s) => s.filter((x) => x.id !== t.id))}>
              <X className="h-3.5 w-3.5" />
            </button>
          </div>
        ))}
      </div>
    </ToastCtx.Provider>
  );
}

// ─── Async data ──────────────────────────────────────────────────────────

export function useAsync<T>(fn: () => Promise<T>, deps: React.DependencyList) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const run = useRef(0);
  const fnRef = useRef(fn);
  useEffect(() => {
    fnRef.current = fn;
  });
  const reload = useCallback(async () => {
    const id = ++run.current;
    setLoading(true);
    setError(null);
    try {
      const d = await fnRef.current();
      if (id === run.current) setData(d);
    } catch (e) {
      if (id === run.current) setError(e instanceof Error ? e.message : "Something went wrong");
    } finally {
      if (id === run.current) setLoading(false);
    }
  }, []);
  const key = JSON.stringify(deps);
  useEffect(() => {
    void reload();
  }, [key, reload]);
  return { data, setData, error, loading, reload };
}

export function useDebounced<T>(value: T, ms = 300): T {
  const [v, setV] = useState(value);
  useEffect(() => {
    const t = setTimeout(() => setV(value), ms);
    return () => clearTimeout(t);
  }, [value, ms]);
  return v;
}

// ─── Layout pieces ───────────────────────────────────────────────────────

export function PageHeader({ title, description, actions }: { title: string; description?: string; actions?: React.ReactNode }) {
  return (
    <div className="mb-6 flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
      <div>
        <h1 className="text-2xl font-semibold text-[var(--text)]">{title}</h1>
        {description && <p className="mt-1 max-w-2xl text-sm text-[var(--text-secondary)]">{description}</p>}
      </div>
      {actions && <div className="flex flex-wrap items-center gap-2">{actions}</div>}
    </div>
  );
}

export const Card = ({ className, children, title, actions }: { className?: string; children: React.ReactNode; title?: string; actions?: React.ReactNode }) => (
  <section className={cn("rounded-lg border border-[var(--border)] bg-[var(--surface)] p-4 sm:p-5", className)}>
    {(title || actions) && (
      <div className="mb-3 flex items-center justify-between gap-2">
        {title && <h2 className="text-sm font-semibold text-[var(--text)]">{title}</h2>}
        {actions}
      </div>
    )}
    {children}
  </section>
);

export function StatCard({ label, value, hint, icon, loading }: { label: string; value: React.ReactNode; hint?: string; icon?: React.ReactNode; loading?: boolean }) {
  return (
    <div className="rounded-lg border border-[var(--border)] bg-[var(--surface)] p-4">
      <div className="flex items-center justify-between text-xs font-medium text-[var(--text-secondary)]">
        <span>{label}</span>
        {icon && <span className="text-[var(--text-muted)]">{icon}</span>}
      </div>
      {loading ? <Skeleton className="mt-2 h-7 w-20" /> : <div className="mt-1 text-2xl font-semibold tabular-nums text-[var(--text)]">{value}</div>}
      {hint && !loading && <div className="mt-0.5 text-xs text-[var(--text-muted)]">{hint}</div>}
    </div>
  );
}

const TONES = {
  neutral: "bg-[var(--surface-secondary)] text-[var(--text-secondary)]",
  success: "bg-[var(--success-soft)] text-[var(--success)]",
  warning: "bg-[var(--warning-soft)] text-[var(--warning)]",
  error: "bg-[var(--error-soft)] text-[var(--error)]",
  info: "bg-[var(--info-soft)] text-[var(--info)]",
  primary: "bg-[var(--primary-soft)] text-[var(--primary-dark)]",
} as const;
export type Tone = keyof typeof TONES;
export const Badge = ({ tone = "neutral", children }: { tone?: Tone; children: React.ReactNode }) => (
  <span className={cn("inline-flex items-center rounded-lg px-2 py-0.5 text-xs font-medium", TONES[tone])}>{children}</span>
);
export function statusTone(s?: string | null): Tone {
  const v = (s || "").toLowerCase();
  if (["active", "sent", "success", "approved", "completed", "resolved", "healthy", "ok", "operational", "configured", "paid", "verified"].includes(v)) return "success";
  if (["pending", "trialing", "trial", "scheduled", "sending", "queued", "in_progress", "open", "grace_period", "waiting_on_customer", "draft", "medium", "normal", "warning"].includes(v)) return "warning";
  if (["failed", "bounced", "blocked", "rejected", "expired", "cancelled", "canceled", "deleted", "suspended", "denied", "high", "urgent", "down", "alert", "completed_with_errors"].includes(v)) return "error";
  if (v.startsWith("skipped")) return "info";
  return "neutral";
}
export const StatusBadge = ({ status }: { status?: string | null }) => <Badge tone={statusTone(status)}>{(status || "unknown").replace(/_/g, " ")}</Badge>;

export const Spinner = ({ className }: { className?: string }) => <Loader2 className={cn("h-4 w-4 animate-spin", className)} />;

export function ErrorBlock({ message, onRetry }: { message: string; onRetry?: () => void }) {
  return (
    <div role="alert" className="flex flex-col items-center gap-3 rounded-lg border border-[var(--error)] bg-[var(--error-soft)] p-6 text-center">
      <AlertTriangle className="h-6 w-6 text-[var(--error)]" />
      <p className="max-w-md text-sm text-[var(--error)]">{message}</p>
      {onRetry && (
        <Button size="sm" variant="secondary" onClick={onRetry}>
          <RefreshCw className="h-3.5 w-3.5" /> Try again
        </Button>
      )}
    </div>
  );
}

export const EmptyBlock = ({ title, description, action }: { title: string; description?: string; action?: React.ReactNode }) => (
  <div className="flex flex-col items-center gap-2 rounded-lg border border-dashed border-[var(--border-strong)] p-10 text-center">
    <Inbox className="h-7 w-7 text-[var(--text-muted)]" />
    <p className="text-sm font-medium text-[var(--text)]">{title}</p>
    {description && <p className="max-w-sm text-xs text-[var(--text-secondary)]">{description}</p>}
    {action}
  </div>
);

export const SkeletonRows = ({ rows = 6 }: { rows?: number }) => (
  <div className="space-y-2" aria-busy="true" aria-label="Loading">
    {Array.from({ length: rows }).map((_, i) => (
      <Skeleton key={i} className="h-11 w-full" />
    ))}
  </div>
);

// ─── Table & pager ───────────────────────────────────────────────────────

export type Column<T> = { key: string; header: string; render?: (row: T) => React.ReactNode; className?: string; hideBelow?: "sm" | "md" | "lg" };
const HIDE = { sm: "hidden sm:table-cell", md: "hidden md:table-cell", lg: "hidden lg:table-cell" };

export function DataTable<T extends object>({
  columns, rows, loading, error, onRetry, empty, onRowClick, selectable, selected, onSelect, rowKey,
}: {
  columns: Column<T>[]; rows: T[] | null; loading?: boolean; error?: string | null; onRetry?: () => void;
  empty?: { title: string; description?: string }; onRowClick?: (row: T) => void;
  selectable?: boolean; selected?: Set<string>; onSelect?: (ids: Set<string>) => void; rowKey?: (row: T, i: number) => string;
}) {
  if (error) return <ErrorBlock message={error} onRetry={onRetry} />;
  if (loading && !rows?.length) return <SkeletonRows />;
  if (!rows?.length) return <EmptyBlock title={empty?.title || "Nothing here yet"} description={empty?.description} />;
  const rid = (r: T) => (r as { id?: string }).id;
  const ids = rows.map(rid).filter(Boolean) as string[];
  const allOn = selectable && ids.length > 0 && ids.every((i) => selected?.has(i));
  return (
    <div className={cn("overflow-x-auto rounded-lg border border-[var(--border)] bg-[var(--surface)]", loading && "opacity-60 transition-opacity")}>
      <table className="w-full min-w-[560px] text-left text-[13px]">
        <thead className="border-b border-[var(--border)] bg-[var(--surface-secondary)] text-xs font-medium text-[var(--text-secondary)]">
          <tr>
            {selectable && (
              <th className="w-10 px-3 py-2.5">
                <input type="checkbox" aria-label="Select all rows" checked={!!allOn} onChange={(e) => onSelect?.(e.target.checked ? new Set([...(selected || []), ...ids]) : new Set([...(selected || [])].filter((i) => !ids.includes(i))))} />
              </th>
            )}
            {columns.map((c) => (
              <th key={c.key} className={cn("px-3 py-2.5 font-medium", c.hideBelow && HIDE[c.hideBelow], c.className)}>{c.header}</th>
            ))}
          </tr>
        </thead>
        <tbody className="divide-y divide-[var(--border)]">
          {rows.map((row, i) => (
            <tr
              key={rowKey ? rowKey(row, i) : rid(row) ?? i}
              className={cn("hover:bg-[var(--surface-secondary)]", onRowClick && "cursor-pointer")}
              onClick={onRowClick ? () => onRowClick(row) : undefined}
            >
              {selectable && (
                <td className="px-3 py-2.5" onClick={(e) => e.stopPropagation()}>
                  <input
                    type="checkbox"
                    aria-label="Select row"
                    checked={!!(rid(row) && selected?.has(rid(row)!))}
                    onChange={(e) => {
                      const next = new Set(selected);
                      const id = rid(row);
                      if (id) { if (e.target.checked) next.add(id); else next.delete(id); }
                      onSelect?.(next);
                    }}
                  />
                </td>
              )}
              {columns.map((c) => (
                <td key={c.key} className={cn("px-3 py-2.5 align-middle text-[var(--text)]", c.hideBelow && HIDE[c.hideBelow], c.className)}>
                  {c.render ? c.render(row) : String((row as Record<string, unknown>)[c.key] ?? "–")}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

export function Pager({ total, limit, offset, onChange }: { total: number | null; limit: number; offset: number; onChange: (offset: number) => void }) {
  if (total === null || total <= limit) return total === null ? null : <p className="mt-2 text-xs text-[var(--text-muted)]">{fmtNum(total)} result{total === 1 ? "" : "s"}</p>;
  const page = Math.floor(offset / limit) + 1;
  const pages = Math.ceil(total / limit);
  return (
    <div className="mt-3 flex items-center justify-between text-xs text-[var(--text-secondary)]">
      <span>{fmtNum(offset + 1)}–{fmtNum(Math.min(offset + limit, total))} of {fmtNum(total)}</span>
      <div className="flex items-center gap-1">
        <Button size="icon-sm" variant="outline" aria-label="Previous page" disabled={page <= 1} onClick={() => onChange(Math.max(0, offset - limit))}><ChevronLeft /></Button>
        <span className="px-2 tabular-nums">{page} / {pages}</span>
        <Button size="icon-sm" variant="outline" aria-label="Next page" disabled={page >= pages} onClick={() => onChange(offset + limit)}><ChevronRight /></Button>
      </div>
    </div>
  );
}

export function Tabs<T extends string>({ tabs, value, onChange }: { tabs: { id: T; label: string; badge?: number | string }[]; value: T; onChange: (t: T) => void }) {
  return (
    <div role="tablist" className="mb-4 flex gap-1 overflow-x-auto border-b border-[var(--border)]">
      {tabs.map((t) => (
        <button
          key={t.id}
          role="tab"
          aria-selected={value === t.id}
          onClick={() => onChange(t.id)}
          className={cn("whitespace-nowrap border-b-2 px-3 py-2 text-sm font-medium transition-colors", value === t.id ? "border-[var(--primary)] text-[var(--text)]" : "border-transparent text-[var(--text-secondary)] hover:text-[var(--text)]")}
        >
          {t.label}
          {t.badge !== undefined && t.badge !== 0 && <span className="ml-1.5 rounded-lg bg-[var(--surface-secondary)] px-1.5 py-0.5 text-xs tabular-nums">{t.badge}</span>}
        </button>
      ))}
    </div>
  );
}

// ─── Form controls ───────────────────────────────────────────────────────

const control = "w-full rounded-lg border border-[var(--border)] bg-[var(--surface)] px-3 text-sm text-[var(--text)] placeholder:text-[var(--text-muted)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)] disabled:opacity-50";
export const TextInput = React.forwardRef<HTMLInputElement, React.InputHTMLAttributes<HTMLInputElement>>(({ className, ...p }, ref) => <input ref={ref} className={cn(control, "h-9", className)} {...p} />);
TextInput.displayName = "TextInput";
export const TextArea = ({ className, ...p }: React.TextareaHTMLAttributes<HTMLTextAreaElement>) => <textarea className={cn(control, "min-h-[96px] py-2", className)} {...p} />;
export const Select = ({ className, children, ...p }: React.SelectHTMLAttributes<HTMLSelectElement>) => (
  <select className={cn(control, "h-9 pr-8", className)} {...p}>{children}</select>
);
export const Field = ({ label, hint, children, className }: { label: string; hint?: string; children: React.ReactNode; className?: string }) => (
  <label className={cn("block space-y-1", className)}>
    <span className="block text-xs font-medium text-[var(--text-secondary)]">{label}</span>
    {children}
    {hint && <span className="block text-xs text-[var(--text-muted)]">{hint}</span>}
  </label>
);
export const Toggle = ({ checked, onChange, label, disabled }: { checked: boolean; onChange: (v: boolean) => void; label: string; disabled?: boolean }) => (
  <button type="button" role="switch" aria-checked={checked} aria-label={label} disabled={disabled} onClick={() => onChange(!checked)}
    className={cn("relative h-6 w-11 shrink-0 rounded-full transition-colors disabled:opacity-50", checked ? "bg-[var(--primary)]" : "bg-[var(--border-strong)]")}>
    <span className={cn("absolute top-0.5 h-5 w-5 rounded-full bg-white shadow transition-all", checked ? "left-[22px]" : "left-0.5")} />
  </button>
);

export function FilterBar({ children }: { children: React.ReactNode }) {
  return <div className="mb-4 flex flex-wrap items-end gap-2">{children}</div>;
}

// ─── Dialogs ─────────────────────────────────────────────────────────────

export function Modal({ open, onClose, title, children, footer, size = "md" }: { open: boolean; onClose: () => void; title: string; children: React.ReactNode; footer?: React.ReactNode; size?: "sm" | "md" | "lg" | "xl" }) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    const prev = document.activeElement as HTMLElement | null;
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && onClose();
    window.addEventListener("keydown", onKey);
    ref.current?.focus();
    return () => {
      window.removeEventListener("keydown", onKey);
      prev?.focus?.();
    };
  }, [open, onClose]);
  if (!open) return null;
  const width = { sm: "max-w-md", md: "max-w-xl", lg: "max-w-3xl", xl: "max-w-5xl" }[size];
  return (
    <div className="fixed inset-0 z-[70] flex items-end justify-center bg-black/50 p-0 sm:items-center sm:p-4" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div ref={ref} tabIndex={-1} role="dialog" aria-modal="true" aria-label={title} className={cn("flex max-h-[92vh] w-full flex-col rounded-t-lg border border-[var(--border)] bg-[var(--surface)] shadow-xl outline-none sm:rounded-lg", width)}>
        <div className="flex items-center justify-between border-b border-[var(--border)] px-5 py-3.5">
          <h2 className="text-base font-semibold text-[var(--text)]">{title}</h2>
          <button aria-label="Close dialog" className="rounded-md p-1 text-[var(--text-muted)] hover:bg-[var(--surface-secondary)] hover:text-[var(--text)]" onClick={onClose}><X className="h-4 w-4" /></button>
        </div>
        <div className="flex-1 overflow-y-auto px-5 py-4">{children}</div>
        {footer && <div className="flex flex-wrap justify-end gap-2 border-t border-[var(--border)] px-5 py-3">{footer}</div>}
      </div>
    </div>
  );
}

export type ConfirmValues = { reason: string; password: string; typed: string };
/** Confirmation for sensitive actions. Optional reason, typed confirmation text and the admin's password. */
export function ConfirmDialog({
  open, onClose, title, description, confirmLabel = "Confirm", destructive, askReason, reasonRequired, requireText, askPassword, onConfirm,
}: {
  open: boolean; onClose: () => void; title: string; description?: React.ReactNode; confirmLabel?: string; destructive?: boolean;
  askReason?: boolean; reasonRequired?: boolean; requireText?: string; askPassword?: boolean; onConfirm: (v: ConfirmValues) => Promise<void> | void;
}) {
  const [v, setV] = useState<ConfirmValues>({ reason: "", password: "", typed: "" });
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState("");
  useEffect(() => {
    if (open) { setV({ reason: "", password: "", typed: "" }); setErr(""); setBusy(false); }
  }, [open]);
  const ready = (!requireText || v.typed.trim().toLowerCase() === requireText.toLowerCase()) && (!askPassword || v.password.length > 0) && (!reasonRequired || v.reason.trim().length >= 3);
  const submit = async () => {
    setBusy(true);
    setErr("");
    try {
      await onConfirm(v);
      onClose();
    } catch (e) {
      setErr(e instanceof Error ? e.message : "Action failed");
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal open={open} onClose={onClose} title={title} size="sm"
      footer={<>
        <Button variant="outline" size="sm" onClick={onClose} disabled={busy}>Cancel</Button>
        <Button size="sm" variant={destructive ? "destructive" : "default"} disabled={!ready} loading={busy} onClick={submit}>{confirmLabel}</Button>
      </>}>
      <div className="space-y-3 text-sm">
        {description && <div className="text-[var(--text-secondary)]">{description}</div>}
        {askReason && <Field label={reasonRequired ? "Reason (required)" : "Reason"}><TextArea value={v.reason} onChange={(e) => setV({ ...v, reason: e.target.value })} className="min-h-[64px]" /></Field>}
        {requireText && <Field label={`Type "${requireText}" to confirm`}><TextInput value={v.typed} onChange={(e) => setV({ ...v, typed: e.target.value })} autoComplete="off" /></Field>}
        {askPassword && <Field label="Your password"><TextInput type="password" value={v.password} onChange={(e) => setV({ ...v, password: e.target.value })} autoComplete="current-password" /></Field>}
        {err && <p role="alert" className="rounded-md bg-[var(--error-soft)] p-2 text-xs text-[var(--error)]">{err}</p>}
      </div>
    </Modal>
  );
}

// ─── Charts ──────────────────────────────────────────────────────────────

const tooltipStyle = { background: "var(--surface)", border: "1px solid var(--border)", borderRadius: 8, fontSize: 12, color: "var(--text)" };

export function TrendChart({ data, x = "date", y = "value", height = 220, color = "var(--primary)", format, name, decimals = false }: { data: Record<string, any>[]; x?: string; y?: string; height?: number; color?: string; format?: (v: number) => string; name?: string; decimals?: boolean }) {
  const fill = useId(); // two charts on one page must not share a fill
  if (!data?.length) return <EmptyBlock title="No data in this range" />;
  return (
    <div style={{ height }} role="img" aria-label="Trend chart">
      <ResponsiveContainer width="100%" height="100%">
        <AreaChart data={data} margin={{ top: 6, right: 6, left: -18, bottom: 0 }}>
          <defs>
            <linearGradient id={fill} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor={color} stopOpacity={0.25} />
              <stop offset="100%" stopColor={color} stopOpacity={0} />
            </linearGradient>
          </defs>
          <CartesianGrid stroke="var(--border)" strokeDasharray="3 3" vertical={false} />
          <XAxis dataKey={x} tick={{ fontSize: 11, fill: "var(--text-muted)" }} tickLine={false} axisLine={false} minTickGap={24} tickFormatter={(v) => String(v).slice(5)} />
          <YAxis tick={{ fontSize: 11, fill: "var(--text-muted)" }} tickLine={false} axisLine={false} allowDecimals={decimals} />
          <Tooltip contentStyle={tooltipStyle} formatter={(v) => (format ? format(Number(v)) : fmtNum(Number(v)))} />
          <Area type="monotone" dataKey={y} stroke={color} strokeWidth={2} fill={`url(#${fill})`} name={name ?? y} />
        </AreaChart>
      </ResponsiveContainer>
    </div>
  );
}

export function BarsChart({ data, x, y, height = 220, color = "var(--primary)", format }: { data: Record<string, any>[]; x: string; y: string; height?: number; color?: string; format?: (v: number) => string }) {
  if (!data?.length) return <EmptyBlock title="No data in this range" />;
  return (
    <div style={{ height }} role="img" aria-label="Bar chart">
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} margin={{ top: 6, right: 6, left: -18, bottom: 0 }}>
          <CartesianGrid stroke="var(--border)" strokeDasharray="3 3" vertical={false} />
          <XAxis dataKey={x} tick={{ fontSize: 11, fill: "var(--text-muted)" }} tickLine={false} axisLine={false} />
          <YAxis tick={{ fontSize: 11, fill: "var(--text-muted)" }} tickLine={false} axisLine={false} allowDecimals={false} />
          <Tooltip contentStyle={tooltipStyle} formatter={(v) => (format ? format(Number(v)) : fmtNum(Number(v)))} />
          <Bar dataKey={y} fill={color} radius={[4, 4, 0, 0]} />
        </BarChart>
      </ResponsiveContainer>
    </div>
  );
}

/** Date-range filter shared by the overview and analytics pages. */
export function DateRange({ start, end, onChange }: { start: string; end: string; onChange: (s: string, e: string) => void }) {
  const preset = (days: number) => onChange(isoDaysAgo(days - 1), isoDaysAgo(0));
  return (
    <div className="flex flex-wrap items-end gap-2">
      {[7, 30, 90].map((d) => (
        <Button key={d} size="sm" variant="outline" onClick={() => preset(d)}>{d}d</Button>
      ))}
      <Field label="From"><TextInput type="date" value={start} max={end} onChange={(e) => onChange(e.target.value, end)} className="w-36" /></Field>
      <Field label="To"><TextInput type="date" value={end} min={start} onChange={(e) => onChange(start, e.target.value)} className="w-36" /></Field>
    </div>
  );
}
export const isoDaysAgo = (n: number) => new Date(Date.now() - n * 86400000).toISOString().slice(0, 10);
