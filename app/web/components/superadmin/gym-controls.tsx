"use client";

/** One gym from outside: its tools, its public website, its Repsi payments and the people in it. */
import { useState } from "react";
import { Button } from "@/components/ui/button";
import { formatMoney } from "@/lib/saas-billing";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, ConfirmDialog, DataTable, EmptyBlock, ErrorBlock, Field, Modal, Pager, SkeletonRows, StatusBadge, TextArea, TextInput, Toggle,
  fmtDate, fmtDateTime, useAdmin, useAsync, useToast,
} from "@/components/superadmin/kit";

// ─── Tools ───────────────────────────────────────────────────────────────

type Tool = { key: string; label: string; on: boolean; why: "gym_only" | "blocked" | "not_released" | null; reason: string | null; since: string | null };
type ToolLog = { tool: string; reason: string; turned_off_at: string; turned_off_by?: string; turned_on_at: string | null; turned_on_by?: string; note?: string };

export function GymTools({ gymId, gymName }: { gymId: string; gymName: string }) {
  const { can } = useAdmin();
  const toast = useToast();
  const q = useAsync(() => sa.get<{ kind: string; tools: Tool[]; history: ToolLog[] }>(`/superadmin/gym-ops/${gymId}/tools`), [gymId]);
  const [pick, setPick] = useState<Tool | null>(null);
  if (q.error) return <ErrorBlock message={q.error} onRetry={q.reload} />;
  if (!q.data) return <SkeletonRows rows={6} />;
  const why = (t: Tool) =>
    t.why === "blocked" ? `Turned off on ${fmtDate(t.since)}: ${t.reason}`
      : t.why === "not_released" ? "Not released to this gym yet. Change that under Features."
        : t.why === "gym_only" ? "Coaching spaces never have this tool."
          : null;
  return (
    <div className="grid items-start gap-4 lg:grid-cols-2">
      <Card title="What this gym can use">
        <p className="mb-3 text-sm text-[var(--text-secondary)]">
          Turning a tool off hides nothing they have saved. The owner sees “Turned off by Repsi”, your reason and how to get in touch.
        </p>
        <ul className="divide-y divide-[var(--border)]">
          {q.data.tools.map((t) => (
            <li key={t.key} className="flex items-center justify-between gap-4 py-2.5">
              <div className="min-w-0">
                <p className="text-sm font-medium">{t.label}</p>
                {!t.on && <p className="text-xs text-[var(--text-secondary)]">{why(t)}</p>}
              </div>
              <Toggle label={`${t.label} for ${gymName}`} checked={t.on} disabled={!can("gyms.write") || (!t.on && t.why !== "blocked")} onChange={() => setPick(t)} />
            </li>
          ))}
        </ul>
      </Card>
      <Card title="Changes">
        {q.data.history.length === 0 ? <EmptyBlock title="No tool has been turned off for this gym" /> : (
          <ul className="space-y-3 text-sm">
            {q.data.history.map((h, i) => (
              <li key={i}>
                <p><span className="font-medium">{h.tool}</span> off since {fmtDateTime(h.turned_off_at)}{h.turned_off_by && ` by ${h.turned_off_by}`}. {h.reason}</p>
                {h.turned_on_at && <p className="text-[var(--text-secondary)]">On again {fmtDateTime(h.turned_on_at)}{h.turned_on_by && ` by ${h.turned_on_by}`}. {h.note}</p>}
              </li>
            ))}
          </ul>
        )}
      </Card>
      <ConfirmDialog open={!!pick} onClose={() => setPick(null)} askReason reasonRequired destructive={!!pick?.on}
        title={pick?.on ? `Turn off ${pick.label}?` : `Turn on ${pick?.label}?`} confirmLabel={pick?.on ? "Turn off" : "Turn on"}
        description={pick?.on ? `${gymName} can't use it from now on. The owner sees the reason you write here.` : `${gymName} can use it again straight away.`}
        onConfirm={async (v) => {
          await sa.put(`/superadmin/gym-ops/${gymId}/tools/${pick!.key}`, { enabled: !pick!.on, reason: v.reason });
          toast.success(`${pick!.label} is ${pick!.on ? "off" : "on"}`);
          q.reload();
        }} />
    </div>
  );
}

