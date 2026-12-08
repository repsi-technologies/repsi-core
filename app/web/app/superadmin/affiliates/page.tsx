"use client";

import { useState } from "react";
import { Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, BarsChart, Card, DataTable, DateRange, ErrorBlock, Field, Modal, PageHeader, Select, StatCard, Tabs, TextArea, TextInput, Toggle,
  TrendChart, fmtMoney, fmtNum, isoDaysAgo, useAdmin, useAsync, useToast,
} from "@/components/superadmin/kit";

type Partner = { id: string; name: string; merchant: string; website_url?: string; tracking_tag?: string; commission_rate_pct?: number; contact_email?: string; is_active: boolean; notes?: string; products: number };
type Perf = {
  clicks: number; series: { date: string; value: number }[]; by_merchant: { merchant: string; clicks: number; conversions: number; commission: number }[];
  products: { id: string; title: string; merchant: string; category: string; clicks: number; conversions: number; commission: number; conversion_rate_pct: number | null }[]; note: string;
};
const BLANK = { name: "", merchant: "other", website_url: "", tracking_tag: "", commission_rate_pct: "", contact_email: "", notes: "", is_active: true };

export default function AffiliatesPage() {
  const { can } = useAdmin();
  const toast = useToast();
  const [tab, setTab] = useState<"performance" | "partners">("performance");
  const [range, setRange] = useState({ start: isoDaysAgo(29), end: isoDaysAgo(0) });
  const perf = useAsync(() => sa.get<Perf>("/superadmin/commerce/affiliates/performance", range), [range.start, range.end]);
  const partners = useAsync(() => sa.get<Partner[]>("/superadmin/commerce/affiliates/partners"), []);
  const [edit, setEdit] = useState<Partner | "new" | null>(null);
  const [v, setV] = useState<typeof BLANK>(BLANK);
  const [seed, setSeed] = useState<unknown>(null);
  const [err, setErr] = useState("");
  if (edit !== seed) {
    setSeed(edit); setErr("");
    const p = edit && edit !== "new" ? edit : null;
    setV(p ? { name: p.name, merchant: p.merchant, website_url: p.website_url ?? "", tracking_tag: p.tracking_tag ?? "", commission_rate_pct: p.commission_rate_pct?.toString() ?? "", contact_email: p.contact_email ?? "", notes: p.notes ?? "", is_active: p.is_active } : BLANK);
  }
  const save = async () => {
    setErr("");
    const body = { ...v, website_url: v.website_url || null, tracking_tag: v.tracking_tag || null, contact_email: v.contact_email || null, notes: v.notes || null, commission_rate_pct: v.commission_rate_pct === "" ? null : Number(v.commission_rate_pct) };
    try {
      if (edit === "new") await sa.post("/superadmin/commerce/affiliates/partners", body); else await sa.put(`/superadmin/commerce/affiliates/partners/${(edit as Partner).id}`, body);
      toast.success("Partner saved"); setEdit(null); partners.reload();
    } catch (e) { setErr(e instanceof Error ? e.message : "Could not save"); }
  };
  const d = perf.data;

  return (
    <div>
      <PageHeader title="Affiliates" description="Clicks are counted by REPSI. Orders and commission come from the partner dashboards and are entered on each product."
        actions={tab === "partners" ? can("shop.write") && <Button size="sm" onClick={() => setEdit("new")}><Plus /> Add partner</Button> : <DateRange start={range.start} end={range.end} onChange={(start, end) => setRange({ start, end })} />} />
      <Tabs value={tab} onChange={setTab} tabs={[{ id: "performance", label: "Performance" }, { id: "partners", label: "Partners", badge: partners.data?.length }]} />

      {tab === "performance" && (perf.error ? <ErrorBlock message={perf.error} onRetry={perf.reload} /> : (
        <>
          <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
            <StatCard loading={perf.loading && !d} label="Clicks" value={fmtNum(d?.clicks)} />
            {(d?.by_merchant ?? []).slice(0, 3).map((m) => <StatCard key={m.merchant} label={`${m.merchant} clicks`} value={fmtNum(m.clicks)} hint={`${fmtNum(m.conversions)} conversions · ${fmtMoney(m.commission)}`} />)}
          </div>
          <div className="mt-4 grid gap-4 lg:grid-cols-2">
            <Card title="Clicks per day"><TrendChart data={d?.series ?? []} /></Card>
            <Card title="Top products by clicks"><BarsChart data={(d?.products ?? []).slice(0, 8)} x="title" y="clicks" /></Card>
          </div>
          <div className="mt-4"><DataTable rows={d?.products ?? null} loading={perf.loading} empty={{ title: "No products yet" }} columns={[
            { key: "title", header: "Product" }, { key: "merchant", header: "Merchant", hideBelow: "sm" },
            { key: "clicks", header: "Clicks", render: (p) => fmtNum(p.clicks) }, { key: "conv", header: "Conversions", hideBelow: "md", render: (p) => fmtNum(p.conversions) },
            { key: "rate", header: "Rate", hideBelow: "md", render: (p) => (p.conversion_rate_pct === null ? "–" : `${p.conversion_rate_pct}%`) },
            { key: "comm", header: "Commission", hideBelow: "lg", render: (p) => fmtMoney(p.commission) },
          ]} rowKey={(p) => p.id} /></div>
          {d && <p className="mt-3 text-xs text-[var(--text-muted)]">{d.note}</p>}
        </>
      ))}

      {tab === "partners" && (
        <DataTable rows={partners.data} loading={partners.loading} error={partners.error} onRetry={partners.reload} empty={{ title: "No affiliate partners", description: "Add Amazon Associates, Nutrabay or another partner." }} columns={[
          { key: "name", header: "Partner", render: (p: Partner) => <div><div className="font-medium">{p.name}</div><div className="text-xs text-[var(--text-muted)]">{p.website_url ?? ""}</div></div> },
          { key: "merchant", header: "Merchant", hideBelow: "sm", render: (p: Partner) => <span className="capitalize">{p.merchant}</span> },
          { key: "rate", header: "Commission", hideBelow: "md", render: (p: Partner) => (p.commission_rate_pct != null ? `${p.commission_rate_pct}%` : "–") },
          { key: "products", header: "Products", hideBelow: "md", render: (p: Partner) => p.products },
          { key: "active", header: "Status", render: (p: Partner) => <Badge tone={p.is_active ? "success" : "neutral"}>{p.is_active ? "active" : "inactive"}</Badge> },
          { key: "edit", header: "", render: (p: Partner) => can("shop.write") && <Button size="sm" variant="outline" onClick={() => setEdit(p)}>Edit</Button> },
        ]} />
      )}

      <Modal open={!!edit} onClose={() => setEdit(null)} title={edit === "new" ? "Add partner" : "Edit partner"} footer={<><Button size="sm" variant="outline" onClick={() => setEdit(null)}>Cancel</Button><Button size="sm" disabled={!v.name} onClick={save}>Save</Button></>}>
        <div className="grid gap-3 sm:grid-cols-2">
          <Field label="Name"><TextInput value={v.name} onChange={(e) => setV({ ...v, name: e.target.value })} /></Field>
          <Field label="Merchant"><Select value={v.merchant} onChange={(e) => setV({ ...v, merchant: e.target.value })}><option value="amazon">Amazon</option><option value="nutrabay">Nutrabay</option><option value="other">Other</option></Select></Field>
          <Field label="Website (https)"><TextInput value={v.website_url} onChange={(e) => setV({ ...v, website_url: e.target.value })} /></Field>
          <Field label="Tracking tag"><TextInput value={v.tracking_tag} onChange={(e) => setV({ ...v, tracking_tag: e.target.value })} /></Field>
          <Field label="Commission %"><TextInput type="number" value={v.commission_rate_pct} onChange={(e) => setV({ ...v, commission_rate_pct: e.target.value })} /></Field>
          <Field label="Contact email"><TextInput type="email" value={v.contact_email} onChange={(e) => setV({ ...v, contact_email: e.target.value })} /></Field>
          <Field label="Notes" className="sm:col-span-2"><TextArea value={v.notes} onChange={(e) => setV({ ...v, notes: e.target.value })} className="min-h-[64px]" /></Field>
          <label className="flex items-center gap-2 text-sm"><Toggle label="Active" checked={v.is_active} onChange={(x) => setV({ ...v, is_active: x })} /> Active</label>
        </div>
        {err && <p role="alert" className="mt-3 text-xs text-[var(--error)]">{err}</p>}
      </Modal>
    </div>
  );
}
