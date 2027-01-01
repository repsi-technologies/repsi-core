"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";

import { BranchStepper, CycleSwitch, usePlanLines } from "@/components/marketing/plan-table";
import { PayCard, PayError, PayLoading, SignInPrompt } from "@/components/pay/pay-ui";
import { Button } from "@/components/ui/button";
import { ApiError, getToken } from "@/lib/auth-client";
import { MAIN_PLAN, planTotal, recallChoice, type Plan, type PlanCatalog, type PlanCycle } from "@/lib/plans";
import {
  CYCLE_LABELS, formatDate, formatMoney, newIdempotencyKey, openCashfreeCheckout, saasBillingApi,
  type Addons, type BillingCycle, type SaasQuote, type SaasSubscription,
} from "@/lib/saas-billing";
import { cn } from "@/lib/utils";

const PER: Record<BillingCycle, string> = {
  monthly: "every month", quarterly: "every 3 months", half_yearly: "every 6 months", annual: "every year",
};
const LENGTH: Record<BillingCycle, string> = { monthly: "1 month", quarterly: "3 months", half_yearly: "6 months", annual: "1 year" };
const RESOURCE: Record<string, string> = { members: "members", trainers: "trainers", staff: "staff", branches: "branches" };

const extraBranches = (plan: Plan | undefined, extra: number): Addons => (plan?.branch_prices && extra > 0 ? { branch: extra } : {});
const isTierCycle = (c: string | null | undefined): c is PlanCycle => c === "monthly" || c === "annual";
/** What `extra` branches on `plan` allow; -1 is unlimited. */
const capOf = (plan: Plan, resource: string, extra: number) => (plan.limits[resource] < 0 ? -1 : plan.limits[resource] * (1 + extra));

/** The smallest choice that holds everything the business has now. */
function smallestFit(catalog: PlanCatalog, usage: Record<string, number>): { plan: string; extra: number } {
  for (const plan of catalog.plans) {
    const extra = plan.branch_prices ? Math.max(0, (usage.branches ?? 1) - 1) : 0;
    const fits = Object.keys(plan.limits).every((r) => capOf(plan, r, extra) < 0 || (usage[r] ?? 0) <= capOf(plan, r, extra));
    if (fits) return { plan: plan.code, extra };
  }
  return { plan: catalog.plans[catalog.plans.length - 1].code, extra: Math.max(0, (usage.branches ?? 1) - 1) };
}

/** An email to us with the choice already written in it, for when the online payment can't be opened. */
function startByEmail(plan: Plan, extra: number, cycle: BillingCycle, price: string, coupon?: string): string {
  const body = ["Hello Repsi,", "", "Please start my plan. The online payment didn't open.", "",
    `Plan: ${plan.name}, ${CYCLE_LABELS[cycle].toLowerCase()}`, `Branches: ${extra + 1}`, `Price shown: ${price}`,
    ...(coupon ? [`Coupon: ${coupon}`] : []), "Gym name: ", "Phone: "].join("\r\n");
  return `mailto:contact@repsi.app?subject=${encodeURIComponent(`Start my ${plan.name} plan`)}&body=${encodeURIComponent(body)}`;
}