// ─── Website ─────────────────────────────────────────────────────────────

type Site = { exists: boolean; address: string; title?: string; published: boolean; published_at?: string; blocked: boolean; blocked_at?: string; blocked_reason?: string; in_plan: boolean; tool_off: boolean; live: boolean };
type SiteAction = "block" | "restore" | "launch" | "take_down";
const SITE_ACTIONS: Record<SiteAction, { label: string; title: string; text: string; done: string; destructive?: boolean }> = {
  block: { label: "Block website", title: "Block this website?", text: "Visitors can't open it and the owner can't publish it. The gym's app and check-in keep working.", done: "Website blocked", destructive: true },
  restore: { label: "Restore website", title: "Restore this website?", text: "It goes back to how it was before the block.", done: "Website restored" },
  launch: { label: "Launch website", title: "Launch this website for the gym?", text: "Everyone can open it with what the owner has filled in so far.", done: "Website is live" },
  take_down: { label: "Take down", title: "Take this website down?", text: "It becomes a draft. The owner can publish it again.", done: "Website is a draft again", destructive: true },
};

export function GymWebsitePanel({ gymId }: { gymId: string }) {
  const { can } = useAdmin();
  const toast = useToast();
  const q = useAsync(() => sa.get<Site>(`/superadmin/gym-ops/${gymId}/website`), [gymId]);
  const [act, setAct] = useState<SiteAction | null>(null);
  if (q.error) return <ErrorBlock message={q.error} onRetry={q.reload} />;
  const s = q.data;
  if (!s) return <SkeletonRows rows={3} />;
  const actions: SiteAction[] = s.blocked ? ["restore"] : [s.published ? "take_down" : "launch", "block"];
  return (
    <Card title="Public website">
      <div className="flex flex-wrap items-center gap-2">
        <span className="font-medium">repsi.app/{s.address}</span>
        <Badge tone={s.live ? "success" : s.blocked ? "error" : "neutral"}>{s.live ? "live" : s.blocked ? "blocked" : s.published ? "not showing" : "draft"}</Badge>
        {s.live && <a href={`/site/${s.address}`} target="_blank" rel="noreferrer" className="text-sm underline underline-offset-4">Open it</a>}
      </div>
      <ul className="mt-3 space-y-1 text-sm text-[var(--text-secondary)]">
        {s.blocked && <li>Blocked on {fmtDate(s.blocked_at)}: {s.blocked_reason}</li>}
        {s.published && <li>Published on {fmtDate(s.published_at)}</li>}
        {!s.in_plan && <li>The gym&apos;s plan doesn&apos;t include a website, so it can&apos;t go live.</li>}
        {s.tool_off && <li>The website tool is off for this gym. Turn it on under Tools first.</li>}
        {!s.exists && <li>The owner hasn&apos;t started a website yet.</li>}
      </ul>
      {can("gyms.write") && (
        <div className="mt-4 flex flex-wrap gap-2">
          {actions.map((a) => (
            <Button key={a} size="sm" variant={SITE_ACTIONS[a].destructive ? "outline" : "default"} disabled={a === "launch" && (!s.in_plan || s.tool_off)} onClick={() => setAct(a)}>
              {SITE_ACTIONS[a].label}
            </Button>
          ))}
        </div>
      )}
      <ConfirmDialog open={!!act} onClose={() => setAct(null)} askReason reasonRequired destructive={!!act && SITE_ACTIONS[act].destructive}
        title={act ? SITE_ACTIONS[act].title : ""} description={act ? SITE_ACTIONS[act].text : ""} confirmLabel={act ? SITE_ACTIONS[act].label : ""}
        onConfirm={async (v) => {
          await sa.post(`/superadmin/gym-ops/${gymId}/website`, { action: act, reason: v.reason });
          toast.success(SITE_ACTIONS[act!].done);
          q.reload();
        }} />
    </Card>
  );
}

