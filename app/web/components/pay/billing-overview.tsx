"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import { Download } from "lucide-react";

import { Button } from "@/components/ui/button";
import { PayCard, PayError, PayLoading, SignInPrompt, StatusBadge, subscriptionSummary } from "@/components/pay/pay-ui";
import { ApiError, applySession, getToken } from "@/lib/auth-client";
import { CATALOG } from "@/lib/plans";
import {
  CYCLE_LABELS, formatDate, formatMoney, isDesktopApp, openCheckoutInBrowser, saasBillingApi,
  type Addons, type SaasInvoice, type SaasSubscription,
} from "@/lib/saas-billing";

type View = "loading" | "signin" | "forbidden" | "disabled" | "ready" | "error";

const USAGE: [string, string][] = [
  ["members", "Members"], ["trainers", "Trainers"], ["staff", "Staff"], ["branches", "Branches"],
];

// Sizes a business may still have from an older plan. Tools once sold as extras are in every plan now.
const SIZE_NAMES: Record<string, string> = {
  members_50: "50 more members", members_unlimited: "Unlimited members", team_5: "5 more trainers and staff",
};
function extraNames(addons: Addons): string[] {
  return Object.entries(addons).filter(([code, n]) => n > 0 && (code === "branch" || code in SIZE_NAMES)).map(([code, n]) =>
    code === "branch" ? `${n} extra ${n === 1 ? "branch" : "branches"}` : n > 1 ? `${SIZE_NAMES[code]} × ${n}` : SIZE_NAMES[code]);
}

