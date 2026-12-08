"use client";

import Link from "next/link";
import { useParams } from "next/navigation";
import { useState } from "react";
import { ArrowLeft } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, BarsChart, Card, ConfirmDialog, DataTable, ErrorBlock, Field, Modal, Pager, SkeletonRows, StatCard, StatusBadge, Tabs, TextInput,
  fmtDate, fmtMoney, fmtNum, useAdmin, useAsync, useToast,
} from "@/components/superadmin/kit";

type Gym = {
  id: string; name: string; slug: string; email?: string; phone?: string; city?: string; gym_type?: string; is_active: boolean; created_at: string;
  approval: { status: string; reason?: string; decided_at?: string };
  subscription: { plan?: string; status?: string; period_end?: string; trial_ends_at?: string; complimentary: boolean; complimentary_until?: string | null; lifetime_free?: boolean };
  analytics: { members_total: number; members_active: number; trainers: number; team_size: number; revenue_total: number; revenue_30d: number; checkins_30d: number; member_growth: { month: string; new_members: number }[] };
  team: { user_id: string; name: string; email: string; role: string; active: boolean }[];
};
type Person = { id: string; name: string; email?: string; phone?: string; status: string; plan?: string; specialization?: string; joined?: string };

export default function GymDetailPage() {
  const { id } = useParams<{ id: string }>();
  const { can } = useAdmin();
  const toast = useToast();
  const [tab, setTab] = useState<"overview" | "team" | "members" | "trainers">("overview");
  const [dlg, setDlg] = useState<null | "approve" | "reject" | "pending" | "edit" | "free_on" | "free_off">(null);
  const q = useAsync(() => sa.get<Gym>(`/superadmin/gym-ops/${id}`), [id]);
  const g = q.data;

  const decide = async (decision: string, reason?: string) => {
    await sa.post(`/superadmin/gym-ops/${id}/approval`, { decision, reason });
    toast.success(decision === "approve" ? "Gym approved" : decision === "reject" ? "Gym rejected and suspended" : "Gym set to pending");
    q.reload();
  };

  const setLifetimeFree = async (enabled: boolean, reason: string) => {
    await sa.post(`/superadmin/gym-ops/${id}/lifetime-free`, { enabled, reason });
    toast.success(enabled ? "This gym is now free for life" : "Lifetime-free access ended");
    q.reload();
  };

  return (
    <div>
      <Link href="/superadmin/gyms" className="mb-3 inline-flex items-center gap-1 text-xs text-[var(--text-secondary)] hover:text-[var(--text)]"><ArrowLeft className="h-3.5 w-3.5" /> All gyms</Link>
      {q.error ? <ErrorBlock message={q.error} onRetry={q.reload} /> : !g ? <SkeletonRows rows={6} /> : (
        <>
          <div className="mb-5 flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
            <div>
              <h1 className="text-2xl font-semibold">{g.name}</h1>
              <p className="text-sm text-[var(--text-secondary)]">{[g.city, g.email, g.phone].filter(Boolean).join(" · ") || "No contact details"}</p>
              <div className="mt-2 flex flex-wrap gap-1.5">
                <StatusBadge status={g.approval.status} />
                <Badge tone={g.is_active ? "success" : "error"}>{g.is_active ? "active" : "suspended"}</Badge>
                {g.subscription.plan && <Badge tone="primary">{g.subscription.plan}</Badge>}
                {g.subscription.status && <StatusBadge status={g.subscription.status} />}
                {g.subscription.lifetime_free ? <Badge tone="success">lifetime free</Badge> : g.subscription.complimentary && <Badge>complimentary</Badge>}
              </div>
              {g.approval.reason && <p className="mt-2 text-xs text-[var(--text-muted)]">Last decision: {g.approval.reason}</p>}
            </div>
            {can("gyms.write") && (
              <div className="flex flex-wrap gap-2">
                <Button size="sm" variant="outline" onClick={() => setDlg("edit")}>Edit details</Button>
                {g.approval.status !== "approved" && <Button size="sm" onClick={() => decide("approve")}>Approve</Button>}
                {g.approval.status !== "rejected" && <Button size="sm" variant="destructive" onClick={() => setDlg("reject")}>Reject / suspend</Button>}
                {g.approval.status === "approved" && <Button size="sm" variant="outline" onClick={() => setDlg("pending")}>Put on hold</Button>}
              </div>
            )}
          </div>

          <div className="mb-5 grid grid-cols-2 gap-3 lg:grid-cols-4">
            <StatCard label="Members" value={fmtNum(g.analytics.members_total)} hint={`${fmtNum(g.analytics.members_active)} active`} />
            <StatCard label="Team" value={fmtNum(g.analytics.team_size)} hint={`${fmtNum(g.analytics.trainers)} trainers`} />
            <StatCard label="Revenue (30 days)" value={fmtMoney(g.analytics.revenue_30d)} hint={`${fmtMoney(g.analytics.revenue_total)} all time`} />
            <StatCard label="Check-ins (30 days)" value={fmtNum(g.analytics.checkins_30d)} hint={`Joined ${fmtDate(g.created_at)}`} />
          </div>

          <Tabs value={tab} onChange={setTab} tabs={[{ id: "overview", label: "Overview" }, { id: "team", label: "Owners & staff", badge: g.team.length }, { id: "members", label: "Members" }, { id: "trainers", label: "Trainers" }]} />

          {tab === "overview" && (
            <div className="grid gap-4 lg:grid-cols-2">
              <Card title="New members per month"><BarsChart data={g.analytics.member_growth} x="month" y="new_members" /></Card>
              <Card title="Subscription">
                <dl className="grid grid-cols-2 gap-y-1.5 text-sm">
                  <dt className="text-[var(--text-muted)]">Plan</dt><dd>{g.subscription.plan ?? "None"}</dd>
                  <dt className="text-[var(--text-muted)]">Status</dt><dd>{g.subscription.status ?? "–"}</dd>
                  <dt className="text-[var(--text-muted)]">Renews / ends</dt><dd>{fmtDate(g.subscription.period_end)}</dd>
                  <dt className="text-[var(--text-muted)]">Trial ends</dt><dd>{fmtDate(g.subscription.trial_ends_at)}</dd>
                  <dt className="text-[var(--text-muted)]">Type</dt><dd>{g.gym_type ?? "–"}</dd>
                  <dt className="text-[var(--text-muted)]">Lifetime free</dt><dd>{g.subscription.lifetime_free ? "Yes" : "No"}</dd>
                </dl>
                {can("billing.write") && (
                  <div className="mt-3 rounded-md border border-[var(--border)] p-3">
                    <p className="text-xs text-[var(--text-secondary)]">
                      {g.subscription.lifetime_free
                        ? "This gym uses REPSI free forever on the top plan. Ending it gives them 30 days before normal billing applies."
                        : "Partner or pilot gym? Make it free forever on the top plan. Payment history is kept and the change is audited."}
                    </p>
                    <Button size="sm" className="mt-2" variant={g.subscription.lifetime_free ? "outline" : "default"}
                      onClick={() => setDlg(g.subscription.lifetime_free ? "free_off" : "free_on")}>
                      {g.subscription.lifetime_free ? "End lifetime free" : "Make lifetime free"}
                    </Button>
                  </div>
                )}
                {can("billing.read") && <Link href="/superadmin/subscriptions" className="mt-3 inline-block text-xs text-[var(--primary-dark)] hover:underline">Manage in Subscriptions</Link>}
              </Card>
            </div>
          )}
          {tab === "team" && (
            <DataTable rows={g.team.map((t) => ({ ...t, id: t.user_id }))} columns={[
              { key: "name", header: "Name", render: (t) => <Link className="font-medium hover:underline" href={`/superadmin/users/${t.user_id}`}>{t.name}</Link> },
              { key: "email", header: "Email", hideBelow: "sm" },
              { key: "role", header: "Role", render: (t) => <Badge tone="primary">{t.role.toLowerCase()}</Badge> },
              { key: "active", header: "Access", render: (t) => <StatusBadge status={t.active ? "active" : "suspended"} /> },
            ]} empty={{ title: "No team members" }} />
          )}
          {(tab === "members" || tab === "trainers") && <People gymId={id} kind={tab} />}

          <ConfirmDialog open={dlg === "reject" || dlg === "pending"} onClose={() => setDlg(null)} destructive={dlg === "reject"} askReason reasonRequired
            title={dlg === "reject" ? "Reject and suspend this gym?" : "Put this gym on hold?"}
            description="The gym is deactivated immediately. Its data is kept and you can approve it again later." confirmLabel={dlg === "reject" ? "Reject gym" : "Put on hold"}
            onConfirm={(v) => decide(dlg === "reject" ? "reject" : "pending", v.reason)} />
          <ConfirmDialog open={dlg === "free_on" || dlg === "free_off"} onClose={() => setDlg(null)} destructive={dlg === "free_off"} askReason reasonRequired
            title={dlg === "free_on" ? `Make ${g.name} free for life?` : `End lifetime-free access for ${g.name}?`}
            description={dlg === "free_on"
              ? "The gym moves to the top plan with no end date. No trial expiry, renewal reminders or lockouts apply."
              : "The gym keeps its plan for 30 more days, then the normal subscription rules apply."}
            confirmLabel={dlg === "free_on" ? "Make lifetime free" : "End lifetime free"}
            onConfirm={(v) => setLifetimeFree(dlg === "free_on", v.reason)} />
          <EditGym open={dlg === "edit"} g={g} onClose={() => setDlg(null)} onDone={() => { setDlg(null); q.reload(); }} />
        </>
      )}
    </div>
  );
}

