"use client";

import { useEffect, useState } from "react";
import { Button } from "@/components/ui/button";
import { AiAnswerReports } from "@/components/superadmin/ai-answer-reports";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, DataTable, Field, FilterBar, Modal, PageHeader, Pager, Select, StatCard, StatusBadge, TextArea, TextInput,
  fmtDateTime, fmtNum, useAdmin, useAsync, useToast,
} from "@/components/superadmin/kit";

type Ticket = { id: string; number: string; workspace_id: string; workspace_name?: string; subject: string; category: string; priority: string; status: string; assigned_to_user_id?: string; resolution?: string; created_at: string; last_activity_at: string; first_response_at?: string };
type Detail = Ticket & { messages: { id: string; body: string; from_support: boolean; internal: boolean; author?: string; created_at: string }[] };
type Stats = { by_status: Record<string, number>; open_urgent: number };
const LIMIT = 25;
const STATUSES = ["open", "in_progress", "waiting_on_customer", "resolved", "closed"];

export default function SupportPage() {
  const [f, setF] = useState({ status: "", priority: "", mine: "" });
  const [offset, setOffset] = useState(0);
  const [open, setOpen] = useState<string | null>(null);
  useEffect(() => setOffset(0), [f.status, f.priority, f.mine]);
  const stats = useAsync(() => sa.get<Stats>("/superadmin/support/stats"), []);
  const list = useAsync(() => sa.page<Ticket>("/superadmin/support/tickets", { status: f.status, priority: f.priority, mine: f.mine ? "true" : "", limit: LIMIT, offset }), [f.status, f.priority, f.mine, offset]);
  return (
    <div>
      <PageHeader title="Support center" description="Tickets raised by gym owners and staff. Replies are emailed and appear in their notifications; internal notes stay private." />
      <div className="mb-5 grid grid-cols-2 gap-3 lg:grid-cols-5">
        {STATUSES.map((s) => <StatCard key={s} label={s.replace(/_/g, " ")} value={fmtNum(stats.data?.by_status[s] ?? 0)} loading={stats.loading && !stats.data} />)}
      </div>
      {!!stats.data?.open_urgent && <p className="mb-3 rounded-md bg-[var(--error-soft)] p-2 text-sm text-[var(--error)]">{stats.data.open_urgent} urgent ticket{stats.data.open_urgent > 1 ? "s" : ""} still open.</p>}
      <AiAnswerReports />
      <FilterBar>
        <Field label="Status"><Select value={f.status} onChange={(e) => setF({ ...f, status: e.target.value })}><option value="">All</option>{STATUSES.map((s) => <option key={s} value={s}>{s.replace(/_/g, " ")}</option>)}</Select></Field>
        <Field label="Priority"><Select value={f.priority} onChange={(e) => setF({ ...f, priority: e.target.value })}><option value="">All</option>{["urgent", "high", "normal", "low"].map((s) => <option key={s} value={s}>{s}</option>)}</Select></Field>
        <Field label="Assignment"><Select value={f.mine} onChange={(e) => setF({ ...f, mine: e.target.value })}><option value="">Everyone</option><option value="1">Assigned to me</option></Select></Field>
      </FilterBar>
      <DataTable rows={list.data?.data ?? null} loading={list.loading} error={list.error} onRetry={list.reload} onRowClick={(t) => setOpen(t.id)} empty={{ title: "No tickets match", description: "New tickets from gyms will appear here." }} columns={[
        { key: "num", header: "Ticket", render: (t: Ticket) => <div className="min-w-0"><div className="font-medium truncate">{t.number} · {t.subject}</div><div className="text-xs text-[var(--text-muted)]">{t.workspace_name ?? "–"} · {t.category.replace(/_/g, " ")}</div></div> },
        { key: "prio", header: "Priority", render: (t: Ticket) => <StatusBadge status={t.priority} /> },
        { key: "act", header: "Last activity", hideBelow: "md", render: (t: Ticket) => fmtDateTime(t.last_activity_at) },
        { key: "status", header: "Status", render: (t: Ticket) => <StatusBadge status={t.status} /> },
      ]} />
      <Pager total={list.data?.total ?? null} limit={LIMIT} offset={offset} onChange={setOffset} />
      <TicketDrawer id={open} onClose={() => setOpen(null)} onChanged={() => { list.reload(); stats.reload(); }} />
    </div>
  );
}