/** The gym's plan, usage and invoices. Used by repsi.app/pay and by the gym's own billing settings. */
export function BillingOverview({ handoffToken = null }: { handoffToken?: string | null }) {
  const handoff = useRef<string | null>(handoffToken);
  const started = useRef(false);
  const [view, setView] = useState<View>("loading");
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [sub, setSub] = useState<SaasSubscription | null>(null);
  const [invoices, setInvoices] = useState<SaasInvoice[]>([]);
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    setView("loading");
    setError("");
    try {
      const cfg = await saasBillingApi.config();
      if (!cfg.enabled) return setView("disabled");
      if (!getToken()) return setView("signin");
      const [s, inv] = await Promise.all([saasBillingApi.subscription(), saasBillingApi.invoices()]);
      setSub(s);
      setInvoices(inv);
      setView("ready");
    } catch (e) {
      if (e instanceof ApiError && e.status === 401) return setView("signin");
      if (e instanceof ApiError && e.status === 403) return setView("forbidden");
      setError(e instanceof Error ? e.message : "Could not load billing.");
      setView("error");
    }
  }, []);

  useEffect(() => {
    if (started.current) return;
    started.current = true;
    const token = handoff.current;
    if (!token) {
      void load();
      return;
    }
    // Single-use link from the desktop app: exchange it for a session, then drop it from the address bar.
    window.history.replaceState(null, "", "/pay");
    saasBillingApi
      .consumeHandoff(token)
      .then((session) => applySession(session))
      .catch(() => setNotice("That sign-in link has expired or was already used. Please sign in."))
      .finally(load);
  }, [load]);

  async function act(fn: () => Promise<SaasSubscription>) {
    setBusy(true);
    setError("");
    try {
      setSub({ ...(await fn()), can_manage: true });
    } catch (e) {
      setError(e instanceof Error ? e.message : "Something went wrong.");
    } finally {
      setBusy(false);
    }
  }

  if (view === "loading") return <PayLoading label="Loading your plan…" />;
  if (view === "signin")
    return (
      <>
        {notice && <div className="mx-auto mt-6 max-w-md"><PayError message={notice} /></div>}
        <SignInPrompt />
      </>
    );
  if (view === "disabled")
    return (
      <PayCard className="mx-auto mt-10 max-w-xl">
        <h2 className="text-xl font-semibold">Online billing isn&apos;t open yet</h2>
        <p className="mt-2 text-[var(--text-secondary)]">
          Everything keeps working as it does today and nothing is charged. When billing opens, you&apos;ll pick a plan here.
        </p>
        <div className="mt-5 flex flex-wrap items-center gap-4">
          <Link href="/pricing" className="inline-flex h-12 items-center bg-[var(--primary)] px-5 text-sm font-semibold text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)] rounded-lg">
            See plans and prices
          </Link>
          <a className="text-sm underline" href="mailto:billing@repsi.app">Ask a question</a>
        </div>
      </PayCard>
    );
  if (view === "forbidden")
    return (
      <PayCard className="mx-auto mt-10 max-w-md text-center">
        <h1 className="text-xl font-semibold">Billing is managed by the owner</h1>
        <p className="mt-2 text-sm text-[var(--text-secondary)]">Ask them to change or renew the Repsi plan.</p>
      </PayCard>
    );
  if (view === "error" || !sub) return <div className="mt-10"><PayError message={error} retry={load} /></div>;

  const trial = sub.status === "trialing";
  const extras = extraNames(sub.addons);
  const pending = extraNames(sub.pending_addons ?? {});
  const nextPlan = CATALOG.plans.find((p) => p.code === sub.pending_plan_code)?.name ?? "your new plan";
  const label = trial || sub.status === "read_only" ? "Choose a plan" : "Renew or change plan";
  return (
    <div className="mt-4 space-y-6">
      {notice && <PayError message={notice} />}
      {error && <PayError message={error} />}
      <PayCard>
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <p className="text-sm text-[var(--text-secondary)]">Your plan</p>
            <h2 className="mt-1 text-2xl font-semibold">
              {trial ? "Free trial" : sub.plan_name}
              {sub.billing_cycle && !trial && (
                <span className="ml-2 text-base font-normal text-[var(--text-secondary)]">{CYCLE_LABELS[sub.billing_cycle]}</span>
              )}
            </h2>
            <p className="mt-2 max-w-xl text-sm text-[var(--text-secondary)]">{subscriptionSummary(sub)}</p>
            {extras.length > 0 && !trial && <p className="mt-3 text-sm"><strong>Also paid for:</strong> {extras.join(", ")}</p>}
            {sub.pending_plan_code && (
              <p className="mt-3 text-sm">
                <strong>From {formatDate(sub.paid_until)}:</strong> {nextPlan}{pending.length ? ` with ${pending.join(", ")}` : ""}.{" "}
                {sub.can_manage && (
                  <button type="button" className="underline" disabled={busy} onClick={() => act(saasBillingApi.cancelDowngrade)}>
                    Keep what I have now
                  </button>
                )}
              </p>
            )}
          </div>
          <StatusBadge status={sub.status} />
        </div>
        {sub.can_manage ? (
          <div className="mt-5 flex flex-wrap gap-3">
            {sub.status !== "suspended" && isDesktopApp() && (
              <Button
                disabled={busy}
                onClick={() => {
                  setBusy(true);
                  openCheckoutInBrowser()
                    .then(() => {
                      setNotice("Finish the payment in your browser. Your plan updates here when you come back.");
                      window.addEventListener("focus", load, { once: true });
                    })
                    .catch((e) => setError(e instanceof Error ? e.message : "Could not open your browser."))
                    .finally(() => setBusy(false));
                }}
              >
                {label} in browser
              </Button>
            )}
            {sub.status !== "suspended" && !isDesktopApp() && (
              <Link href="/pay/subscribe" className="inline-flex h-12 items-center justify-center bg-[var(--primary)] px-5 text-sm font-semibold text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)] rounded-lg">
                {label}
              </Link>
            )}
            {sub.status === "active" && !sub.is_complimentary && (
              sub.cancel_at_period_end ? (
                <Button variant="secondary" disabled={busy} onClick={() => act(saasBillingApi.resume)}>Keep my plan</Button>
              ) : (
                <Button
                  variant="ghost"
                  disabled={busy}
                  onClick={() => {
                    if (window.confirm(`Cancel your plan? You keep everything until ${formatDate(sub.paid_until)}. After that your account is read-only and your data is kept.`)) {
                      void act(saasBillingApi.cancel);
                    }
                  }}
                >
                  Cancel plan
                </Button>
              )
            )}
          </div>
        ) : (
          <p className="mt-5 text-sm text-[var(--text-secondary)]">Only the owner can change the plan.</p>
        )}
      </PayCard>

      <PayCard>
        <h2 className="text-lg font-semibold">What you&apos;re using</h2>
        <dl className="mt-4 grid gap-x-8 gap-y-5 sm:grid-cols-2 lg:grid-cols-4">
          {USAGE.map(([key, name]) => {
            const used = sub.usage?.[key] ?? 0;
            const cap = sub.limits[key] ?? 0;
            const pct = cap < 0 ? 0 : Math.min(100, Math.round((used / Math.max(1, cap)) * 100));
            return (
              <div key={key}>
                <dt className="text-sm text-[var(--text-secondary)]">{name}</dt>
                <dd className="mt-1 text-lg font-semibold tabular-nums">{used} <span className="text-sm font-normal text-[var(--text-secondary)]">of {cap < 0 ? "unlimited" : cap}</span></dd>
                {cap >= 0 && (
                  <div className="mt-2 h-1.5 bg-[var(--surface-secondary)]" aria-hidden>
                    <div className="h-full" style={{ width: `${pct}%`, background: pct >= 90 ? "var(--accent)" : "var(--primary)" }} />
                  </div>
                )}
              </div>
            );
          })}
        </dl>
      </PayCard>

      <PayCard>
        <h2 className="text-lg font-semibold">Invoices</h2>
        {invoices.length === 0 ? (
          <p className="mt-2 text-sm text-[var(--text-secondary)]">No invoices yet. They appear here after each payment.</p>
        ) : (
          <ul className="mt-3 divide-y divide-[var(--border)]">
            {invoices.map((inv) => (
              <li key={inv.id} className="flex flex-wrap items-center justify-between gap-3 py-3 text-sm">
                <div>
                  <p className="font-semibold">{inv.invoice_number}</p>
                  <p className="text-[var(--text-secondary)]">
                    {formatDate(inv.issued_at)}, {inv.line_items.length ? inv.line_items.map((i) => i.name).join(", ") : inv.plan_name}
                  </p>
                </div>
                <div className="flex items-center gap-3">
                  <span className="font-semibold tabular-nums">{formatMoney(inv.amount_minor, inv.currency)}</span>
                  <Button
                    variant="secondary"
                    size="sm"
                    aria-label={`Download invoice ${inv.invoice_number}`}
                    onClick={() => saasBillingApi.downloadInvoice(inv).catch((e) => setError(e.message))}
                  >
                    <Download aria-hidden /> PDF
                  </Button>
                </div>
              </li>
            ))}
          </ul>
        )}
      </PayCard>
    </div>
  );
}