function People({ gymId, kind }: { gymId: string; kind: "members" | "trainers" }) {
  const [offset, setOffset] = useState(0);
  const [qs, setQs] = useState("");
  const list = useAsync(() => sa.page<Person>(`/superadmin/gym-ops/${gymId}/people`, { kind, q: qs, limit: 25, offset }), [gymId, kind, qs, offset]);
  return (
    <>
      {kind === "members" && <div className="mb-3 max-w-xs"><TextInput placeholder="Search members" value={qs} onChange={(e) => { setQs(e.target.value); setOffset(0); }} /></div>}
      <DataTable rows={list.data?.data ?? null} loading={list.loading} error={list.error} onRetry={list.reload} empty={{ title: `No ${kind}` }} columns={[
        { key: "name", header: "Name" }, { key: "email", header: "Email", hideBelow: "sm" },
        { key: "plan", header: kind === "members" ? "Plan" : "Specialisation", hideBelow: "md", render: (p) => p.plan ?? p.specialization ?? "–" },
        { key: "status", header: "Status", render: (p) => <StatusBadge status={p.status} /> },
      ]} />
      <Pager total={list.data?.total ?? null} limit={25} offset={offset} onChange={setOffset} />
    </>
  );
}

function EditGym({ open, g, onClose, onDone }: { open: boolean; g: Gym; onClose: () => void; onDone: () => void }) {
  const toast = useToast();
  const [v, setV] = useState({ name: g.name, email: g.email ?? "", phone: g.phone ?? "", city: g.city ?? "" });
  const [err, setErr] = useState("");
  const [busy, setBusy] = useState(false);
  const save = async () => {
    setBusy(true); setErr("");
    try {
      const body: Record<string, string> = {};
      (Object.keys(v) as (keyof typeof v)[]).forEach((k) => { if (v[k] && v[k] !== ((g as unknown as Record<string, string | undefined>)[k] ?? "")) body[k] = v[k]; });
      await sa.patch(`/superadmin/gym-ops/${g.id}`, body);
      toast.success("Gym updated");
      onDone();
    } catch (e) { setErr(e instanceof Error ? e.message : "Could not save"); } finally { setBusy(false); }
  };
  return (
    <Modal open={open} onClose={onClose} title="Edit gym" size="sm" footer={<><Button size="sm" variant="outline" onClick={onClose}>Cancel</Button><Button size="sm" loading={busy} onClick={save}>Save</Button></>}>
      <div className="space-y-3">
        {(["name", "email", "phone", "city"] as const).map((k) => <Field key={k} label={k[0].toUpperCase() + k.slice(1)}><TextInput value={v[k]} onChange={(e) => setV({ ...v, [k]: e.target.value })} /></Field>)}
        {err && <p role="alert" className="text-xs text-[var(--error)]">{err}</p>}
      </div>
    </Modal>
  );
}
