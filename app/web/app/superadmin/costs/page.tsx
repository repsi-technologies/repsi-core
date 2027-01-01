"use client";

import Link from "next/link";
import { useState } from "react";
import { ArrowRight, BrainCircuit, ExternalLink, MousePointerClick, RefreshCw, Send, Settings2, TriangleAlert, Wallet } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, DataTable, DateRange, ErrorBlock, Field, Modal, PageHeader, SkeletonRows, StatCard, TextInput, TrendChart,
  fmtDate, fmtNum, fmtPaise, isoDaysAgo, timeAgo, useAdmin, useAsync, useToast,
} from "@/components/superadmin/kit";

type Day = { date: string; value: number };
type Costs = {
  gemini: {
    configured: boolean; model: string; bill_url: string; today_inr: number; month_inr: number; month_budget_inr: number;
    range: { model_calls: number; input_tokens: number; output_tokens: number; cost_inr: number };
    days: Day[]; features: { feature: string; model_calls: number; cost_inr: number }[];
    price: { input_usd: number; output_usd: number; usd_to_inr: number };
  };
  fast2sms: {
    configured: boolean; sends_codes: boolean; url: string; rate_inr: number | null;
    wallet: { balance_inr: number | null; checked_at: string | null; error: string | null; low: boolean; low_limit_inr: number };
    delivery: { total: number; delivered: number; read: number; on_the_way: number; failed: number } | null; delivery_error: string | null;
    cost: { inr: number | null; basis: "rate" | "wallet"; since: string | null };
  };
  messages: {
    sent: number; failed: number; days: Day[]; codes: { sent: number; failed: number; unconfirmed: number }; codes_since: string | null;
    channels: { channel: string; label: string; sent: number; failed: number; unconfirmed: number }[];
  };
  site: {
    visits: number; visitors: number; since: string | null; days: { date: string; visits: number; visitors: number }[];
    pages: { path: string; visits: number }[]; sources: { source: string; visits: number }[]; devices: Record<string, number>;
    clicks: { name: string; label: string; presses: number; people: number }[];
  };
  steps: { key: string; label: string; value: number; hint: string | null }[];
  profit: { month: string; label: string; received_inr: number; other_currencies: Record<string, number>; gemini_inr: number; messages_inr: number | null; profit_inr: number }[] | null;
  alerts: { key: string; title: string; detail: string; severity: string }[];
};

const Note = ({ children }: { children: React.ReactNode }) => <p className="mt-3 text-xs text-[var(--text-muted)]">{children}</p>;
const Out = ({ href, children }: { href: string; children: React.ReactNode }) => (
  <a href={href} target="_blank" rel="noopener noreferrer" className="inline-flex items-center gap-1 text-xs font-medium text-[var(--primary-dark)] hover:underline">{children} <ExternalLink className="h-3 w-3" /></a>
);
const Numbers = ({ rows }: { rows: [string, React.ReactNode][] }) => (
  <dl className="divide-y divide-[var(--border)] text-sm">
    {rows.map(([label, value]) => <div key={label} className="flex items-baseline justify-between gap-4 py-2"><dt className="text-[var(--text-secondary)]">{label}</dt><dd className="text-right font-medium tabular-nums">{value}</dd></div>)}
  </dl>
);
const title = (s: string) => (s.charAt(0).toUpperCase() + s.slice(1)).replace(/_/g, " ");
const FEATURES: Record<string, string> = {
  coach_qa: "Coach questions", coach_substitution: "Exercise swaps", coach_progress: "Progress reports", diet: "Meal plans",
  workout: "Workout plans", food_photo: "Meal photos", assistant: "Help assistant", insights: "Gym insights",
};