export default function SubscribePage() {
  const planLines = usePlanLines();
  const [state, setState] = useState<"loading" | "signin" | "ready" | "error">("loading");
  const [catalog, setCatalog] = useState<PlanCatalog | null>(null);
  const [sub, setSub] = useState<SaasSubscription | null>(null);
  const [code, setCode] = useState(MAIN_PLAN);
  const [extra, setExtra] = useState(0);
  const [cycle, setCycle] = useState<PlanCycle>("monthly");
  const [quote, setQuote] = useState<SaasQuote | null>(null);
  const [pricing, setPricing] = useState(true); // the old price stays on screen while the new one is worked out
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [cantPay, setCantPay] = useState(false); // the payment provider isn't taking payments, so trying again won't help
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
      const sold = (x: string | null | undefined) => c.plans.find((p) => p.code === x)?.code;
      const query = new URLSearchParams(window.location.search);
      const saved = s.status === "trialing" ? recallChoice() : null;
      const now = s.status === "trialing" ? undefined : sold(s.pending_plan_code) ?? sold(s.plan_code);
      const start = sold(query.get("plan")) ? { plan: query.get("plan")!, extra: 0 }
        : now ? { plan: now, extra: (s.pending_plan_code ? s.pending_addons : s.addons)?.branch ?? 0 }
          : saved && sold(saved.plan) ? saved
            : smallestFit(c, s.usage ?? {});
      setCode(start.plan);
      setExtra(start.extra);
      const wanted = [query.get("cycle"), s.pending_billing_cycle, s.billing_cycle, saved?.cycle].find(isTierCycle);
      setCycle(isTierCycle(wanted) ? wanted : "monthly");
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
  const plan = catalog?.plans.find((p) => p.code === code);
  const extras = plan?.branch_prices ? extra : 0;
  // The server prices every change; a newer choice cancels the answer to an older one.
  useEffect(() => {
    if (state !== "ready" || !owner) return;
    let stale = false;
    setPricing(true);
    const timer = setTimeout(() => {
      const ask = (couponCode?: string) =>
        saasBillingApi.quote({ plan_code: code, billing_cycle: cycle, addons: extras ? { branch: extras } : {}, coupon_code: couponCode });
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
  }, [state, owner, code, cycle, extras, coupon]);

  if (state === "loading") return <PayLoading label="Loading plans…" />;
  if (state === "signin") return <SignInPrompt />;
  if (state === "error" || !sub || !catalog || !plan) return <div className="mt-10"><PayError message={error} retry={load} /></div>;
  if (!owner)
    return (
      <PayCard className="mx-auto mt-10 max-w-md text-center">
        <h1 className="text-xl font-semibold">Only the owner can change the plan</h1>
        <Link href="/pay" className="mt-4 inline-block text-sm underline">Back to billing</Link>
      </PayCard>
    );

  const paid = sub.status === "active" && !sub.is_complimentary && !!sub.paid_until;
  const onSale = catalog.plans.some((p) => p.code === sub.plan_code);
  const onRetired = !onSale && !!sub.billing_cycle && sub.status !== "trialing";
  const current = paid && sub.plan_code === code && (sub.addons.branch ?? 0) === extras;
  const upgrade = quote?.kind === "upgrade";
  const alreadyScheduled = sub.pending_plan_code === code && (sub.pending_addons?.branch ?? 0) === extras && sub.pending_billing_cycle === cycle;
  const short = quote?.over_limits ?? [];
  const billed = quote?.billing_cycle ?? cycle;
  // The server adds setup only to a first payment, so the offer of a plan without it is only made then.
  const setup = quote?.line_items.find((i) => i.code === "setup")?.amount_minor ?? 0;
  const noSetup = setup ? catalog.plans.find((p) => p.free_setup) : undefined;
  const change = (fn: () => void) => { fn(); setInfo(""); setCantPay(false); };

  async function pay(planCode: string, payCycle: BillingCycle, addons: Addons, couponCode?: string) {
    const id = `${planCode}|${payCycle}|${JSON.stringify(addons)}|${couponCode ?? ""}`;
    // Clicking twice for the same choice returns the same order instead of making a second one.
    if (keyRef.current?.choice !== id) keyRef.current = { choice: id, key: newIdempotencyKey() };
    setBusy(true);
    setError("");
    setCantPay(false);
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
      // The server closed that order, so the next try needs a new one. With no answer at all, keep the key.
      if (e instanceof ApiError && e.status > 0) keyRef.current = null;
      setCantPay(e instanceof ApiError && e.code === "PAYMENTS_NOT_ENABLED" && planCode === code);
      setError(e instanceof Error ? e.message : "Could not start the payment.");
      setBusy(false);
    }
  }

  async function schedule() {
    setBusy(true);
    setError("");
    try {
      const s = await saasBillingApi.scheduleDowngrade(code, cycle, extraBranches(plan, extras));
      setSub({ ...s, can_manage: true });
      setInfo(`Saved. Your new plan starts on ${formatDate(s.paid_until)}. Nothing changes before then.`);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Could not save the change.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="mt-4">
      <Link href="/pay" className="text-sm text-[var(--text-secondary)] underline-offset-4 hover:underline">Back to billing</Link>
      <h1 className="mt-2 text-4xl">Choose your plan</h1>
      <p className="mt-2 max-w-2xl text-[var(--text-secondary)]">Every plan has every feature. Pick the one that fits the number of people you have.</p>

      {onRetired && (
        <PayCard className="mt-6">
          <h2 className="text-lg font-semibold">You&apos;re on {sub.plan_name}</h2>
          <p className="mt-1 max-w-2xl text-sm text-[var(--text-secondary)]">
            We no longer sell it, but you can keep renewing it at the same price. To move, choose a plan below.
          </p>
          <Button className="mt-4" variant="secondary" loading={busy} onClick={() => pay(sub.plan_code, sub.billing_cycle!, sub.addons)}>
            Renew {sub.plan_name}
          </Button>
        </PayCard>
      )}

      <div className="mt-8 grid items-start gap-8 lg:grid-cols-[minmax(0,1fr)_360px]">
        <div className="min-w-0 space-y-6">
          <CycleSwitch value={cycle} onChange={(c) => change(() => setCycle(c))} className="sm:max-w-xs" />
          <div role="radiogroup" aria-label="Plan" className="overflow-hidden rounded-xl border border-[var(--border-strong)] bg-[var(--surface)]">
            {catalog.plans.map((p) => {
              const on = p.code === code;
              return (
                <button key={p.code} type="button" role="radio" aria-checked={on} aria-label={p.name}
                  onClick={() => change(() => setCode(p.code))}
                  className={cn("flex w-full items-start gap-4 border-b border-[var(--border)] p-5 text-left transition-colors last:border-b-0 focus-visible:outline-3 focus-visible:-outline-offset-3 focus-visible:outline-[var(--ring)]",
                    on ? "bg-[var(--primary-soft)]" : "hover:bg-[var(--surface-hover)]")}>
                  <span aria-hidden className={cn("mt-1.5 grid size-5 shrink-0 place-items-center rounded-full border-2", on ? "border-[var(--accent)]" : "border-[var(--border-strong)]")}>
                    {on && <span className="size-2.5 rounded-full bg-[var(--accent)]" />}
                  </span>
                  <span className="min-w-0 flex-1">
                    <span className="flex flex-wrap items-baseline justify-between gap-x-4">
                      <span className="font-display text-2xl font-bold">{p.name}</span>
                      <span className="font-display text-2xl font-bold tabular-nums">
                        {formatMoney(planTotal(p, "INR", cycle), "INR")}<span className="font-sans text-sm font-normal text-[var(--text-secondary)]"> {cycle === "monthly" ? "a month" : "a year"}</span>
                      </span>
                    </span>
                    <span className="mt-1 block text-[15px] text-[var(--text-secondary)]">
                      {[...planLines(p), p.branch_prices ? "any number of branches" : "1 branch",
                        ...(p.free_setup ? ["free setup"] : []), ...(p.priority_support ? ["priority support"] : [])].join(", ")}
                    </span>
                  </span>
                </button>
              );
            })}
          </div>
          {plan.branch_prices && (
            <PayCard>
              <div className="flex flex-wrap items-center justify-between gap-4">
                <div>
                  <h2 className="text-lg font-semibold">Branches</h2>
                  <p className="text-sm text-[var(--text-secondary)]">
                    The first is in the plan. The next {catalog.branch_step} are {formatMoney(plan.branch_prices.INR[0][cycle], "INR")} each, then {formatMoney(plan.branch_prices.INR[1][cycle], "INR")}.
                  </p>
                </div>
                <BranchStepper value={extras + 1} max={catalog.max_extra_branches + 1} onChange={(n) => change(() => setExtra(n - 1))} />
              </div>
            </PayCard>
          )}
        </div>

        <section aria-labelledby="summary-title" className="rounded-xl border-2 border-[var(--text)] bg-[var(--surface)] p-5 sm:p-6 lg:sticky lg:top-24">
          <h2 id="summary-title" className="text-lg font-semibold">Your plan</h2>
          <p className="text-sm text-[var(--text-secondary)]">{[...planLines(plan, extras + 1), `${extras + 1} ${extras ? "branches" : "branch"}`].join(", ")}</p>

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
                  <span className="font-display text-3xl font-bold tabular-nums">
                    {formatMoney(quote.action === "pay" ? quote.amount_minor : quote.recurring_minor, quote.currency)}
                  </span>
                </div>
                <p className="mt-2 text-sm text-[var(--text-secondary)]">
                  {upgrade && `This covers the change until ${formatDate(sub.paid_until)}. After that you pay ${formatMoney(quote.recurring_minor, quote.currency)} ${PER[billed]}.`}
                  {quote.kind === "new" && `Covers ${LENGTH[billed]} from today. We never charge you automatically.`}
                  {setup > 0 && ` You pay for setup only this once. After that it's ${formatMoney(quote.recurring_minor, quote.currency)} ${PER[billed]}.`}
                  {quote.kind === "renewal" && `Adds ${LENGTH[billed]} to the time you've already paid for.`}
                  {quote.action === "schedule" && `Nothing to pay now. You keep everything you've paid for until ${formatDate(sub.paid_until)}.`}
                </p>
                {upgrade && billed !== cycle && (
                  <p className="mt-2 text-sm text-[var(--text-secondary)]">You pay {CYCLE_LABELS[billed].toLowerCase()} now. You can change that when you renew.</p>
                )}
                {quote.next_addons && <p className="mt-2 text-sm text-[var(--text-secondary)]">What you removed stays on until you renew.</p>}
                {sub.status === "trialing" && (
                  <p className="mt-2 text-sm text-[var(--text-secondary)]">
                    Your free trial runs until {formatDate(sub.trial_ends_at)}. Paying now ends it and starts your plan today.
                  </p>
                )}
              </>
            ) : (
              !error && <p className="text-sm text-[var(--text-secondary)]">Working out the price…</p>
            )}
          </div>

          {noSetup && (
            <div className="mt-4 border-l-2 border-[var(--accent)] pl-3 text-sm">
              <p>
                {noSetup.name} has free setup and {planLines(noSetup)[0].toLowerCase()}: {formatMoney(planTotal(noSetup, "INR", cycle), "INR")} {PER[cycle]}.
              </p>
              <Button className="mt-2" size="sm" variant="secondary" onClick={() => change(() => setCode(noSetup.code))}>Choose {noSetup.name}</Button>
            </div>
          )}

          {quote?.action === "pay" && (quote.coupon ? (
            <div className="mt-4 flex items-center justify-between gap-3 rounded-lg bg-[var(--success-soft)] px-4 py-2 text-sm">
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
                  className="h-11 min-w-0 flex-1 rounded-lg border border-[var(--border)] bg-[var(--surface)] px-3 uppercase" />
                <Button type="submit" variant="secondary" disabled={typed.trim().length < 3 || pricing}>Apply</Button>
              </div>
              {couponError && <p id="coupon-error" role="alert" className="mt-1.5 text-sm text-[var(--error)]">{couponError}</p>}
            </form>
          ))}

          {short.length > 0 && (
            <div role="alert" className="mt-4 border-l-2 border-[var(--error)] pl-3 text-sm">
              {short.map((r) => (
                <p key={r} className="text-[var(--error)]">You have {sub.usage?.[r]} {RESOURCE[r] ?? r}. This covers {capOf(plan, r, extras)}.</p>
              ))}
              <Button className="mt-3" size="sm" variant="secondary" onClick={() => {
                const fit = smallestFit(catalog, sub.usage ?? {});
                change(() => { setCode(fit.plan); setExtra(fit.extra); });
              }}>
                Choose the plan that fits
              </Button>
            </div>
          )}
          {error && <div className="mt-4"><PayError message={error} /></div>}
          {cantPay && quote && (
            <Button asChild className="mt-3 w-full" size="lg" variant="secondary">
              <a href={startByEmail(plan, extras, billed, formatMoney(quote.amount_minor, quote.currency), quote.coupon?.code)}>Email us to start {plan.name}</a>
            </Button>
          )}
          {info && <p role="status" className="mt-4 text-sm font-medium text-[var(--success)]">{info}</p>}

          {quote?.action === "schedule" ? (
            <Button className="mt-5 w-full" size="lg" loading={busy} disabled={pricing || short.length > 0 || alreadyScheduled} onClick={schedule}>
              {alreadyScheduled ? "Saved for your renewal" : "Save for my next renewal"}
            </Button>
          ) : (
            <Button className="mt-5 w-full bg-[var(--accent)] text-[var(--accent-foreground)] hover:bg-[var(--accent-hover)]" size="lg" loading={busy} disabled={!quote || pricing || short.length > 0}
              onClick={() => pay(code, cycle, extraBranches(plan, extras), quote?.coupon?.code)}>
              {quote ? `${current ? "Renew for" : "Pay"} ${formatMoney(quote.amount_minor, quote.currency)}` : "Pay"}
            </Button>
          )}
          <p className="mt-3 text-xs text-[var(--text-secondary)]">
            Pay by UPI, card or net banking through Cashfree. No GST is added. Outside India? <a className="underline" href="mailto:contact@repsi.app">Write to us</a> to pay in your currency.
          </p>
        </section>
      </div>
    </div>
  );
}
