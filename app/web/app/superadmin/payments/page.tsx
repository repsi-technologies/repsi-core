"use client";

import { useEffect, useState } from "react";
import { Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import { saasBillingApi } from "@/lib/saas-billing";
import {
  Badge, ConfirmDialog, DataTable, Field, FilterBar, Modal, PageHeader, Pager, Select, StatCard, StatusBadge, Tabs, TextInput, Toggle,
  fmtDate, fmtDateTime, fmtMoney, fmtNum, useAdmin, useAsync, useDebounced, useToast,
} from "@/components/superadmin/kit";

type Pay = { id: string; gym_name: string; amount: number; currency: string; status: string; method: string; gateway: string; order_ref?: string; failure_reason?: string; created_at: string };
type Summary = { days: number; collected: number; failure_rate_pct: number; by_status: Record<string, { count: number; amount: number }> };
type Refund = { id: string; gym_name?: string; amount: number; currency: string; status: string; provider: string; created_at: string };
type Sub = { workspace_id: string; gym_name: string; plan: string; status: string; billing_cycle: string; mrr: number; period_end?: string; trial_ends_at?: string; complimentary: boolean; cancel_at_period_end: boolean };
type Tab = "payments" | "failed" | "refunds" | "subscriptions" | "coupons";
const LIMIT = 25;

export default function PaymentsPage() {
  const [tab, setTab] = useState<Tab>("payments");
  const { can } = useAdmin();
  const sum = useAsync(() => sa.get<Summary>("/superadmin/commerce/payments/summary", { days: 30 }), []);
  return (
    <div>
      <PageHeader title="Payments & billing" description="Gym subscription payments, refunds, manual extensions and discount coupons." />
      <div className="mb-5 grid grid-cols-2 gap-3 lg:grid-cols-4">
        <StatCard loading={sum.loading && !sum.data} label="Collected (30 days)" value={fmtMoney(sum.data?.collected)} />
        <StatCard loading={sum.loading && !sum.data} label="Failure rate" value={`${sum.data?.failure_rate_pct ?? 0}%`} />
        <StatCard loading={sum.loading && !sum.data} label="Successful" value={fmtNum(sum.data?.by_status.success?.count ?? 0)} />
        <StatCard loading={sum.loading && !sum.data} label="Failed" value={fmtNum(sum.data?.by_status.failed?.count ?? 0)} />
      </div>
      <Tabs value={tab} onChange={setTab} tabs={[{ id: "payments", label: "All payments" }, { id: "failed", label: "Failed" }, { id: "refunds", label: "Refunds" }, { id: "subscriptions", label: "Subscriptions" }, { id: "coupons", label: "Coupons" }]} />
      {(tab === "payments" || tab === "failed") && <Payments status={tab === "failed" ? "failed" : ""} />}
      {tab === "refunds" && <Refunds />}
      {tab === "subscriptions" && <Subscriptions canWrite={can("billing.write")} />}
      {tab === "coupons" && <Coupons canWrite={can("billing.write")} />}
    </div>
  );
}

function Payments({ status }: { status: string }) {
  const [q, setQ] = useState("");
  const dq = useDebounced(q);
  const [st, setSt] = useState(status);
  const [offset, setOffset] = useState(0);
  useEffect(() => { setSt(status); setOffset(0); }, [status]);
  useEffect(() => setOffset(0), [dq, st]);
  const list = useAsync(() => sa.page<Pay>("/superadmin/commerce/payments", { q: dq, status: st, limit: LIMIT, offset }), [dq, st, offset]);
  return (
    <>
      <FilterBar>
        <Field label="Search" className="w-full sm:w-64"><TextInput value={q} onChange={(e) => setQ(e.target.value)} placeholder="Gym or order reference" /></Field>
        {!status && <Field label="Status"><Select value={st} onChange={(e) => setSt(e.target.value)}><option value="">All</option>{["success", "failed", "pending", "refunded"].map((s) => <option key={s} value={s}>{s}</option>)}</Select></Field>}
      </FilterBar>
      <DataTable rows={list.data?.data ?? null} loading={list.loading} error={list.error} onRetry={list.reload} empty={{ title: "No payments found" }} columns={[
        { key: "gym", header: "Gym", render: (p: Pay) => <span className="font-medium">{p.gym_name}</span> },
        { key: "amount", header: "Amount", render: (p: Pay) => <span className="tabular-nums">{fmtMoney(p.amount, p.currency)}</span> },
        { key: "method", header: "Method", hideBelow: "md", render: (p: Pay) => `${p.method} · ${p.gateway}` },
        { key: "ref", header: "Reference", hideBelow: "lg", render: (p: Pay) => <span className="font-mono text-xs">{p.order_ref ?? "–"}</span> },
        { key: "date", header: "Date", hideBelow: "sm", render: (p: Pay) => fmtDateTime(p.created_at) },
        { key: "status", header: "Status", render: (p: Pay) => <div><StatusBadge status={p.status} />{p.failure_reason && <div className="mt-0.5 max-w-[200px] truncate text-xs text-[var(--text-muted)]">{p.failure_reason}</div>}</div> },
      ]} />
      <Pager total={list.data?.total ?? null} limit={LIMIT} offset={offset} onChange={setOffset} />
    </>
  );
}

function Refunds() {
  const q = useAsync(() => sa.get<Refund[]>("/superadmin/commerce/refunds"), []);
  return (
    <DataTable rows={q.data} loading={q.loading} error={q.error} onRetry={q.reload} empty={{ title: "No refunds", description: "Refunds appear here after the payment gateway confirms them." }} columns={[
      { key: "gym", header: "Gym", render: (r: Refund) => r.gym_name ?? "–" },
      { key: "amount", header: "Amount", render: (r: Refund) => fmtMoney(r.amount, r.currency) },
      { key: "provider", header: "Source", hideBelow: "sm", render: (r: Refund) => r.provider },
      { key: "date", header: "Date", render: (r: Refund) => fmtDateTime(r.created_at) },
      { key: "status", header: "Status", render: (r: Refund) => <StatusBadge status={r.status} /> },
    ]} />
  );
}

function Subscriptions({ canWrite }: { canWrite: boolean }) {
  const toast = useToast();
  const [group, setGroup] = useState("");
  const [q, setQ] = useState("");
  const dq = useDebounced(q);
  const [offset, setOffset] = useState(0);
  useEffect(() => setOffset(0), [group, dq]);
  const [counts, setCounts] = useState<Record<string, number>>({});
  const list = useAsync(async () => {
    const r = await sa.page<Sub>("/superadmin/commerce/subscriptions", { group, q: dq, limit: LIMIT, offset });
    try { setCounts(JSON.parse(r.headers.get("x-group-counts") || "{}")); } catch { /* header optional */ }
    return r;
  }, [group, dq, offset]);
  const [ext, setExt] = useState<Sub | null>(null);
  const [days, setDays] = useState("30");
  return (
    <>
      <FilterBar>
        <Field label="Search gym" className="w-full sm:w-64"><TextInput value={q} onChange={(e) => setQ(e.target.value)} /></Field>
        <div className="flex flex-wrap gap-1.5 pb-0.5">
          {[["", "All"], ["active", "Active"], ["trial", "Trial"], ["expired", "Expired"], ["cancelled", "Cancelled"]].map(([k, label]) => (
            <Button key={k} size="sm" variant={group === k ? "default" : "outline"} onClick={() => setGroup(k)}>{label}{k && counts[k] !== undefined ? ` (${counts[k]})` : ""}</Button>
          ))}
        </div>
      </FilterBar>
      <DataTable rows={list.data?.data ?? null} loading={list.loading} error={list.error} onRetry={list.reload} rowKey={(s) => s.workspace_id} empty={{ title: "No subscriptions in this view" }} columns={[
        { key: "gym", header: "Gym", render: (s: Sub) => <span className="font-medium">{s.gym_name}</span> },
        { key: "plan", header: "Plan", render: (s: Sub) => <>{s.plan} {s.complimentary && <Badge>complimentary</Badge>}</> },
        { key: "mrr", header: "MRR", hideBelow: "md", render: (s: Sub) => fmtMoney(s.mrr) },
        { key: "end", header: "Renews / ends", hideBelow: "sm", render: (s: Sub) => fmtDate(s.period_end ?? s.trial_ends_at) },
        { key: "status", header: "Status", render: (s: Sub) => <StatusBadge status={s.status} /> },
        { key: "act", header: "", render: (s: Sub) => canWrite && <Button size="sm" variant="outline" onClick={() => setExt(s)}>Extend</Button> },
      ]} />
      <Pager total={list.data?.total ?? null} limit={LIMIT} offset={offset} onChange={setOffset} />
      <ConfirmDialog open={!!ext} onClose={() => setExt(null)} askReason reasonRequired title={`Extend ${ext?.gym_name}`} confirmLabel="Extend subscription"
        description={<Field label="Days to add"><TextInput type="number" min={1} max={3650} value={days} onChange={(e) => setDays(e.target.value)} /></Field>}
        onConfirm={async (v) => { await sa.post(`/superadmin/commerce/subscriptions/${ext!.workspace_id}/extend`, { days: Number(days), reason: v.reason }); toast.success("Subscription extended"); list.reload(); }} />
    </>
  );
}

type Coupon = { id: string; code: string; description?: string; percent_off?: number; amount_off_inr?: number; plan_codes?: string[] | null; max_redemptions?: number; redeemed_count: number; valid_from?: string; valid_until?: string; is_active: boolean };
type CouponUse = { workspace_id: string; gym_name: string; discount_minor: number; redeemed_at: string };
const NEW_COUPON = { code: "", description: "", kind: "percent", value: "", max_redemptions: "", valid_from: "", valid_until: "", plans: [] as string[] };

function Coupons({ canWrite }: { canWrite: boolean }) {
  const toast = useToast();
  const q = useAsync(() => sa.get<Coupon[]>("/superadmin/commerce/coupons"), []);
  const catalog = useAsync(() => saasBillingApi.catalog(), []);
  const [open, setOpen] = useState(false);
  const [uses, setUses] = useState<Coupon | null>(null);
  const [v, setV] = useState(NEW_COUPON);
  const [err, setErr] = useState("");
  const plans = catalog.data?.plans ?? [];
  const create = async () => {
    setErr("");
    try {
      await sa.post("/superadmin/commerce/coupons", {
        code: v.code.trim(), description: v.description || null, max_redemptions: v.max_redemptions ? Number(v.max_redemptions) : null,
        plan_codes: v.plans.length ? v.plans : null,
        // Whole days on the admin's clock: from the start of the first to the end of the last.
        valid_from: v.valid_from ? new Date(`${v.valid_from}T00:00:00`).toISOString() : null,
        valid_until: v.valid_until ? new Date(`${v.valid_until}T23:59:59`).toISOString() : null,
        ...(v.kind === "percent" ? { percent_off: Number(v.value) } : { amount_off_inr: Number(v.value) }),
      });
      toast.success("Coupon created"); setOpen(false); setV(NEW_COUPON); q.reload();
    } catch (e) { setErr(e instanceof Error ? e.message : "Could not create coupon"); }
  };
  return (
    <>
      <div className="mb-3 flex items-center justify-between gap-3">
        <p className="max-w-prose text-sm text-[var(--text-secondary)]">
          Owners type the code when they pay for Repsi. It takes money off that one payment, once per gym. Prices themselves don&apos;t change.
        </p>
        {canWrite && <Button size="sm" onClick={() => setOpen(true)}><Plus /> New coupon</Button>}
      </div>
      <DataTable rows={q.data} loading={q.loading} error={q.error} onRetry={q.reload} empty={{ title: "No coupons yet" }} columns={[
        { key: "code", header: "Code", render: (c: Coupon) => <span className="font-medium">{c.code}</span> },
        { key: "off", header: "Discount", render: (c: Coupon) => (c.percent_off ? `${c.percent_off}%` : fmtMoney(c.amount_off_inr)) },
        { key: "plans", header: "For", hideBelow: "lg", render: (c: Coupon) => (c.plan_codes?.length ? c.plan_codes.map((p) => plans.find((x) => x.code === p)?.name ?? p).join(", ") : "Every plan") },
        { key: "used", header: "Used", hideBelow: "sm", render: (c: Coupon) => <button type="button" className="underline underline-offset-4" onClick={() => setUses(c)}>{c.redeemed_count}{c.max_redemptions ? ` of ${c.max_redemptions}` : ""}</button> },
        { key: "until", header: "Dates", hideBelow: "md", render: (c: Coupon) => (c.valid_from || c.valid_until ? `${c.valid_from ? fmtDate(c.valid_from) : "Now"} to ${c.valid_until ? fmtDate(c.valid_until) : "no end"}` : "Any time") },
        { key: "active", header: "Active", render: (c: Coupon) => canWrite ? <Toggle label={`Toggle ${c.code}`} checked={c.is_active} onChange={(x) => sa.patch(`/superadmin/commerce/coupons/${c.id}`, { is_active: x }).then(() => { toast.success(x ? "Coupon on" : "Coupon off"); q.reload(); }).catch((e) => toast.error(e.message))} /> : <Badge tone={c.is_active ? "success" : "neutral"}>{c.is_active ? "yes" : "no"}</Badge> },
      ]} />
      <Modal open={open} onClose={() => setOpen(false)} title="New coupon" size="sm" footer={<><Button size="sm" variant="outline" onClick={() => setOpen(false)}>Cancel</Button><Button size="sm" disabled={v.code.trim().length < 3 || !v.value} onClick={create}>Create</Button></>}>
        <div className="space-y-3">
          <Field label="Code"><TextInput value={v.code} onChange={(e) => setV({ ...v, code: e.target.value.toUpperCase() })} /></Field>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Type"><Select value={v.kind} onChange={(e) => setV({ ...v, kind: e.target.value })}><option value="percent">Percent off</option><option value="amount">Rupees off</option></Select></Field>
            <Field label="Value"><TextInput type="number" min={1} value={v.value} onChange={(e) => setV({ ...v, value: e.target.value })} /></Field>
            <Field label="Starts"><TextInput type="date" value={v.valid_from} onChange={(e) => setV({ ...v, valid_from: e.target.value })} /></Field>
            <Field label="Ends"><TextInput type="date" value={v.valid_until} onChange={(e) => setV({ ...v, valid_until: e.target.value })} /></Field>
            <Field label="Total uses"><TextInput type="number" min={1} placeholder="No limit" value={v.max_redemptions} onChange={(e) => setV({ ...v, max_redemptions: e.target.value })} /></Field>
            <Field label="Works on"><Select value={v.plans[0] ?? ""} onChange={(e) => setV({ ...v, plans: e.target.value ? [e.target.value] : [] })}>
              <option value="">Every plan</option>
              {plans.map((p) => <option key={p.code} value={p.code}>{p.name}</option>)}
            </Select></Field>
          </div>
          <Field label="Note for your team"><TextInput value={v.description} onChange={(e) => setV({ ...v, description: e.target.value })} /></Field>
          {err && <p role="alert" className="text-xs text-[var(--error)]">{err}</p>}
        </div>
      </Modal>
      {uses && <CouponUses coupon={uses} onClose={() => setUses(null)} />}
    </>
  );
}

function CouponUses({ coupon, onClose }: { coupon: Coupon; onClose: () => void }) {
  const q = useAsync(() => sa.get<CouponUse[]>(`/superadmin/commerce/coupons/${coupon.id}/uses`), [coupon.id]);
  return (
    <Modal open onClose={onClose} title={`Who used ${coupon.code}`}>
      <DataTable rows={q.data?.map((u) => ({ ...u, id: u.workspace_id })) ?? null} loading={q.loading} error={q.error} onRetry={q.reload} empty={{ title: "Nobody has used it yet" }} columns={[
        { key: "gym", header: "Gym", render: (u) => u.gym_name },
        { key: "off", header: "Taken off", render: (u) => fmtMoney(u.discount_minor / 100) },
        { key: "at", header: "When", render: (u) => fmtDateTime(u.redeemed_at) },
      ]} />
    </Modal>
  );
}