function TicketDrawer({ id, onClose, onChanged }: { id: string | null; onClose: () => void; onChanged: () => void }) {
  const { can } = useAdmin();
  const toast = useToast();
  const q = useAsync(async () => (id ? sa.get<Detail>(`/superadmin/support/tickets/${id}`) : null), [id]);
  const [msg, setMsg] = useState("");
  const [internal, setInternal] = useState(false);
  const [resolution, setResolution] = useState("");
  const t = q.data;
  const write = can("support.write");
  const call = async (fn: () => Promise<Detail>, ok: string) => {
    try { q.setData(await fn()); toast.success(ok); onChanged(); } catch (e) { toast.error(e instanceof Error ? e.message : "Failed"); }
  };
  return (
    <Modal open={!!id} onClose={onClose} title={t ? `${t.number} · ${t.subject}` : "Ticket"} size="lg">
      {q.error ? <p className="text-sm text-[var(--error)]">{q.error}</p> : !t ? <p className="text-sm text-[var(--text-muted)]">Loading…</p> : (
        <div className="space-y-4 text-sm">
          <div className="flex flex-wrap items-center gap-1.5"><StatusBadge status={t.status} /><StatusBadge status={t.priority} /><Badge>{t.category.replace(/_/g, " ")}</Badge><span className="text-xs text-[var(--text-muted)]">Opened {fmtDateTime(t.created_at)}</span></div>
          <div className="max-h-72 space-y-2 overflow-y-auto">
            {t.messages.map((m) => (
              <div key={m.id} className={`rounded-lg border p-3 ${m.internal ? "border-[var(--warning)] bg-[var(--warning-soft)]" : m.from_support ? "border-[var(--primary)] bg-[var(--primary-soft)]" : "border-[var(--border)]"}`}>
                <div className="mb-1 flex justify-between text-xs text-[var(--text-secondary)]"><span>{m.author ?? "User"}{m.internal ? " · internal note" : m.from_support ? " · support" : ""}</span><span>{fmtDateTime(m.created_at)}</span></div>
                <p className="whitespace-pre-wrap">{m.body}</p>
              </div>
            ))}
          </div>
          {write && (
            <>
              <Field label="Reply"><TextArea value={msg} onChange={(e) => setMsg(e.target.value)} /></Field>
              <div className="flex flex-wrap items-center justify-between gap-2">
                <label className="flex items-center gap-2 text-xs"><input type="checkbox" checked={internal} onChange={(e) => setInternal(e.target.checked)} /> Internal note (not sent to the customer)</label>
                <Button size="sm" disabled={!msg.trim()} onClick={() => call(async () => { const r = await sa.post<Detail>(`/superadmin/support/tickets/${t.id}/messages`, { message: msg, internal }); setMsg(""); return r; }, internal ? "Note added" : "Reply sent")}>{internal ? "Add note" : "Send reply"}</Button>
              </div>
              <Card title="Manage ticket">
                <div className="grid gap-3 sm:grid-cols-3">
                  <Field label="Status"><Select value={t.status} onChange={(e) => call(() => sa.patch<Detail>(`/superadmin/support/tickets/${t.id}`, { status: e.target.value, resolution: resolution || undefined }), "Status updated")}>{STATUSES.map((s) => <option key={s} value={s}>{s.replace(/_/g, " ")}</option>)}</Select></Field>
                  <Field label="Priority"><Select value={t.priority} onChange={(e) => call(() => sa.patch<Detail>(`/superadmin/support/tickets/${t.id}`, { priority: e.target.value }), "Priority updated")}>{["low", "normal", "high", "urgent"].map((s) => <option key={s} value={s}>{s}</option>)}</Select></Field>
                  <div className="flex items-end"><Button size="sm" variant="outline" onClick={() => call(() => sa.patch<Detail>(`/superadmin/support/tickets/${t.id}`, { assign_to_me: !t.assigned_to_user_id }), t.assigned_to_user_id ? "Unassigned" : "Assigned to you")}>{t.assigned_to_user_id ? "Unassign" : "Assign to me"}</Button></div>
                </div>
                <div className="mt-3"><Field label="Resolution note" hint="Required before resolving."><TextInput value={resolution || t.resolution || ""} onChange={(e) => setResolution(e.target.value)} /></Field></div>
              </Card>
            </>
          )}
        </div>
      )}
    </Modal>
  );
}