function SettingsModal({ data, onClose, onSaved }: { data: Costs["fast2sms"]; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [rate, setRate] = useState(data.rate_inr === null ? "" : String(data.rate_inr));
  const [low, setLow] = useState(String(data.wallet.low_limit_inr));
  const [busy, setBusy] = useState(false);
  const bad = (rate.trim() !== "" && !(Number(rate) >= 0 && Number(rate) <= 100)) || low.trim() === "" || !(Number(low) >= 0);
  const save = async () => {
    setBusy(true);
    try {
      await sa.put("/superadmin/control/costs/settings", { rate_inr: rate.trim() === "" ? null : Number(rate), low_balance_inr: Number(low) });
      toast.success("Saved");
      onSaved();
      onClose();
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Could not save");
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal open onClose={onClose} title="Fast2SMS settings" size="sm"
      footer={<><Button size="sm" variant="outline" onClick={onClose} disabled={busy}>Cancel</Button><Button size="sm" onClick={save} loading={busy} disabled={bad}>Save</Button></>}>
      <div className="space-y-4">
        <Field label="Warn me when the wallet is under (₹)"><TextInput type="number" min={0} inputMode="decimal" value={low} onChange={(e) => setLow(e.target.value)} /></Field>
        <Field label="Price of one WhatsApp message (₹)" hint="Optional, from your Fast2SMS plan. Left empty, the cost is what leaves the wallet."><TextInput type="number" min={0} max={100} step="0.01" inputMode="decimal" value={rate} onChange={(e) => setRate(e.target.value)} /></Field>
      </div>
    </Modal>
  );
}

function Steps({ steps, since }: { steps: Costs["steps"]; since: string | null }) {
  return (
    <Card title="From visitor to customer">
      <ol className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        {steps.map((s, i) => {
          const before = i > 0 ? steps[i - 1] : null;
          return (
            <li key={s.key} className="rounded-lg bg-[var(--surface-secondary)] p-4">
              <p className="text-xs font-medium text-[var(--text-secondary)]">{s.label}</p>
              <p className="mt-1 text-2xl font-semibold tabular-nums">{fmtNum(s.value)}</p>
              <p className="mt-0.5 text-xs text-[var(--text-muted)]">{s.hint ?? (before && before.value >= s.value && before.value > 0 ? `${Math.round((s.value / before.value) * 100)}% of the step before` : " ")}</p>
            </li>
          );
        })}
      </ol>
      <Note>These are totals for the dates you chose, not the same people followed from step to step. Sign-ups also come straight from the app, so they can be higher than the presses.{since ? ` Visits are counted from ${fmtDate(since)}.` : ""}</Note>
    </Card>
  );
}

export default function CostsPage() {
  const { can } = useAdmin();
  const toast = useToast();
  const [range, setRange] = useState({ start: isoDaysAgo(29), end: isoDaysAgo(0) });
  const [editing, setEditing] = useState(false);
  const [checking, setChecking] = useState(false);
  const q = useAsync(() => sa.get<Costs>("/superadmin/control/costs", range), [range.start, range.end]);
  const d = q.data;

  const checkWallet = async () => {
    setChecking(true);
    try {
      const w = await sa.post<Costs["fast2sms"]["wallet"]>("/superadmin/control/costs/wallet");
      if (w.error) toast.error(w.error);
      else toast.success(`${fmtPaise(w.balance_inr)} in the wallet`);
      await q.reload();
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Could not check the wallet");
    } finally {
      setChecking(false);
    }
  };

  const header = <PageHeader title="Costs and traffic" description="What Repsi spends, and who visits repsi.app." actions={<DateRange start={range.start} end={range.end} onChange={(start, end) => setRange({ start, end })} />} />;
  if (q.error) return <div>{header}<ErrorBlock message={q.error} onRetry={q.reload} /></div>;
  if (!d) return <div>{header}<SkeletonRows rows={10} /></div>;

  const { gemini: g, fast2sms: f, messages: m, site } = d;
  const wallet = f.wallet.balance_inr;
  const walletHint = !f.configured ? "Fast2SMS isn't connected" : f.wallet.checked_at ? `Checked ${timeAgo(f.wallet.checked_at).toLowerCase()}` : f.wallet.error ?? "Not checked yet";
  const people = Object.values(site.devices).reduce((a, b) => a + b, 0);

  return (
    <div className={q.loading ? "opacity-60 transition-opacity" : undefined}>
      {header}

      {d.alerts.length > 0 && (
        <ul className="mb-4 space-y-2">
          {d.alerts.map((a) => (
            <li key={a.key} role="alert" className={`flex items-start gap-3 rounded-lg border p-3 text-sm ${a.severity === "high" ? "border-[var(--error)] bg-[var(--error-soft)]" : "border-[var(--warning)] bg-[var(--warning-soft)]"}`}>
              <TriangleAlert className={`mt-0.5 h-4 w-4 shrink-0 ${a.severity === "high" ? "text-[var(--error)]" : "text-[var(--warning)]"}`} />
              <span><strong className="block font-semibold">{a.title}</strong><span className="text-[var(--text-secondary)]">{a.detail}</span></span>
            </li>
          ))}
        </ul>
      )}

      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <StatCard label="Gemini this month" value={fmtPaise(g.month_inr)} hint={`of your ${fmtPaise(g.month_budget_inr)} limit`} icon={<BrainCircuit className="h-4 w-4" />} />
        <StatCard label="Fast2SMS wallet" value={fmtPaise(wallet)} hint={walletHint} icon={<Wallet className="h-4 w-4" />} />
        <StatCard label="Messages sent" value={fmtNum(m.sent)} hint={`${fmtNum(m.failed)} failed`} icon={<Send className="h-4 w-4" />} />
        <StatCard label="Visitors on repsi.app" value={fmtNum(site.visitors)} hint={`${fmtNum(site.visits)} pages opened`} icon={<MousePointerClick className="h-4 w-4" />} />
      </div>

      <div className="mt-4"><Steps steps={d.steps} since={site.since} /></div>

      <div className="mt-4 grid grid-cols-1 items-start gap-4 lg:grid-cols-2">
        <div className="min-w-0 space-y-4">
          <Card title="Gemini cost per day" actions={<Out href={g.bill_url}>Google&apos;s own bill</Out>}>
            {!g.configured && <p className="mb-3 text-sm text-[var(--text-secondary)]">The Gemini key isn&apos;t set on the server.</p>}
            <TrendChart data={g.days} name="Cost" decimals format={fmtPaise} />
            <Numbers rows={[
              ["Today", fmtPaise(g.today_inr)],
              ["In these dates", fmtPaise(g.range.cost_inr)],
              ["Answers from Gemini", fmtNum(g.range.model_calls)],
              ...g.features.slice(0, 5).map((x): [string, string] => [FEATURES[x.feature] ?? title(x.feature), fmtPaise(x.cost_inr)]),
            ]} />
            <Note>An estimate before tax: tokens used at Google&apos;s price for {g.model} (${g.price.input_usd.toFixed(2)} in and ${g.price.output_usd.toFixed(2)} out per million, ₹{g.price.usd_to_inr} a dollar). Google shows the exact bill only on its own page. <Link href="/superadmin/ai" className="font-medium text-[var(--primary-dark)] hover:underline">Change the limit</Link></Note>
          </Card>
          <Card title="Visitors per day">
            <TrendChart data={site.days} y="visitors" name="Visitors" />
            <div className="mt-2 grid gap-x-8 sm:grid-cols-2">
              <div><h3 className="mt-3 text-xs font-semibold text-[var(--text-secondary)]">Buttons pressed</h3><Numbers rows={site.clicks.map((c) => [c.label, fmtNum(c.presses)])} /></div>
              <div><h3 className="mt-3 text-xs font-semibold text-[var(--text-secondary)]">Where visits came from</h3>{site.sources.length ? <Numbers rows={site.sources.slice(0, 6).map((s) => [s.source === "direct" ? "Typed in or unknown" : s.source, fmtNum(s.visits)])} /> : <p className="py-2 text-sm text-[var(--text-muted)]">No visits yet.</p>}</div>
              <div><h3 className="mt-3 text-xs font-semibold text-[var(--text-secondary)]">Most opened pages</h3>{site.pages.length ? <Numbers rows={site.pages.slice(0, 6).map((p) => [p.path === "/" ? "Home" : p.path, fmtNum(p.visits)])} /> : <p className="py-2 text-sm text-[var(--text-muted)]">No visits yet.</p>}</div>
              <div><h3 className="mt-3 text-xs font-semibold text-[var(--text-secondary)]">Device</h3><Numbers rows={["phone", "computer"].map((k) => [title(k), people ? `${Math.round(((site.devices[k] ?? 0) / people) * 100)}%` : "–"])} /></div>
            </div>
            <Note>Counted without cookies. Someone who comes on three days counts as three visitors.</Note>
          </Card>
        </div>
        <div className="min-w-0 space-y-4">
          <Card title="Fast2SMS" actions={
            <span className="flex items-center gap-2">
              {f.configured && <Button size="sm" variant="outline" loading={checking} onClick={checkWallet}><RefreshCw /> Check wallet</Button>}
              {can("settings.write") && <Button size="icon-sm" variant="outline" aria-label="Fast2SMS settings" onClick={() => setEditing(true)}><Settings2 /></Button>}
            </span>
          }>
            {!f.configured ? <p className="text-sm text-[var(--text-secondary)]">Add FAST2SMS_API_KEY on the server to see the wallet and delivery here.</p> : (
              <>
                {f.wallet.error && <p className="mb-2 rounded-md bg-[var(--warning-soft)] p-2 text-xs">{f.wallet.error} {wallet !== null && "The balance below is the last one we read."}</p>}
                <Numbers rows={[
                  ["Wallet", <span key="w" className="inline-flex items-center gap-2">{f.wallet.low && <Badge tone="error">Low</Badge>}{fmtPaise(wallet)}</span>],
                  ["Spent in these dates", f.cost.inr === null ? "Not known yet" : fmtPaise(f.cost.inr)],
                  ...(f.delivery ? [
                    ["WhatsApp messages", fmtNum(f.delivery.total)], ["Delivered", fmtNum(f.delivery.delivered)], ["Read", fmtNum(f.delivery.read)],
                    ["On the way", fmtNum(f.delivery.on_the_way)], ["Failed", fmtNum(f.delivery.failed)],
                  ] as [string, string][] : []),
                ]} />
                {f.delivery_error && <p className="mt-2 text-xs text-[var(--text-secondary)]">{f.delivery_error}</p>}
                <Note>{f.cost.basis === "rate" ? `Cost is ₹${f.rate_inr} for each message that didn't fail.` : `Cost is what left the wallet${f.cost.since ? ` since ${fmtDate(f.cost.since)}, when we began reading it` : ", once we have read it at least twice"}. Money you add isn't counted.`} <Out href={f.url}>Open Fast2SMS</Out></Note>
              </>
            )}
          </Card>
          <Card title="Messages sent per day">
            <TrendChart data={m.days} name="Messages" />
            <Numbers rows={m.channels.map((c) => [c.label, c.sent + c.failed + c.unconfirmed === 0 ? "None" : [`${fmtNum(c.sent)} sent`, c.failed ? `${fmtNum(c.failed)} failed` : "", c.unconfirmed ? `${fmtNum(c.unconfirmed)} no answer` : ""].filter(Boolean).join(" · ")])} />
            <Note>WhatsApp sign-in codes: {fmtNum(m.codes.sent)} sent, {fmtNum(m.codes.failed + m.codes.unconfirmed)} not sent or not confirmed{m.codes_since ? `, counted from ${fmtDate(m.codes_since)}` : ". Counting starts with the next code"}.</Note>
          </Card>
        </div>
      </div>

      {d.profit && (
        <div className="mt-4">
          <Card title="What is left each month">
            <DataTable rows={[...d.profit].reverse()} rowKey={(r) => r.month} columns={[
              { key: "label", header: "Month" },
              { key: "received_inr", header: "Received", className: "text-right tabular-nums", render: (r) => <>{fmtPaise(r.received_inr)}{Object.entries(r.other_currencies).map(([c, v]) => <span key={c} className="block text-xs text-[var(--text-muted)]">and {c} {fmtNum(v)}</span>)}</> },
              { key: "gemini_inr", header: "Gemini", className: "text-right tabular-nums", render: (r) => fmtPaise(r.gemini_inr) },
              { key: "messages_inr", header: "Fast2SMS", className: "text-right tabular-nums", render: (r) => r.messages_inr === null ? "Not known" : fmtPaise(r.messages_inr) },
              { key: "profit_inr", header: "Left", className: "text-right font-semibold tabular-nums", render: (r) => fmtPaise(r.profit_inr) },
            ]} />
            <Note>Money gyms paid Repsi, less refunds, Gemini and Fast2SMS. Hosting, payment fees, tax and salaries are not taken off. <Link href="/superadmin/payments" className="inline-flex items-center gap-1 font-medium text-[var(--primary-dark)] hover:underline">See payments <ArrowRight className="h-3 w-3" /></Link></Note>
          </Card>
        </div>
      )}

      {editing && <SettingsModal data={f} onClose={() => setEditing(false)} onSaved={q.reload} />}
    </div>
  );
}
