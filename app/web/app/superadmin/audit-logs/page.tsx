"use client";

import { useEffect, useState } from "react";
import { Download } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, DataTable, EmptyBlock, ErrorBlock, Field, FilterBar, Modal, PageHeader, Pager, Select, StatusBadge, Tabs, TextInput,
  fmtDateTime, useAdmin, useAsync, useDebounced, useToast,
} from "@/components/superadmin/kit";

type Ev = {
  id: string; action: string; actor_name?: string; actor_email?: string; resource_type?: string; resource_id?: string; outcome: string;
  ip_address?: string; created_at: string; before?: unknown; after?: unknown; note?: string;
};
type Alerts = { count: number; alerts: { severity: string; type: string; at: string; message: string; ips: string[] }[] };
const LIMIT = 50;

export default function AuditLogsPage() {
  const { can } = useAdmin();
  const toast = useToast();
  const [tab, setTab] = useState<"events" | "alerts">("events");
  const [q, setQ] = useState("");
  const dq = useDebounced(q);
  const [f, setF] = useState({ action: "", outcome: "", resource_type: "", start: "", end: "" });
  const [offset, setOffset] = useState(0);
  const [open, setOpen] = useState<Ev | null>(null);
  useEffect(() => setOffset(0), [dq, f.action, f.outcome, f.resource_type, f.start, f.end]);

  const actions = useAsync(() => sa.get<string[]>("/superadmin/audit/actions"), []);
  const list = useAsync(() => sa.page<Ev>("/superadmin/audit/events", { q: dq, ...f, limit: LIMIT, offset }), [dq, f.action, f.outcome, f.resource_type, f.start, f.end, offset]);
  const alerts = useAsync(() => sa.get<Alerts>("/superadmin/audit/security/alerts", { hours: 72 }), []);

  const exportCsv = async () => {
    try {
      await sa.download("/superadmin/audit/events/export", { q: dq, ...f }, "repsi-audit-log.csv");
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Export failed");
    }
  };

  return (
    <div>
      <PageHeader
        title="Audit logs & security"
        description="Every administrator action is recorded with who, what, when, where from and before/after values. Entries cannot be edited."
        actions={can("analytics.export") && <Button size="sm" variant="secondary" onClick={exportCsv}><Download /> Export CSV</Button>}
      />
      <Tabs value={tab} onChange={setTab} tabs={[{ id: "events", label: "Activity" }, { id: "alerts", label: "Security alerts", badge: alerts.data?.count }]} />

      {tab === "events" ? (
        <>
          <FilterBar>
            <Field label="Search" className="w-full sm:w-56"><TextInput value={q} onChange={(e) => setQ(e.target.value)} placeholder="Action, target, note" /></Field>
            <Field label="Action">
              <Select value={f.action} onChange={(e) => setF({ ...f, action: e.target.value })}>
                <option value="">All actions</option>
                {(actions.data ?? []).map((a) => <option key={a} value={a}>{a.replace(/_/g, " ").toLowerCase()}</option>)}
              </Select>
            </Field>
            <Field label="Outcome">
              <Select value={f.outcome} onChange={(e) => setF({ ...f, outcome: e.target.value })}>
                <option value="">Any</option><option value="success">Success</option><option value="failure">Failure</option><option value="denied">Denied</option>
              </Select>
            </Field>
            <Field label="Target">
              <Select value={f.resource_type} onChange={(e) => setF({ ...f, resource_type: e.target.value })}>
                <option value="">Any</option>
                {["user", "gym", "admin", "campaign", "feature", "setting", "subscription", "coupon", "shop_offer", "audit"].map((t) => <option key={t} value={t}>{t}</option>)}
              </Select>
            </Field>
            <Field label="From"><TextInput type="date" value={f.start} onChange={(e) => setF({ ...f, start: e.target.value })} className="w-36" /></Field>
            <Field label="To"><TextInput type="date" value={f.end} onChange={(e) => setF({ ...f, end: e.target.value })} className="w-36" /></Field>
          </FilterBar>
          <DataTable
            rows={list.data?.data ?? null} loading={list.loading} error={list.error} onRetry={list.reload} empty={{ title: "No matching activity" }}
            onRowClick={setOpen}
            columns={[
              { key: "time", header: "When", render: (e: Ev) => <span className="whitespace-nowrap">{fmtDateTime(e.created_at)}</span> },
              { key: "actor", header: "Admin", render: (e: Ev) => e.actor_name ?? e.actor_email ?? "system" },
              { key: "action", header: "Action", render: (e: Ev) => <span className="capitalize">{e.action.replace(/_/g, " ").toLowerCase()}</span> },
              { key: "target", header: "Target", hideBelow: "md", render: (e: Ev) => (e.resource_type ? `${e.resource_type} ${(e.resource_id ?? "").slice(0, 8)}` : "–") },
              { key: "ip", header: "IP", hideBelow: "lg", render: (e: Ev) => e.ip_address ?? "–" },
              { key: "outcome", header: "Outcome", render: (e: Ev) => <StatusBadge status={e.outcome === "failure" ? "failed" : e.outcome} /> },
            ]}
          />
          <Pager total={list.data?.total ?? null} limit={LIMIT} offset={offset} onChange={setOffset} />
        </>
      ) : alerts.error ? <ErrorBlock message={alerts.error} onRetry={alerts.reload} /> : !alerts.data?.alerts.length ? (
        <EmptyBlock title="No suspicious activity in the last 72 hours" description="Failed sign-in bursts, new devices, repeated denied access and rapid destructive actions appear here." />
      ) : (
        <div className="space-y-2">
          {alerts.data.alerts.map((a, i) => (
            <Card key={i}>
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div className="flex items-center gap-2"><Badge tone={a.severity === "high" ? "error" : "warning"}>{a.severity}</Badge><span className="text-sm">{a.message}</span></div>
                <span className="text-xs text-[var(--text-muted)]">{fmtDateTime(a.at)}</span>
              </div>
              {a.ips.length > 0 && <p className="mt-1 text-xs text-[var(--text-muted)]">IP: {a.ips.join(", ")}</p>}
            </Card>
          ))}
        </div>
      )}

      <Modal open={!!open} onClose={() => setOpen(null)} title="Audit entry" size="md">
        {open && (
          <div className="space-y-3 text-sm">
            <dl className="grid grid-cols-[110px_1fr] gap-y-1.5">
              <dt className="text-[var(--text-muted)]">Action</dt><dd>{open.action}</dd>
              <dt className="text-[var(--text-muted)]">Admin</dt><dd>{open.actor_name ?? "system"} {open.actor_email && `(${open.actor_email})`}</dd>
              <dt className="text-[var(--text-muted)]">When</dt><dd>{fmtDateTime(open.created_at)}</dd>
              <dt className="text-[var(--text-muted)]">IP address</dt><dd>{open.ip_address ?? "–"}</dd>
              <dt className="text-[var(--text-muted)]">Target</dt><dd className="break-all">{open.resource_type} {open.resource_id}</dd>
              {open.note && <><dt className="text-[var(--text-muted)]">Note</dt><dd>{open.note}</dd></>}
            </dl>
            {(["before", "after"] as const).map((k) => open[k] != null && (
              <div key={k}><div className="mb-1 text-xs font-medium capitalize text-[var(--text-secondary)]">{k}</div>
                <pre className="max-h-48 overflow-auto rounded-md bg-[var(--surface-secondary)] p-3 text-xs">{JSON.stringify(open[k], null, 2)}</pre></div>
            ))}
          </div>
        )}
      </Modal>
    </div>
  );
}
