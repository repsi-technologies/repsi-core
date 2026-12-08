"use client";

/** Shared composer, campaign list, delivery history and templates for the Email Center and Notifications pages. */
import { useEffect, useState } from "react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, ConfirmDialog, DataTable, EmptyBlock, Field, Modal, PageHeader, Pager, Select, StatCard, StatusBadge, Tabs, TextArea, TextInput,
  fmtDateTime, fmtNum, useAdmin, useAsync, useDebounced, useToast,
} from "@/components/superadmin/kit";

type Kind = "email" | "notification";
type Meta = { categories: string[]; audience_kinds: string[]; segments: Record<string, string>; email_configured: boolean; push_configured: boolean; limits: { recipients_per_hour: number; campaigns_per_hour: number } };
type Campaign = { id: string; kind: Kind; category: string; title: string; body: string; channels: string[]; status: string; scheduled_at?: string; created_at: string; completed_at?: string; recipient_count: number; sent_count: number; failed_count: number; skipped_count: number; click_count: number; sender?: string };
type Template = { id: string; name: string; channel: string; category: string; subject?: string; body: string };
type Hist = { id: string; campaign_id: string; recipient?: string; subject: string; category: string; status: string; error?: string; sent_at?: string; queued_at: string; clicked_at?: string; sender?: string };
type Detail = Campaign & { breakdown: Record<string, number>; recipients: { id: string; email?: string; channel: string; status: string; error?: string; sent_at?: string }[] };

const AUD_LABEL: Record<string, string> = {
  all_users: "All users", gym_owners: "Gym owners", individual_users: "Individual users", active_users: "Active users", inactive_users: "Inactive users",
  trial_owners: "Owners on trial", expiring_subscriptions: "Owners with expiring subscription", selected: "Selected users", workspace: "One gym's people", segment: "Monitoring segment",
};
const LIMIT = 25;

export function CommsCenter({ kind }: { kind: Kind }) {
  const { can } = useAdmin();
  const [tab, setTab] = useState<"compose" | "campaigns" | "history" | "templates">(can("comms.send") ? "compose" : "campaigns");
  const meta = useAsync(() => sa.get<Meta>("/superadmin/comms/meta"), []);
  const isEmail = kind === "email";
  return (
    <div>
      <PageHeader
        title={isEmail ? "Email Center" : "Notifications"}
        description={isEmail ? "Send announcements and campaigns to users. Promotional email only reaches people who opted in, and every email carries an unsubscribe link." : "Send in-app notifications and push messages to users. They appear in the app's notification bell."}
      />
      {meta.data && isEmail && !meta.data.email_configured && (
        <p className="mb-4 rounded-md bg-[var(--warning-soft)] p-3 text-sm text-[var(--warning)]" role="status">Email delivery is not configured (SMTP settings are missing on the server). Emails will be recorded as failed rather than pretending to send.</p>
      )}
      {meta.data && !isEmail && !meta.data.push_configured && (
        <p className="mb-4 rounded-md bg-[var(--info-soft)] p-3 text-sm text-[var(--info)]" role="status">Push delivery is not configured on the server; in-app notifications still work.</p>
      )}
      <Tabs value={tab} onChange={setTab} tabs={[
        ...(can("comms.send") ? [{ id: "compose" as const, label: "Compose" }] : []),
        { id: "campaigns", label: "Campaigns" }, { id: "history", label: "Delivery history" },
        ...(isEmail ? [{ id: "templates" as const, label: "Templates" }] : []),
      ]} />
      {tab === "compose" && meta.data && <Composer kind={kind} meta={meta.data} onSent={() => setTab("campaigns")} />}
      {tab === "campaigns" && <Campaigns kind={kind} />}
      {tab === "history" && <History kind={kind} />}
      {tab === "templates" && <Templates canWrite={can("comms.send")} />}
    </div>
  );
}