// ─── Payments to Repsi ───────────────────────────────────────────────────

type Order = { order_ref: string; kind: string; status: string; amount_minor: number; currency: string; coupon_code?: string; discount_minor?: number; line_items: { name: string }[]; refunded_minor: number; needs_review: boolean; paid_at?: string; created_at: string };

export function GymPayments({ gymId }: { gymId: string }) {
  const { can } = useAdmin();
  const toast = useToast();
  const q = useAsync(() => sa.get<Order[]>(`/superadmin/gym-ops/${gymId}/orders`), [gymId]);
  const [pick, setPick] = useState<Order | null>(null);
  const [amount, setAmount] = useState("");
  const [reference, setReference] = useState("");
  const open = (o: Order) => { setPick(o); setAmount(String((o.amount_minor - o.refunded_minor) / 100)); setReference(""); };
  return (
    <>
      <p className="mb-3 text-sm text-[var(--text-secondary)]">What this gym paid Repsi. A payment is never edited or erased: a refund is added next to it.</p>
      <DataTable rows={q.data?.map((o) => ({ ...o, id: o.order_ref })) ?? null} loading={q.loading} error={q.error} onRetry={q.reload} empty={{ title: "No payments yet" }} columns={[
        { key: "for", header: "For", render: (o) => <>{o.line_items.filter((l) => !l.name.startsWith("Coupon ")).map((l) => l.name).join(", ") || o.kind} {o.needs_review && <Badge tone="warning">check this one</Badge>}</> },
        { key: "amount", header: "Paid", render: (o) => <span className="tabular-nums">{formatMoney(o.amount_minor, o.currency)}{!!o.refunded_minor && <span className="block text-xs text-[var(--text-secondary)]">{formatMoney(o.refunded_minor, o.currency)} given back</span>}</span> },
        { key: "coupon", header: "Coupon", hideBelow: "md", render: (o) => (o.coupon_code ? `${o.coupon_code} (${formatMoney(o.discount_minor ?? 0, o.currency)} off)` : "–") },
        { key: "date", header: "Date", hideBelow: "sm", render: (o) => fmtDate(o.paid_at ?? o.created_at) },
        { key: "status", header: "Status", render: (o) => <StatusBadge status={o.status} /> },
        { key: "act", header: "", render: (o) => can("billing.write") && o.status === "paid" && o.refunded_minor < o.amount_minor && <Button size="sm" variant="outline" onClick={() => open(o)}>Record refund</Button> },
      ]} />
      <ConfirmDialog open={!!pick} onClose={() => setPick(null)} askReason reasonRequired title="Record a refund" confirmLabel="Record refund"
        description={
          <div className="space-y-3">
            <p>This writes down money you have already sent back from the payment provider or the bank. It doesn&apos;t send any money.</p>
            <Field label="Amount given back (₹)"><TextInput type="number" min={1} step="0.01" value={amount} onChange={(e) => setAmount(e.target.value)} /></Field>
            <Field label="Refund reference"><TextInput value={reference} onChange={(e) => setReference(e.target.value)} /></Field>
          </div>
        }
        onConfirm={async (v) => {
          if (!(Number(amount) > 0)) throw new Error("Enter the amount given back.");
          if (reference.trim().length < 3) throw new Error("Enter the refund reference from the provider or bank.");
          await sa.post(`/superadmin/gym-ops/${gymId}/orders/${encodeURIComponent(pick!.order_ref)}/refund`, { amount: Number(amount), reference: reference.trim(), reason: v.reason });
          toast.success("Refund recorded");
          q.reload();
        }} />
    </>
  );
}

// ─── Members and trainers ────────────────────────────────────────────────

type Kind = "members" | "trainers";
type Person = { id: string; name: string; email?: string; phone?: string; status: string; plan?: string; specialization?: string };

