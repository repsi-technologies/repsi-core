"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";

import { Button } from "@/components/ui/button";
import { ChoiceLimits, PlanBuilder } from "@/components/pay/plan-builder";
import { PayCard, PayError, PayLoading, SignInPrompt } from "@/components/pay/pay-ui";
import { ApiError, getToken } from "@/lib/auth-client";
import {
  coverUsage, CYCLE_NAMES, decodeExtras, encodeExtras, limitsWith, perMonth, previewTotal, recallChoice, sameExtras, setExtra,
  type Extras, type FlexCatalog,
} from "@/lib/flex-plan";
import {
  formatDate, formatMoney, newIdempotencyKey, openCashfreeCheckout, saasBillingApi,
  type BillingCycle, type SaasQuote, type SaasSubscription,
} from "@/lib/saas-billing";

const PER: Record<BillingCycle, string> = {
  monthly: "every month", quarterly: "every 3 months", half_yearly: "every 6 months", annual: "every year",
};
const RESOURCE: Record<string, string> = { members: "members", trainers: "trainers", staff: "staff sign-ins", branches: "branches" };

export default function SubscribePage() {
  const [state, setState] = useState<"loading" | "signin" | "ready" | "error">("loading");
  const [catalog, setCatalog] = useState<FlexCatalog | null>(null);
  const [sub, setSub] = useState<SaasSubscription | null>(null);
  const [cycle, setCycle] = useState<BillingCycle>("monthly");
  const [extras, setExtras] = useState<Extras>({});
  const [quote, setQuote] = useState<SaasQuote | null>(null);
  const [pricing, setPricing] = useState(true); // the old price stays on screen while the new one is worked out
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [info, setInfo] = useState("");
  const [typed, setTyped] = useState("");
  const [coupon, setCoupon] = useState(""); // only the code is ever sent; the server works out the discount
  const [couponError, setCouponError] = useState("");
  const keyRef = useRef<{ choice: string; key: string } | null>(null);

  const load = useCallback(async () => {
    setState("loading");
    setError("");
    try {
      if (!getToken()) return setState("signin");
      const [c, s] = await Promise.all([saasBillingApi.catalog(), saasBillingApi.subscription()]);
      setCatalog(c);
      setSub(s);
      const query = new URLSearchParams(window.location.search);
      const saved = s.status === "trialing" ? recallChoice() : null;
      let start: Extras = s.pending_addons ?? s.addons;
      if (query.has("extras")) start = decodeExtras(query.get("extras"));
      else if (saved && !Object.keys(start).length) start = saved.extras;
      const add = query.get("add");
      if (add && c.addons.some((a) => a.code === add)) start = setExtra(start, add, Math.max(1, start[add] ?? 0));
      setExtras(start);
      const wanted = query.get("cycle");
      setCycle(c.cycles.find((x) => x.code === wanted)?.code ?? s.billing_cycle ?? saved?.cycle ?? "monthly");
      setState("ready");
    } catch (e) {
      if (e instanceof ApiError && e.status === 401) return setState("signin");
      setError(e instanceof Error ? e.message : "Could not load the plans.");
      setState("error");
    }
  }, []);

  useEffect(() => {
    void load();
  }, [load]);

  const owner = !!sub?.can_manage;
  const choice = encodeExtras(extras);
  // The server prices every change; a newer choice cancels the answer to an older one.
  useEffect(() => {
    if (state !== "ready" || !owner) return;
    let stale = false;
    setPricing(true);
    const timer = setTimeout(() => {
      const ask = (code?: string) => saasBillingApi.quote({ billing_cycle: cycle, addons: decodeExtras(choice), coupon_code: code });
      ask(coupon || undefined)
        .catch((e) => {
          // A refused code says why and leaves the normal price on screen.
          if (!coupon || !(e instanceof ApiError) || (e.status !== 400 && e.status !== 429)) throw e;
          return ask().then((q) => { if (!stale) { setCouponError(e.message); setCoupon(""); } return q; });
        })
        .then((q) => { if (!stale) { setQuote(q); setPricing(false); setError(""); } })
        .catch((e) => { if (!stale) { setQuote(null); setPricing(false); setError(e instanceof Error ? e.message : "Could not work out the price."); } });
    }, 200);
    return () => { stale = true; clearTimeout(timer); };
  }, [state, owner, cycle, choice, coupon]);

  if (state === "loading") return <PayLoading label="Loading plans…" />;
  if (state === "signin") return <SignInPrompt />;
  if (state === "error" || !sub || !catalog) return <div className="mt-10"><PayError message={error} retry={load} /></div>;
  if (!owner)
    return (
      <PayCard className="mx-auto mt-10 max-w-md text-center">
        <h1 className="text-xl font-semibold">Only the gym owner can change the plan</h1>
        <Link href="/pay" className="mt-4 inline-block text-sm underline">Back to billing</Link>
      </PayCard>
    );

  const paidPeriod = sub.status === "active" && !sub.is_complimentary && !!sub.paid_until;
  const onBasic = sub.plan_code === catalog.base.code;
  const onPackage = !onBasic && !!sub.billing_cycle && sub.status !== "trialing";
  const unchanged = paidPeriod && onBasic && sameExtras(extras, sub.addons);
  const cycleLocked = paidPeriod && onBasic && !unchanged && quote?.kind === "upgrade";
  const alreadyScheduled = !!sub.pending_addons && sub.pending_plan_code === catalog.base.code
    && sameExtras(extras, sub.pending_addons) && sub.pending_billing_cycle === cycle;

  async function pay(planCode: string, payCycle: BillingCycle, addons: Extras, couponCode?: string) {
    const id = `${planCode}|${payCycle}|${encodeExtras(addons)}|${couponCode ?? ""}`;
    // Clicking twice for the same choice returns the same order instead of making a second one.
    if (keyRef.current?.choice !== id) keyRef.current = { choice: id, key: newIdempotencyKey() };
    setBusy(true);
    setError("");
    try {
      const order = await saasBillingApi.createOrder({
        plan_code: planCode, billing_cycle: payCycle, addons, currency: "INR", idempotency_key: keyRef.current.key, coupon_code: couponCode,
      });
      if (order.status !== "pending" || !order.payment_session_id || !order.environment) {
        keyRef.current = null;
        throw new Error(order.status === "paid" ? "This order is already paid." : "That payment link expired. Please try again.");
      }
      await openCashfreeCheckout(order.payment_session_id, order.environment);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Could not start the payment.");
      setBusy(false);
    }
  }

  async function schedule() {
    setBusy(true);
    setError("");
    try {
      const s = await saasBillingApi.scheduleDowngrade(catalog!.base.code, cycle, extras);
      setSub({ ...s, can_manage: true });
      setInfo(`Saved. Your new choice starts on ${formatDate(s.paid_until)}. Nothing changes before then.`);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Could not save the change.");
    } finally {
      setBusy(false);
    }
  }

  const limits = limitsWith(catalog, extras);
  const short = quote?.over_limits ?? [];
  const bill = quote?.billing_cycle ?? cycle;

  return (
    <div className="mt-4">
      <Link href="/pay" className="text-sm text-[var(--text-secondary)] underline-offset-4 hover:underline">Back to billing</Link>
      <h1 className="mt-2 text-3xl font-semibold">Choose what your gym needs</h1>
      <p className="mt-2 max-w-2xl text-[var(--text-secondary)]">
        Start with Basic and add only the extras you want. You can add more at any time.
      </p>

      {onPackage && (
        <PayCard className="mt-6">
          <h2 className="text-lg font-semibold">You&apos;re on the {sub.plan_name} package</h2>
          <p className="mt-1 max-w-2xl text-sm text-[var(--text-secondary)]">
            We no longer sell it, but you can keep renewing it at the same price. To switch, choose your extras below.
          </p>
          <Button className="mt-4" variant="secondary" loading={busy} onClick={() => pay(sub.plan_code, sub.billing_cycle!, {})}>
            Renew {sub.plan_name}
          </Button>
        </PayCard>
      )}

      <div className="mt-8">
        <PlanBuilder
          catalog={catalog}
          cycle={cycleLocked ? bill : cycle}
          onCycle={(c) => { setCycle(c); setInfo(""); }}
          cycleLocked={cycleLocked}
          extras={extras}
          onExtras={(e) => { setExtras(e); setInfo(""); }}
          owned={paidPeriod && onBasic ? sub.addons : undefined}
          total={`${perMonth(previewTotal(catalog, cycle, extras), cycle)} a month`}
        >
          <section id="plan-total" aria-labelledby="summary-title" className="scroll-mt-6 border border-[var(--text)] bg-[var(--surface)] p-5 sm:p-6 rounded-xl">
            <h2 id="summary-title" className="text-lg font-semibold">Your plan</h2>
            <ChoiceLimits catalog={catalog} extras={extras} />

            <div className="mt-4 min-h-28" aria-live="polite" aria-busy={pricing}>
              {quote ? (
                <>
                  <ul className="space-y-2.5 text-[15px]">
                    {quote.line_items.map((i) => (
                      <li key={i.code} className="flex justify-between gap-4">
                        <span>{i.name}{i.qty > 1 && ` × ${i.qty}`}</span>
                        {i.amount_minor !== null && <span className="tabular-nums">{formatMoney(i.amount_minor, quote.currency)}</span>}
                      </li>
                    ))}
                  </ul>
                  <div className="mt-4 flex items-baseline justify-between gap-4 border-t border-[var(--border)] pt-4">
                    <span className="font-semibold">{quote.action === "pay" ? "To pay now" : "From your next renewal"}</span>
                    <span className="text-3xl font-semibold tabular-nums">
                      {formatMoney(quote.action === "pay" ? quote.amount_minor : quote.recurring_minor, quote.currency)}
                    </span>
                  </div>
                  <p className="mt-2 text-sm text-[var(--text-secondary)]">
                    {quote.kind === "upgrade" && `This covers the extras until ${formatDate(sub.paid_until)}. After that you pay ${formatMoney(quote.recurring_minor, quote.currency)} ${PER[bill]}.`}
                    {quote.kind === "new" && `Covers ${CYCLE_NAMES[bill].toLowerCase() === "monthly" ? "1 month" : CYCLE_NAMES[bill]} from today. We never charge you automatically.`}
                    {quote.kind === "renewal" && "Adds to the time you've already paid for."}
                    {quote.action === "schedule" && `Nothing to pay now. You keep everything you've paid for until ${formatDate(sub.paid_until)}.`}
                  </p>
                  {quote.next_addons && (
                    <p className="mt-2 text-sm text-[var(--text-secondary)]">The extras you removed stay on until you renew.</p>
                  )}
                  {sub.status === "trialing" && (
                    <p className="mt-2 text-sm text-[var(--text-secondary)]">
                      Your free trial includes every extra until {formatDate(sub.trial_ends_at)}. Paying now ends the trial and starts your plan today.
                    </p>
                  )}
                </>
              ) : (
                !error && <p className="text-sm text-[var(--text-secondary)]">Working out the price…</p>
              )}
            </div>

            {quote?.action === "pay" && (quote.coupon ? (
              <div className="mt-4 flex items-center justify-between gap-3 rounded-[14px] bg-[var(--success-soft)] px-4 py-2 text-sm">
                <span><strong>{quote.coupon.code}</strong> takes {formatMoney(quote.coupon.discount_minor, quote.currency)} off this payment.</span>
                <Button type="button" size="sm" variant="ghost" onClick={() => { setCoupon(""); setTyped(""); }}>Remove</Button>
              </div>
            ) : (
              <form className="mt-4" onSubmit={(e) => { e.preventDefault(); setCouponError(""); setCoupon(typed.trim().toUpperCase()); }}>
                <label htmlFor="coupon" className="text-sm font-medium">Coupon code</label>
                <div className="mt-1.5 flex gap-2">
                  <input id="coupon" value={typed} maxLength={40} autoComplete="off" autoCapitalize="characters" spellCheck={false}
                    aria-invalid={!!couponError} aria-describedby={couponError ? "coupon-error" : undefined}
                    onChange={(e) => { setTyped(e.target.value); setCouponError(""); }}
                    className="h-11 min-w-0 flex-1 rounded-[14px] border border-[var(--border)] bg-[var(--surface)] px-3 uppercase" />
                  <Button type="submit" variant="secondary" disabled={typed.trim().length < 3 || pricing}>Apply</Button>
                </div>
                {couponError && <p id="coupon-error" role="alert" className="mt-1.5 text-sm text-[var(--error)]">{couponError}</p>}
              </form>
            ))}

            {short.length > 0 && (
              <div role="alert" className="mt-4 border-l-2 border-[var(--error)] pl-3 text-sm">
                {short.map((r) => (
                  <p key={r} className="text-[var(--error)]">Your gym has {sub.usage?.[r]} {RESOURCE[r] ?? r}. This covers {limits[r]}.</p>
                ))}
                <Button className="mt-3" size="sm" variant="secondary" onClick={() => setExtras(coverUsage(catalog, extras, sub.usage ?? {}))}>
                  Add what we need
                </Button>
              </div>
            )}
            {error && <div className="mt-4"><PayError message={error} /></div>}
            {info && <p role="status" className="mt-4 text-sm font-medium text-[var(--success)]">{info}</p>}

            {quote?.action === "schedule" ? (
              <Button className="mt-5 w-full" size="lg" loading={busy} disabled={pricing || short.length > 0 || alreadyScheduled} onClick={schedule}>
                {alreadyScheduled ? "Saved for your renewal" : "Save for my next renewal"}
              </Button>
            ) : (
              <Button className="mt-5 w-full bg-[var(--accent)] text-[var(--accent-foreground)] hover:bg-[#FF8350]" size="lg" loading={busy} disabled={!quote || pricing || short.length > 0}
                onClick={() => pay(catalog.base.code, cycle, extras, quote?.coupon?.code)}>
                {quote ? `Pay ${formatMoney(quote.amount_minor, quote.currency)}` : "Pay"}
              </Button>
            )}
            <p className="mt-3 text-xs text-[var(--text-secondary)]">
              Pay by UPI, card or net banking through Cashfree. No GST is added.
            </p>
          </section>
        </PlanBuilder>
      </div>
    </div>
  );
}
