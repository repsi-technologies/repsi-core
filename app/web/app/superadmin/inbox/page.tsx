"use client";

import { useState } from "react";
import { Mail, Phone } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import { Badge, ConfirmDialog, DataTable, Field, Modal, PageHeader, Tabs, TextArea, fmtDateTime, timeAgo, useAdmin, useAsync, useToast } from "@/components/superadmin/kit";

type Status = "new" | "contacted" | "closed";
type Message = { id: string; kind: "partner" | "career"; name: string; email: string; phone: string | null; subject: string; details: Record<string, string>; status: Status; note: string | null; created_at: string };
const KIND = { partner: "Partner", career: "Job" };
const LABEL: Record<Status, string> = { new: "New", contacted: "Contacted", closed: "Closed" };
const TONE = { new: "warning", contacted: "info", closed: "neutral" } as const;

export default function InboxPage() {
  const { can } = useAdmin();
  const toast = useToast();
  const q = useAsync(() => sa.get<Message[]>("/superadmin/inbox"), []);
  const [tab, setTab] = useState<Status>("new");
  const [openId, setOpenId] = useState<string | null>(null);
  const [note, setNote] = useState("");
  const [remove, setRemove] = useState<Message | null>(null);
  const all = q.data ?? [];
  const open = all.find((m) => m.id === openId) ?? null;
  const count = (s: Status) => all.filter((m) => m.status === s).length;

  const update = async (m: Message, change: { status?: Status; note?: string }, ok: string) => {
    try {
      const out = await sa.patch<Message>(`/superadmin/inbox/${m.id}`, change);
      q.setData(all.map((x) => (x.id === out.id ? out : x)));
      toast.success(ok);
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Could not save");
    }
  };

  return (
    <div>
      <PageHeader title="Website inbox" description="Partner applications and job messages sent from repsi.app." />
      <Tabs value={tab} onChange={setTab} tabs={(["new", "contacted", "closed"] as const).map((s) => ({ id: s, label: LABEL[s], badge: count(s) }))} />
      <DataTable rows={q.data && all.filter((m) => m.status === tab)} loading={q.loading} error={q.error} onRetry={q.reload}
        empty={{ title: tab === "new" ? "No new messages" : `Nothing ${LABEL[tab].toLowerCase()} yet` }} onRowClick={(m) => { setOpenId(m.id); setNote(m.note ?? ""); }}
        columns={[
          { key: "name", header: "From", render: (m: Message) => <div><button className="font-medium hover:underline">{m.name}</button><div className="text-xs text-[var(--text-muted)]">{m.email}</div></div> },
          { key: "kind", header: "About", render: (m: Message) => <span>{KIND[m.kind]}{m.subject && ` · ${m.subject}`}</span> },
          { key: "created_at", header: "Sent", hideBelow: "sm", render: (m: Message) => timeAgo(m.created_at) },
          { key: "note", header: "Note", hideBelow: "lg", render: (m: Message) => <span className="line-clamp-1 max-w-xs">{m.note || "–"}</span> },
        ]} />

      <Modal open={!!open} onClose={() => setOpenId(null)} title={open?.name ?? ""} size="md"
        footer={open && can("support.write") && (
          <>
            <Button size="sm" variant="outline" className="mr-auto text-[var(--error)]" onClick={() => { setRemove(open); setOpenId(null); }}>Delete</Button>
            {(["new", "contacted", "closed"] as const).filter((s) => s !== open.status).map((s) => (
              <Button key={s} size="sm" variant={s === "contacted" ? "default" : "outline"} onClick={() => update(open, { status: s }, `Moved to ${LABEL[s]}`).then(() => setOpenId(null))}>{s === "new" ? "Back to new" : `Mark ${LABEL[s].toLowerCase()}`}</Button>
            ))}
          </>
        )}>
        {open && (
          <div className="space-y-4 text-sm">
            <div className="flex flex-wrap items-center gap-2"><Badge tone={TONE[open.status]}>{LABEL[open.status]}</Badge><span className="text-[var(--text-secondary)]">{KIND[open.kind]}{open.subject && ` · ${open.subject}`} · {fmtDateTime(open.created_at)}</span></div>
            <div className="flex flex-wrap gap-2">
              <Button size="sm" variant="outline" asChild><a href={`mailto:${open.email}`}><Mail /> {open.email}</a></Button>
              {open.phone && <Button size="sm" variant="outline" asChild><a href={`tel:${open.phone.replace(/[^\d+]/g, "")}`}><Phone /> {open.phone}</a></Button>}
            </div>
            <dl className="space-y-3">{Object.entries(open.details).map(([k, v]) => <div key={k}><dt className="text-xs font-medium text-[var(--text-secondary)]">{k}</dt><dd className="whitespace-pre-wrap break-words">{v}</dd></div>)}</dl>
            {can("support.write") && (
              <Field label="Your note" hint="Only admins see this.">
                <TextArea value={note} maxLength={2000} onChange={(e) => setNote(e.target.value)} />
                {note !== (open.note ?? "") && <Button type="button" size="sm" variant="outline" className="mt-2" onClick={() => update(open, { note }, "Note saved")}>Save note</Button>}
              </Field>
            )}
          </div>
        )}
      </Modal>
      <ConfirmDialog open={!!remove} onClose={() => setRemove(null)} destructive title={`Delete ${remove?.name}'s message?`} confirmLabel="Delete" description="Their details are removed for good."
        onConfirm={async () => { await sa.del(`/superadmin/inbox/${remove!.id}`); toast.success("Message deleted"); q.reload(); }} />
    </div>
  );
}