function Composer({ kind, meta, onSent }: { kind: Kind; meta: Meta; onSent: () => void }) {
  const toast = useToast();
  const isEmail = kind === "email";
  const templates = useAsync(() => (isEmail ? sa.get<Template[]>("/superadmin/comms/templates") : Promise.resolve([] as Template[])), [isEmail]);
  const [v, setV] = useState({ title: "", body: "", category: "announcement", audKind: "all_users", days: "30", segment: "", workspace: "", action_url: "", send: "now", when: "", push: false, template: "" });
  const [picked, setPicked] = useState<{ id: string; name: string }[]>([]);
  const [prev, setPrev] = useState<{ matched: number; will_be_skipped_for_consent: number; sample: { name: string; email: string }[] } | null>(null);
  const [prevErr, setPrevErr] = useState("");
  const [confirm, setConfirm] = useState(false);

  const audience = () => ({
    kind: v.audKind,
    ...(["active_users", "inactive_users", "expiring_subscriptions"].includes(v.audKind) ? { days: Number(v.days) || 30 } : {}),
    ...(v.audKind === "segment" ? { segment: v.segment } : {}),
    ...(v.audKind === "workspace" ? { workspace_id: v.workspace } : {}),
    ...(v.audKind === "selected" ? { user_ids: picked.map((p) => p.id) } : {}),
  });
  const audKey = JSON.stringify(audience()) + v.category;
  useEffect(() => {
    setPrev(null); setPrevErr("");
    const t = setTimeout(() => {
      sa.post<typeof prev>("/superadmin/comms/audience/preview", { audience: audience(), category: v.category, kind }).then(setPrev).catch((e) => setPrevErr(e instanceof Error ? e.message : "Could not preview"));
    }, 400);
    return () => clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [audKey]);

  const submit = async () => {
    await sa.post("/superadmin/comms/campaigns", {
      kind, category: v.category, title: v.title, body: v.body, audience: audience(), action_url: v.action_url || undefined, send: v.send,
      scheduled_at: v.send === "schedule" && v.when ? new Date(v.when).toISOString() : undefined,
      channels: isEmail ? undefined : v.push ? ["in_app", "push"] : ["in_app"],
    });
    toast.success(v.send === "draft" ? "Saved as draft" : v.send === "schedule" ? "Scheduled" : "Sent");
    onSent();
  };
  const valid = v.title.trim().length >= 2 && v.body.trim().length >= 2 && !!prev && prev.matched > 0 && (v.send !== "schedule" || !!v.when);

  return (
    <div className="grid gap-4 lg:grid-cols-[1fr_320px]">
      <Card>
        <div className="space-y-3">
          {isEmail && (templates.data?.length ?? 0) > 0 && (
            <Field label="Start from a template">
              <Select value={v.template} onChange={(e) => { const t = templates.data?.find((x) => x.id === e.target.value); setV({ ...v, template: e.target.value, ...(t ? { title: t.subject || t.name, body: t.body, category: t.category } : {}) }); }}>
                <option value="">Blank</option>{templates.data!.map((t) => <option key={t.id} value={t.id}>{t.name}</option>)}
              </Select>
            </Field>
          )}
          <Field label={isEmail ? "Subject" : "Title"}><TextInput value={v.title} maxLength={200} onChange={(e) => setV({ ...v, title: e.target.value })} /></Field>
          <Field label="Message" hint={isEmail ? "Plain text. Line breaks are kept." : undefined}><TextArea value={v.body} onChange={(e) => setV({ ...v, body: e.target.value })} className="min-h-[140px]" /></Field>
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="Category"><Select value={v.category} onChange={(e) => setV({ ...v, category: e.target.value })}>{meta.categories.map((c) => <option key={c} value={c}>{c.replace(/_/g, " ")}</option>)}</Select></Field>
            <Field label="Link (optional)" hint="https:// or an in-app path like /dashboard"><TextInput value={v.action_url} onChange={(e) => setV({ ...v, action_url: e.target.value })} /></Field>
          </div>
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="Audience"><Select value={v.audKind} onChange={(e) => setV({ ...v, audKind: e.target.value })}>{meta.audience_kinds.map((k) => <option key={k} value={k}>{AUD_LABEL[k] ?? k}</option>)}</Select></Field>
            {["active_users", "inactive_users", "expiring_subscriptions"].includes(v.audKind) && <Field label="Days"><TextInput type="number" min={1} max={365} value={v.days} onChange={(e) => setV({ ...v, days: e.target.value })} /></Field>}
            {v.audKind === "segment" && <Field label="Segment"><Select value={v.segment} onChange={(e) => setV({ ...v, segment: e.target.value })}><option value="">Choose…</option>{Object.entries(meta.segments).map(([k, l]) => <option key={k} value={k}>{l}</option>)}</Select></Field>}
          </div>
          {v.audKind === "selected" && <UserPicker picked={picked} setPicked={setPicked} />}
          {v.audKind === "workspace" && <GymPicker value={v.workspace} onChange={(id) => setV({ ...v, workspace: id })} />}
          {!isEmail && <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={v.push} onChange={(e) => setV({ ...v, push: e.target.checked })} /> Also send as push notification</label>}
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="When"><Select value={v.send} onChange={(e) => setV({ ...v, send: e.target.value })}><option value="now">Send now</option><option value="schedule">Schedule</option><option value="draft">Save as draft</option></Select></Field>
            {v.send === "schedule" && <Field label="Send at (your time)"><TextInput type="datetime-local" value={v.when} onChange={(e) => setV({ ...v, when: e.target.value })} /></Field>}
          </div>
          <div className="flex justify-end"><Button disabled={!valid} onClick={() => (v.send === "draft" ? submit().catch((e) => toast.error(e.message)) : setConfirm(true))}>{v.send === "draft" ? "Save draft" : v.send === "schedule" ? "Schedule…" : "Send…"}</Button></div>
        </div>
      </Card>
      <Card title="Audience preview">
        {prevErr ? <p className="text-sm text-[var(--error)]">{prevErr}</p> : !prev ? <p className="text-sm text-[var(--text-muted)]">Calculating…</p> : (
          <div className="space-y-2 text-sm">
            <div className="text-3xl font-semibold tabular-nums">{fmtNum(prev.matched)}</div>
            <p className="text-[var(--text-secondary)]">users match this audience.</p>
            {prev.will_be_skipped_for_consent > 0 && <p className="rounded-md bg-[var(--warning-soft)] p-2 text-xs text-[var(--warning)]">{fmtNum(prev.will_be_skipped_for_consent)} will be skipped because they have not opted in or have unsubscribed.</p>}
            <ul className="text-xs text-[var(--text-muted)]">{prev.sample.map((s) => <li key={s.email}>{s.name} · {s.email}</li>)}</ul>
            <p className="text-[11px] text-[var(--text-muted)]">Limits: {fmtNum(meta.limits.recipients_per_hour)} recipients and {meta.limits.campaigns_per_hour} campaigns per hour.</p>
          </div>
        )}
      </Card>
      <ConfirmDialog open={confirm} onClose={() => setConfirm(false)} title={v.send === "schedule" ? "Schedule this message?" : "Send this message now?"}
        description={`This ${isEmail ? "email" : "notification"} goes to ${fmtNum(prev?.matched)} users${prev?.will_be_skipped_for_consent ? ` (${fmtNum(prev.will_be_skipped_for_consent)} skipped for consent)` : ""}. It cannot be recalled once delivered.`}
        confirmLabel={v.send === "schedule" ? "Schedule" : "Send"} onConfirm={submit} />
    </div>
  );
}

function UserPicker({ picked, setPicked }: { picked: { id: string; name: string }[]; setPicked: (p: { id: string; name: string }[]) => void }) {
  const [q, setQ] = useState("");
  const dq = useDebounced(q);
  const res = useAsync(async () => (dq.length >= 2 ? (await sa.page<{ id: string; full_name: string; email: string }>("/superadmin/accounts", { q: dq, limit: 8 })).data : []), [dq]);
  return (
    <div>
      <Field label="Find users"><TextInput value={q} onChange={(e) => setQ(e.target.value)} placeholder="Name or email" /></Field>
      {(res.data ?? []).length > 0 && <ul className="mt-1 rounded-md border border-[var(--border)] text-sm">{res.data!.map((u) => <li key={u.id}><button className="w-full px-3 py-1.5 text-left hover:bg-[var(--surface-secondary)]" onClick={() => { if (!picked.some((p) => p.id === u.id)) setPicked([...picked, { id: u.id, name: u.full_name }]); setQ(""); }}>{u.full_name} <span className="text-[var(--text-muted)]">{u.email}</span></button></li>)}</ul>}
      <div className="mt-2 flex flex-wrap gap-1.5">{picked.map((p) => <button key={p.id} onClick={() => setPicked(picked.filter((x) => x.id !== p.id))} className="rounded-full bg-[var(--primary-soft)] px-2 py-0.5 text-xs" title="Remove">{p.name} ×</button>)}</div>
    </div>
  );
}

function GymPicker({ value, onChange }: { value: string; onChange: (id: string) => void }) {
  const [q, setQ] = useState("");
  const dq = useDebounced(q);
  const res = useAsync(async () => (dq.length >= 2 ? (await sa.page<{ workspace_id: string; gym_name: string }>("/superadmin/commerce/subscriptions", { q: dq, limit: 6 })).data : []), [dq]);
  return (
    <div>
      <Field label={value ? "Gym chosen. Search again to change" : "Find a gym"}><TextInput value={q} onChange={(e) => setQ(e.target.value)} placeholder="Gym name" /></Field>
      {(res.data ?? []).length > 0 && <ul className="mt-1 rounded-md border border-[var(--border)] text-sm">{res.data!.map((g) => <li key={g.workspace_id}><button className="w-full px-3 py-1.5 text-left hover:bg-[var(--surface-secondary)]" onClick={() => { onChange(g.workspace_id); setQ(g.gym_name); }}>{g.gym_name}</button></li>)}</ul>}
    </div>
  );
}

function Campaigns({ kind }: { kind: Kind }) {
  const { can } = useAdmin();
  const toast = useToast();
  const [offset, setOffset] = useState(0);
  const [open, setOpen] = useState<string | null>(null);
  const list = useAsync(() => sa.page<Campaign>("/superadmin/comms/campaigns", { kind, limit: LIMIT, offset }), [kind, offset]);
  const act = (id: string, a: "send" | "cancel" | "retry") => sa.post(`/superadmin/comms/campaigns/${id}/${a}`).then(() => { toast.success("Done"); list.reload(); }).catch((e) => toast.error(e instanceof Error ? e.message : "Failed"));
  return (
    <>
      <DataTable rows={list.data?.data ?? null} loading={list.loading} error={list.error} onRetry={list.reload} onRowClick={(c) => setOpen(c.id)} empty={{ title: "No campaigns yet" }} columns={[
        { key: "title", header: "Message", render: (c: Campaign) => <div className="min-w-0"><div className="font-medium truncate">{c.title}</div><div className="text-xs text-[var(--text-muted)]">{c.category.replace(/_/g, " ")} · {c.sender ?? "system"}</div></div> },
        { key: "status", header: "Status", render: (c: Campaign) => <StatusBadge status={c.status} /> },
        { key: "sent", header: "Sent / total", hideBelow: "sm", render: (c: Campaign) => `${fmtNum(c.sent_count)} / ${fmtNum(c.recipient_count)}` },
        { key: "fail", header: "Failed · skipped", hideBelow: "md", render: (c: Campaign) => `${c.failed_count} · ${c.skipped_count}` },
        { key: "clicks", header: "Clicks", hideBelow: "lg", render: (c: Campaign) => c.click_count },
        { key: "when", header: "When", hideBelow: "md", render: (c: Campaign) => fmtDateTime(c.scheduled_at ?? c.created_at) },
        { key: "act", header: "", render: (c: Campaign) => can("comms.send") && (
          <div className="flex justify-end gap-1.5" onClick={(e) => e.stopPropagation()}>
            {(c.status === "draft" || c.status === "scheduled") && <Button size="sm" variant="outline" onClick={() => act(c.id, "send")}>Send now</Button>}
            {["draft", "scheduled", "sending"].includes(c.status) && <Button size="sm" variant="ghost" onClick={() => act(c.id, "cancel")}>Cancel</Button>}
            {c.failed_count > 0 && <Button size="sm" variant="outline" onClick={() => act(c.id, "retry")}>Retry failed</Button>}
          </div>) },
      ]} />
      <Pager total={list.data?.total ?? null} limit={LIMIT} offset={offset} onChange={setOffset} />
      <CampaignDetail id={open} onClose={() => setOpen(null)} />
    </>
  );
}

function CampaignDetail({ id, onClose }: { id: string | null; onClose: () => void }) {
  const q = useAsync(async () => (id ? sa.get<Detail>(`/superadmin/comms/campaigns/${id}`, { limit: 100 }) : null), [id]);
  const d = q.data;
  return (
    <Modal open={!!id} onClose={onClose} title={d?.title ?? "Campaign"} size="lg">
      {q.error ? <p className="text-sm text-[var(--error)]">{q.error}</p> : !d ? <p className="text-sm text-[var(--text-muted)]">Loading…</p> : (
        <div className="space-y-4 text-sm">
          <p className="whitespace-pre-wrap rounded-md bg-[var(--surface-secondary)] p-3">{d.body}</p>
          <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
            <StatCard label="Recipients" value={fmtNum(d.recipient_count)} /><StatCard label="Delivered" value={fmtNum(d.sent_count)} />
            <StatCard label="Failed" value={fmtNum(d.failed_count)} /><StatCard label="Clicks" value={fmtNum(d.click_count)} />
          </div>
          <div className="flex flex-wrap gap-1.5">{Object.entries(d.breakdown).map(([k, n]) => <Badge key={k} tone={k === "failed" || k === "bounced" ? "error" : k === "sent" ? "success" : "neutral"}>{k}: {n}</Badge>)}</div>
          <DataTable rows={d.recipients} columns={[{ key: "email", header: "Recipient", render: (r) => r.email ?? "–" }, { key: "channel", header: "Channel", hideBelow: "sm" }, { key: "status", header: "Status", render: (r) => <StatusBadge status={r.status} /> }, { key: "error", header: "Error", hideBelow: "md", render: (r) => r.error ?? "" }]} rowKey={(r) => r.id} />
        </div>
      )}
    </Modal>
  );
}

function History({ kind }: { kind: Kind }) {
  const [status, setStatus] = useState("");
  const [q, setQ] = useState("");
  const dq = useDebounced(q);
  const [channel, setChannel] = useState(kind === "email" ? "email" : "in_app");
  const [offset, setOffset] = useState(0);
  useEffect(() => setOffset(0), [status, dq, channel]);
  const sum = useAsync(() => sa.get<{ by_channel: Record<string, Record<string, number>>; clicks: number }>("/superadmin/comms/history/summary", { days: 30 }), []);
  const list = useAsync(() => sa.page<Hist>("/superadmin/comms/history", { status, q: dq, channel, limit: 50, offset }), [status, dq, channel, offset]);
  const s = sum.data?.by_channel[channel] ?? {};
  return (
    <>
      <div className="mb-4 grid grid-cols-2 gap-3 lg:grid-cols-5">
        {["sent", "queued", "failed", "bounced", "skipped"].map((k) => <StatCard key={k} label={`${k} (30 days)`} value={fmtNum((s as Record<string, number>)[k] ?? 0)} />)}
      </div>
      <div className="mb-4 flex flex-wrap items-end gap-2">
        {kind === "notification" && <Field label="Channel"><Select value={channel} onChange={(e) => setChannel(e.target.value)}><option value="in_app">In-app</option><option value="push">Push</option></Select></Field>}
        <Field label="Search"><TextInput value={q} onChange={(e) => setQ(e.target.value)} placeholder="Recipient or subject" /></Field>
        <Field label="Status"><Select value={status} onChange={(e) => setStatus(e.target.value)}><option value="">All</option>{["sent", "queued", "failed", "bounced", "skipped_no_consent", "skipped_unsubscribed"].map((x) => <option key={x} value={x}>{x.replace(/_/g, " ")}</option>)}</Select></Field>
      </div>
      <DataTable rows={list.data?.data ?? null} loading={list.loading} error={list.error} onRetry={list.reload} empty={{ title: "No deliveries found" }} columns={[
        { key: "to", header: "Recipient", render: (h: Hist) => h.recipient ?? h.id.slice(0, 8) },
        { key: "subject", header: "Message", hideBelow: "sm", render: (h: Hist) => <span className="block max-w-[260px] truncate">{h.subject}</span> },
        { key: "sender", header: "Sent by", hideBelow: "lg", render: (h: Hist) => h.sender ?? "–" },
        { key: "at", header: "When", hideBelow: "md", render: (h: Hist) => fmtDateTime(h.sent_at ?? h.queued_at) },
        { key: "status", header: "Status", render: (h: Hist) => <div><StatusBadge status={h.status} />{h.error && <div className="max-w-[200px] truncate text-[11px] text-[var(--text-muted)]">{h.error}</div>}</div> },
      ]} />
      <Pager total={list.data?.total ?? null} limit={50} offset={offset} onChange={setOffset} />
    </>
  );
}

function Templates({ canWrite }: { canWrite: boolean }) {
  const toast = useToast();
  const q = useAsync(() => sa.get<Template[]>("/superadmin/comms/templates"), []);
  const [edit, setEdit] = useState<Template | "new" | null>(null);
  const [v, setV] = useState({ name: "", subject: "", body: "", category: "announcement" });
  const [seed, setSeed] = useState<unknown>(null);
  const [err, setErr] = useState("");
  if (edit !== seed) { setSeed(edit); setErr(""); const t = edit && edit !== "new" ? edit : null; setV(t ? { name: t.name, subject: t.subject ?? "", body: t.body, category: t.category } : { name: "", subject: "", body: "", category: "announcement" }); }
  const save = async () => {
    try {
      const body = { ...v, channel: "email", subject: v.subject || null };
      if (edit === "new") await sa.post("/superadmin/comms/templates", body); else await sa.put(`/superadmin/comms/templates/${(edit as Template).id}`, body);
      toast.success("Template saved"); setEdit(null); q.reload();
    } catch (e) { setErr(e instanceof Error ? e.message : "Could not save"); }
  };
  return (
    <>
      {canWrite && <div className="mb-3 flex justify-end"><Button size="sm" onClick={() => setEdit("new")}>New template</Button></div>}
      {q.data?.length === 0 ? <EmptyBlock title="No templates yet" /> : (
        <DataTable rows={q.data} loading={q.loading} error={q.error} onRetry={q.reload} columns={[
          { key: "name", header: "Name", render: (t: Template) => <span className="font-medium">{t.name}</span> },
          { key: "subject", header: "Subject", hideBelow: "sm", render: (t: Template) => t.subject ?? "–" },
          { key: "cat", header: "Category", hideBelow: "md", render: (t: Template) => t.category.replace(/_/g, " ") },
          { key: "act", header: "", render: (t: Template) => canWrite && <div className="flex justify-end gap-1.5"><Button size="sm" variant="outline" onClick={() => setEdit(t)}>Edit</Button><Button size="sm" variant="ghost" onClick={() => sa.del(`/superadmin/comms/templates/${t.id}`).then(() => { toast.success("Template deleted"); q.reload(); }).catch((e) => toast.error(e.message))}>Delete</Button></div> },
        ]} />
      )}
      <Modal open={!!edit} onClose={() => setEdit(null)} title={edit === "new" ? "New template" : "Edit template"} footer={<><Button size="sm" variant="outline" onClick={() => setEdit(null)}>Cancel</Button><Button size="sm" disabled={!v.name || !v.body} onClick={save}>Save</Button></>}>
        <div className="space-y-3">
          <Field label="Name"><TextInput value={v.name} onChange={(e) => setV({ ...v, name: e.target.value })} /></Field>
          <Field label="Subject"><TextInput value={v.subject} onChange={(e) => setV({ ...v, subject: e.target.value })} /></Field>
          <Field label="Category"><Select value={v.category} onChange={(e) => setV({ ...v, category: e.target.value })}>{["announcement", "promotional", "warning", "renewal_reminder", "transactional"].map((c) => <option key={c} value={c}>{c.replace(/_/g, " ")}</option>)}</Select></Field>
          <Field label="Body"><TextArea value={v.body} onChange={(e) => setV({ ...v, body: e.target.value })} className="min-h-[140px]" /></Field>
          {err && <p role="alert" className="text-xs text-[var(--error)]">{err}</p>}
        </div>
      </Modal>
    </>
  );
}
