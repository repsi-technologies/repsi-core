"use client";

import { useState } from "react";
import { Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import { parseProducts } from "@/lib/shop-import";
import {
  Badge, Card, ConfirmDialog, DataTable, EmptyBlock, Field, Modal, PageHeader, Select, StatusBadge, Tabs, TextArea, TextInput, Toggle,
  fmtNum, useAdmin, useAsync, useToast,
} from "@/components/superadmin/kit";

type Offer = {
  id: string; partner_name: string; title: string; description?: string; category: string; image_url?: string; destination_url: string;
  price_label?: string; coupon_code?: string; disclosure: string; rank: number; is_active: boolean; merchant: string; is_featured: boolean;
  approval_status: string; partner_id?: string; goal_tags: string[]; clicks?: number; conversions?: number; commission_total?: number;
  rating?: number; rating_count?: number;
};
type Pending = { id: string; title: string; partner_name: string; merchant: string; category: string; destination_url: string; submitted_by?: string; created_at: string };
type Cat = { name: string; builtin: boolean; products: number };
type Partner = { id: string; name: string };

const EMPTY = { partner_name: "", title: "", description: "", category: "supplements", merchant: "other", destination_url: "https://", image_url: "", price_label: "", coupon_code: "", rank: 100, is_active: true, is_featured: false, goal_tags: "", partner_id: "", conversions: 0, commission_total: 0 };

export default function ShopPage() {
  const { can } = useAdmin();
  const toast = useToast();
  const [tab, setTab] = useState<"products" | "approvals" | "categories">("products");
  const offers = useAsync(() => sa.get<Offer[]>("/shop/admin/offers"), []);
  const pending = useAsync(() => sa.get<Pending[]>("/superadmin/commerce/shop/pending"), []);
  const cats = useAsync(() => sa.get<Cat[]>("/superadmin/commerce/shop/categories"), []);
  const partners = useAsync(() => sa.get<Partner[]>("/superadmin/commerce/affiliates/partners"), []);
  const [edit, setEdit] = useState<Offer | "new" | null>(null);
  const [many, setMany] = useState(false);
  const [reject, setReject] = useState<Pending | null>(null);
  const [newCat, setNewCat] = useState("");

  const refresh = () => { offers.reload(); pending.reload(); cats.reload(); };
  const run = (fn: () => Promise<unknown>, ok: string) => fn().then(() => { toast.success(ok); refresh(); }).catch((e) => toast.error(e instanceof Error ? e.message : "Failed"));

  return (
    <div>
      <PageHeader title="REPSI Shop" description="Sponsored products shown to members. New and edited products from admins without approval rights wait for review before they go live."
        actions={can("shop.write") && <><Button size="sm" variant="outline" onClick={() => setMany(true)}>Add many</Button><Button size="sm" onClick={() => setEdit("new")}><Plus /> Add product</Button></>} />
      <Tabs value={tab} onChange={setTab} tabs={[{ id: "products", label: "Products", badge: offers.data?.length }, { id: "approvals", label: "Approvals", badge: pending.data?.length }, { id: "categories", label: "Categories" }]} />

      {tab === "products" && (
        <DataTable rows={offers.data} loading={offers.loading} error={offers.error} onRetry={offers.reload} empty={{ title: "No products yet", description: "Add the first sponsored product." }}
          columns={[
            { key: "title", header: "Product", render: (o: Offer) => <div className="min-w-0"><div className="font-medium truncate">{o.title}</div><div className="text-xs text-[var(--text-muted)]">{o.partner_name} · {o.category}</div></div> },
            { key: "merchant", header: "Merchant", hideBelow: "md", render: (o: Offer) => <span className="capitalize">{o.merchant}</span> },
            { key: "clicks", header: "Clicks", hideBelow: "md", render: (o: Offer) => fmtNum(o.clicks) },
            { key: "approval", header: "Approval", render: (o: Offer) => <StatusBadge status={o.approval_status} /> },
            { key: "live", header: "Live", render: (o: Offer) => can("shop.write") ? <Toggle label={`Show ${o.title}`} checked={o.is_active} disabled={o.approval_status !== "approved"} onChange={(v) => run(() => sa.patch(`/superadmin/commerce/shop/offers/${o.id}/merchandising`, { is_active: v }), v ? "Product is live" : "Product hidden")} /> : <Badge tone={o.is_active ? "success" : "neutral"}>{o.is_active ? "live" : "hidden"}</Badge> },
            { key: "feat", header: "Featured", hideBelow: "lg", render: (o: Offer) => can("shop.write") ? <Toggle label={`Feature ${o.title}`} checked={o.is_featured} onChange={(v) => run(() => sa.patch(`/superadmin/commerce/shop/offers/${o.id}/merchandising`, { is_featured: v }), v ? "Featured" : "Unfeatured")} /> : null },
            { key: "edit", header: "", render: (o: Offer) => can("shop.write") && <Button size="sm" variant="outline" onClick={() => setEdit(o)}>Edit</Button> },
          ]} />
      )}

      {tab === "approvals" && (pending.data?.length === 0 ? <EmptyBlock title="Nothing waiting for approval" /> : (
        <DataTable rows={pending.data} loading={pending.loading} error={pending.error} onRetry={pending.reload} columns={[
          { key: "title", header: "Product", render: (p: Pending) => <div><div className="font-medium">{p.title}</div><div className="text-xs text-[var(--text-muted)]">{p.partner_name} · {p.category}</div></div> },
          { key: "by", header: "Submitted by", hideBelow: "sm", render: (p: Pending) => p.submitted_by ?? "–" },
          { key: "url", header: "Link", hideBelow: "md", render: (p: Pending) => <a className="text-[var(--primary-dark)] underline" href={p.destination_url} target="_blank" rel="noopener noreferrer">Open</a> },
          { key: "act", header: "", render: (p: Pending) => can("shop.approve") ? (
            <div className="flex justify-end gap-1.5"><Button size="sm" onClick={() => run(() => sa.post(`/superadmin/commerce/shop/offers/${p.id}/review`, { decision: "approve" }), "Product approved")}>Approve</Button><Button size="sm" variant="destructive" onClick={() => setReject(p)}>Reject</Button></div>
          ) : <span className="text-xs text-[var(--text-muted)]">Needs shop.approve</span> },
        ]} />
      ))}

      {tab === "categories" && (
        <div className="grid gap-4 lg:grid-cols-2">
          <Card title="Categories">
            <ul className="divide-y divide-[var(--border)] text-sm">
              {(cats.data ?? []).map((c) => (
                <li key={c.name} className="flex items-center justify-between py-2"><span className="capitalize">{c.name.replace(/_/g, " ")} <span className="text-xs text-[var(--text-muted)]">· {c.products} products</span></span>
                  {c.builtin ? <Badge>built-in</Badge> : can("shop.write") && <Button size="sm" variant="ghost" onClick={() => run(() => sa.del(`/superadmin/commerce/shop/categories/${c.name}`), "Category removed")}>Remove</Button>}</li>
              ))}
            </ul>
          </Card>
          {can("shop.write") && (
            <Card title="Add a category">
              <Field label="Name" hint="Lowercase letters, numbers and underscores."><TextInput value={newCat} onChange={(e) => setNewCat(e.target.value.toLowerCase())} /></Field>
              <Button className="mt-3" size="sm" disabled={newCat.length < 2} onClick={() => run(() => sa.post("/superadmin/commerce/shop/categories", { name: newCat }).then(() => setNewCat("")), "Category added")}>Add category</Button>
            </Card>
          )}
        </div>
      )}

      <ProductForm target={edit} cats={cats.data ?? []} partners={partners.data ?? []} onClose={() => setEdit(null)} onDone={() => { setEdit(null); refresh(); }} />
      {many && <AddMany onClose={() => setMany(false)} onDone={(message) => { setMany(false); toast.success(message); refresh(); }} />}
      <ConfirmDialog open={!!reject} onClose={() => setReject(null)} destructive askReason reasonRequired title={`Reject ${reject?.title}?`} confirmLabel="Reject product"
        onConfirm={(v) => run(() => sa.post(`/superadmin/commerce/shop/offers/${reject!.id}/review`, { decision: "reject", reason: v.reason }), "Product rejected")} />
    </div>
  );
}

function AddMany({ onClose, onDone }: { onClose: () => void; onDone: (message: string) => void }) {
  const [text, setText] = useState("");
  const [merchant, setMerchant] = useState("nutrabay");
  const [err, setErr] = useState("");
  const [busy, setBusy] = useState(false);
  const { items, problems } = parseProducts(text, merchant);
  const save = async () => {
    setBusy(true); setErr("");
    let added = 0, there = 0;
    try {
      for (let i = 0; i < items.length; i += 200) {
        const r = await sa.post<{ added: number; already_there: number }>("/shop/admin/offers/bulk", { items: items.slice(i, i + 200) });
        added += r.added; there += r.already_there;
      }
      onDone(`${added} added${there ? `, ${there} already in the shop` : ""}`);
    } catch (e) { setErr(`${added ? `${added} were added before this stopped. ` : ""}${e instanceof Error ? e.message : "Could not save"}`); } finally { setBusy(false); }
  };
  return (
    <Modal open onClose={onClose} title="Add many products" size="lg" footer={<><Button size="sm" variant="outline" onClick={onClose}>Cancel</Button><Button size="sm" loading={busy} disabled={!items.length || problems.length > 0} onClick={save}>{items.length ? `Add ${items.length} products` : "Add products"}</Button></>}>
      <div className="grid gap-3">
        <Field label="Store"><Select value={merchant} onChange={(e) => setMerchant(e.target.value)}><option value="nutrabay">Nutrabay</option><option value="amazon">Amazon</option><option value="other">Other</option></Select></Field>
        <Field label="Products" hint="Copy the rows from your sheet, with the heading row. Needed: title, link. Optional: brand, category, price, image, description, coupon, rating, goals. Use your own affiliate links, or no commission is counted.">
          <TextArea rows={10} value={text} onChange={(e) => setText(e.target.value)} placeholder={"title\tbrand\tcategory\tprice\tlink\timage"} /></Field>
      </div>
      {problems.length > 0 && <ul role="alert" className="mt-3 list-disc pl-5 text-xs text-[var(--error)]">{problems.slice(0, 8).map((p) => <li key={p}>{p}</li>)}{problems.length > 8 && <li>and {problems.length - 8} more</li>}</ul>}
      {err && <p role="alert" className="mt-3 text-xs text-[var(--error)]">{err}</p>}
    </Modal>
  );
}

function ProductForm({ target, cats, partners, onClose, onDone }: { target: Offer | "new" | null; cats: Cat[]; partners: Partner[]; onClose: () => void; onDone: () => void }) {
  const toast = useToast();
  const [v, setV] = useState<typeof EMPTY>(EMPTY);
  const [err, setErr] = useState("");
  const [busy, setBusy] = useState(false);
  const [seed, setSeed] = useState<unknown>(null);
  if (target !== seed) {
    setSeed(target); setErr("");
    const o = target && target !== "new" ? target : null;
    setV(o ? { ...EMPTY, ...o, description: o.description ?? "", image_url: o.image_url ?? "", price_label: o.price_label ?? "", coupon_code: o.coupon_code ?? "", goal_tags: o.goal_tags.join(","), partner_id: o.partner_id ?? "", conversions: o.conversions ?? 0, commission_total: o.commission_total ?? 0 } : EMPTY);
  }
  const set = (k: keyof typeof EMPTY, val: string | number | boolean) => setV({ ...v, [k]: val });
  const save = async () => {
    setBusy(true); setErr("");
    const body = { ...v, description: v.description || null, image_url: v.image_url || null, price_label: v.price_label || null, coupon_code: v.coupon_code || null, partner_id: v.partner_id || null, goal_tags: v.goal_tags || null, rank: Number(v.rank), conversions: Number(v.conversions), commission_total: Number(v.commission_total) };
    try {
      if (target === "new") await sa.post("/shop/admin/offers", body); else await sa.put(`/shop/admin/offers/${(target as Offer).id}`, body);
      toast.success(target === "new" ? "Product saved" : "Product updated"); onDone();
    } catch (e) { setErr(e instanceof Error ? e.message : "Could not save"); } finally { setBusy(false); }
  };
  return (
    <Modal open={!!target} onClose={onClose} title={target === "new" ? "Add product" : "Edit product"} size="lg" footer={<><Button size="sm" variant="outline" onClick={onClose}>Cancel</Button><Button size="sm" loading={busy} disabled={!v.title || !v.partner_name} onClick={save}>Save product</Button></>}>
      <div className="grid gap-3 sm:grid-cols-2">
        <Field label="Title"><TextInput value={v.title} onChange={(e) => set("title", e.target.value)} /></Field>
        <Field label="Brand / partner name"><TextInput value={v.partner_name} onChange={(e) => set("partner_name", e.target.value)} /></Field>
        <Field label="Category"><Select value={v.category} onChange={(e) => set("category", e.target.value)}>{cats.map((c) => <option key={c.name} value={c.name}>{c.name.replace(/_/g, " ")}</option>)}</Select></Field>
        <Field label="Merchant"><Select value={v.merchant} onChange={(e) => set("merchant", e.target.value)}><option value="amazon">Amazon</option><option value="nutrabay">Nutrabay</option><option value="other">Other</option></Select></Field>
        <Field label="Affiliate partner"><Select value={v.partner_id} onChange={(e) => set("partner_id", e.target.value)}><option value="">None</option>{partners.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}</Select></Field>
        <Field label="Price label"><TextInput value={v.price_label} onChange={(e) => set("price_label", e.target.value)} placeholder="₹1,299" /></Field>
        <Field label="Affiliate link (https)" className="sm:col-span-2"><TextInput value={v.destination_url} onChange={(e) => set("destination_url", e.target.value)} /></Field>
        <Field label="Image URL (https)" className="sm:col-span-2"><TextInput value={v.image_url} onChange={(e) => set("image_url", e.target.value)} /></Field>
        <Field label="Description" className="sm:col-span-2"><TextArea value={v.description} onChange={(e) => set("description", e.target.value)} /></Field>
        <Field label="Coupon code"><TextInput value={v.coupon_code} onChange={(e) => set("coupon_code", e.target.value)} /></Field>
        <Field label="Goal tags" hint="Comma separated, used for recommendations."><TextInput value={v.goal_tags} onChange={(e) => set("goal_tags", e.target.value)} /></Field>
        <Field label="Rank (lower shows first)"><TextInput type="number" value={v.rank} onChange={(e) => set("rank", e.target.value)} /></Field>
        <div className="flex items-end gap-6 pb-1 text-sm"><label className="flex items-center gap-2"><Toggle label="Featured" checked={v.is_featured} onChange={(x) => set("is_featured", x)} /> Featured</label><label className="flex items-center gap-2"><Toggle label="Visible" checked={v.is_active} onChange={(x) => set("is_active", x)} /> Visible</label></div>
        <Field label="Conversions (from partner dashboard)"><TextInput type="number" value={v.conversions} onChange={(e) => set("conversions", e.target.value)} /></Field>
        <Field label="Commission earned (INR)"><TextInput type="number" value={v.commission_total} onChange={(e) => set("commission_total", e.target.value)} /></Field>
      </div>
      {err && <p role="alert" className="mt-3 text-xs text-[var(--error)]">{err}</p>}
    </Modal>
  );
}