export function GymPeople({ gymId, kind }: { gymId: string; kind: Kind }) {
  const { can } = useAdmin();
  const [offset, setOffset] = useState(0);
  const [qs, setQs] = useState("");
  const [edit, setEdit] = useState<Person | null>(null);
  const list = useAsync(() => sa.page<Person>(`/superadmin/gym-ops/${gymId}/people`, { kind, q: qs, limit: 25, offset }), [gymId, kind, qs, offset]);
  return (
    <>
      {kind === "members" && <div className="mb-3 max-w-xs"><TextInput aria-label="Search members" placeholder="Search members" value={qs} onChange={(e) => { setQs(e.target.value); setOffset(0); }} /></div>}
      <DataTable rows={list.data?.data ?? null} loading={list.loading} error={list.error} onRetry={list.reload} empty={{ title: `No ${kind}` }} columns={[
        { key: "name", header: "Name" }, { key: "email", header: "Email", hideBelow: "sm" },
        { key: "plan", header: kind === "members" ? "Plan" : "Specialisation", hideBelow: "md", render: (p) => p.plan ?? p.specialization ?? "–" },
        { key: "status", header: "Status", render: (p) => <StatusBadge status={p.status} /> },
        { key: "act", header: "", render: (p) => can("gyms.write") && <Button size="sm" variant="outline" onClick={() => setEdit(p)}>Edit</Button> },
      ]} />
      <Pager total={list.data?.total ?? null} limit={25} offset={offset} onChange={setOffset} />
      {edit && <EditPerson key={edit.id} gymId={gymId} kind={kind} p={edit} onClose={() => setEdit(null)} onDone={() => { setEdit(null); list.reload(); }} />}
    </>
  );
}

function EditPerson({ gymId, kind, p, onClose, onDone }: { gymId: string; kind: Kind; p: Person; onClose: () => void; onDone: () => void }) {
  const toast = useToast();
  const [first, ...rest] = p.name.split(" ");
  const start: Record<string, string> = kind === "members"
    ? { first_name: first, last_name: rest.join(" "), email: p.email ?? "", phone: p.phone ?? "" }
    : { name: p.name, email: p.email ?? "", phone: p.phone ?? "", specialization: p.specialization ?? "" };
  const LABELS: Record<string, string> = { first_name: "First name", last_name: "Last name", name: "Name", email: "Email", phone: "Phone", specialization: "Specialisation" };
  const [v, setV] = useState(start);
  const [reason, setReason] = useState("");
  const [err, setErr] = useState("");
  const [busy, setBusy] = useState(false);
  const changed = Object.fromEntries(Object.entries(v).filter(([k, x]) => x.trim() && x.trim() !== start[k]));
  const save = async () => {
    setBusy(true);
    setErr("");
    try {
      await sa.patch(`/superadmin/gym-ops/${gymId}/people/${kind}/${p.id}`, { ...changed, reason });
      toast.success("Details updated");
      onDone();
    } catch (e) {
      setErr(e instanceof Error ? e.message : "Could not save");
      setBusy(false);
    }
  };
  return (
    <Modal open onClose={onClose} title={`Edit ${p.name}`} size="sm" footer={<>
      <Button size="sm" variant="outline" onClick={onClose}>Cancel</Button>
      <Button size="sm" loading={busy} disabled={!Object.keys(changed).length || reason.trim().length < 3} onClick={save}>Save</Button>
    </>}>
      <div className="space-y-3">
        {Object.keys(start).map((k) => <Field key={k} label={LABELS[k]}><TextInput value={v[k]} onChange={(e) => setV({ ...v, [k]: e.target.value })} /></Field>)}
        <Field label="Reason (required)"><TextArea value={reason} onChange={(e) => setReason(e.target.value)} className="min-h-[64px]" /></Field>
        <p className="text-xs text-[var(--text-secondary)]">This changes the gym&apos;s record. The email or phone they sign in with is changed under Users.</p>
        {err && <p role="alert" className="text-xs text-[var(--error)]">{err}</p>}
      </div>
    </Modal>
  );
}
