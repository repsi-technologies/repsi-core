"use client";

import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { Download, Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, ConfirmDialog, DataTable, Field, FilterBar, Modal, PageHeader, Pager, Select, StatusBadge, Tabs, TextInput,
  fmtDate, fmtNum, timeAgo, useAdmin, useAsync, useDebounced, useToast,
} from "@/components/superadmin/kit";

export type UserRow = {
  id: string; rep_id?: string; full_name: string; email: string; phone?: string; created_at: string; role: string; mode: string;
  account_type: string; gym_name?: string | null; subscription_status?: string | null; last_login?: string | null; last_active?: string | null;
  total_workouts: number; status: string; email_verified: boolean;
};
type Segment = { kind: string; label: string; count: number };

const LIMIT = 25;

export default function UsersPage() {
  const router = useRouter();
  const { can } = useAdmin();
  const toast = useToast();
  const [tab, setTab] = useState<"directory" | "segments">("directory");
  const [q, setQ] = useState("");
  const dq = useDebounced(q);
  const [f, setF] = useState({ role: "", status: "", mode: "", activity: "", sort: "newest" });
  const [offset, setOffset] = useState(0);
  const [sel, setSel] = useState<Set<string>>(new Set());
  const [creating, setCreating] = useState(false);
  const [bulk, setBulk] = useState<null | "suspend" | "reactivate">(null);
  const [segment, setSegment] = useState<string>("");

  useEffect(() => setOffset(0), [dq, f.role, f.status, f.mode, f.activity, f.sort]);

  const list = useAsync(
    () => sa.page<UserRow>("/superadmin/accounts", { q: dq, ...f, limit: LIMIT, offset }),
    [dq, f.role, f.status, f.mode, f.activity, f.sort, offset],
  );
  const segments = useAsync(() => sa.get<Segment[]>("/superadmin/accounts/segments"), []);
  const seg = useAsync(
    async () => (segment ? sa.get<{ total: number; items: UserRow[] }>("/superadmin/accounts/segments", { kind: segment, limit: 100 }) : null),
    [segment],
  );

  const exportUsers = async (format: "csv" | "xlsx") => {
    try {
      await sa.download("/superadmin/accounts/export", { q: dq, ...f, ids: [...sel].join(","), format }, `repsi-users.${format}`);
      toast.success("Export ready");
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Export failed");
    }
  };

  const cols = [
    {
      key: "name", header: "User",
      render: (u: UserRow) => (
        <div className="min-w-0">
          <div className="font-medium truncate">{u.full_name}</div>
          <div className="text-xs text-[var(--text-muted)] truncate">{u.email}</div>
        </div>
      ),
    },
    { key: "role", header: "Role", render: (u: UserRow) => <Badge tone="primary">{u.role.replace("_", " ").toLowerCase()}</Badge> },
    { key: "mode", header: "Mode", hideBelow: "md" as const, render: (u: UserRow) => <span className="capitalize">{u.mode}{u.gym_name ? ` · ${u.gym_name}` : ""}</span> },
    { key: "sub", header: "Plan", hideBelow: "lg" as const, render: (u: UserRow) => (u.subscription_status ? <StatusBadge status={u.subscription_status} /> : "–") },
    { key: "workouts", header: "Workouts", hideBelow: "lg" as const, render: (u: UserRow) => fmtNum(u.total_workouts) },
    { key: "last", header: "Last active", hideBelow: "sm" as const, render: (u: UserRow) => timeAgo(u.last_active) },
    { key: "reg", header: "Joined", hideBelow: "md" as const, render: (u: UserRow) => fmtDate(u.created_at) },
    { key: "status", header: "Status", render: (u: UserRow) => <StatusBadge status={u.status} /> },
  ];

  return (
    <div>
      <PageHeader
        title="Users"
        description="Every account on the platform. Open a user to see their profile, timeline and take action."
        actions={
          <>
            {can("analytics.export") && (
              <>
                <Button size="sm" variant="secondary" onClick={() => exportUsers("csv")}><Download /> CSV</Button>
                <Button size="sm" variant="secondary" onClick={() => exportUsers("xlsx")}><Download /> Excel</Button>
              </>
            )}
            {can("users.write") && <Button size="sm" onClick={() => setCreating(true)}><Plus /> Add user</Button>}
          </>
        }
      />
      <Tabs tabs={[{ id: "directory", label: "Directory" }, { id: "segments", label: "Monitoring segments" }]} value={tab} onChange={setTab} />

      {tab === "directory" ? (
        <>
          <FilterBar>
            <Field label="Search" className="w-full sm:w-64"><TextInput placeholder="Name, email, phone, ID" value={q} onChange={(e) => setQ(e.target.value)} /></Field>
            <Field label="Role">
              <Select value={f.role} onChange={(e) => setF({ ...f, role: e.target.value })}>
                <option value="">All roles</option>
                {["OWNER", "ADMIN", "MANAGER", "TRAINER", "STAFF", "USER", "INDIVIDUAL", "SUPER_ADMIN"].map((r) => <option key={r} value={r}>{r.replace("_", " ").toLowerCase()}</option>)}
              </Select>
            </Field>
            <Field label="Status">
              <Select value={f.status} onChange={(e) => setF({ ...f, status: e.target.value })}>
                <option value="">Any status</option>
                {["active", "suspended", "blocked", "deleted"].map((r) => <option key={r} value={r}>{r}</option>)}
              </Select>
            </Field>
            <Field label="Mode">
              <Select value={f.mode} onChange={(e) => setF({ ...f, mode: e.target.value })}>
                <option value="">Gym or individual</option><option value="gym">Gym</option><option value="individual">Individual</option>
              </Select>
            </Field>
            <Field label="Activity">
              <Select value={f.activity} onChange={(e) => setF({ ...f, activity: e.target.value })}>
                <option value="">Any</option>
                <option value="active_7">Active last 7 days</option><option value="active_30">Active last 30 days</option>
                <option value="inactive_7">Inactive 7+ days</option><option value="inactive_30">Inactive 30+ days</option>
                <option value="inactive_90">Inactive 90+ days</option><option value="never_active">Never active</option>
              </Select>
            </Field>
            <Field label="Sort">
              <Select value={f.sort} onChange={(e) => setF({ ...f, sort: e.target.value })}>
                <option value="newest">Newest</option><option value="oldest">Oldest</option><option value="name">Name</option><option value="last_active">Last active</option>
              </Select>
            </Field>
          </FilterBar>

          {sel.size > 0 && can("users.write") && (
            <div className="mb-3 flex flex-wrap items-center gap-2 rounded-[10px] border border-[var(--border)] bg-[var(--surface-secondary)] px-3 py-2 text-sm">
              <span>{sel.size} selected</span>
              <Button size="sm" variant="outline" onClick={() => setBulk("suspend")}>Suspend</Button>
              <Button size="sm" variant="outline" onClick={() => setBulk("reactivate")}>Reactivate</Button>
              <Button size="sm" variant="ghost" onClick={() => setSel(new Set())}>Clear</Button>
            </div>
          )}
          <DataTable
            columns={cols} rows={list.data?.data ?? null} loading={list.loading} error={list.error} onRetry={list.reload}
            empty={{ title: "No users match these filters" }} onRowClick={(u) => router.push(`/superadmin/users/${u.id}`)}
            selectable={can("users.write")} selected={sel} onSelect={setSel}
          />
          <Pager total={list.data?.total ?? null} limit={LIMIT} offset={offset} onChange={setOffset} />
        </>
      ) : (
        <div className="grid gap-4 lg:grid-cols-[320px_1fr]">
          <Card title="Segments">
            <ul className="space-y-1">
              {(segments.data ?? []).map((s) => (
                <li key={s.kind}>
                  <button onClick={() => setSegment(s.kind)} className={`w-full rounded-lg px-3 py-2 text-left text-sm hover:bg-[var(--surface-secondary)] ${segment === s.kind ? "bg-[var(--primary-soft)]" : ""}`}>
                    <div className="flex justify-between gap-2"><span>{s.label}</span><Badge>{fmtNum(s.count)}</Badge></div>
                  </button>
                </li>
              ))}
              {segments.error && <p className="text-sm text-[var(--error)]">{segments.error}</p>}
            </ul>
          </Card>
          <div>
            {!segment ? <p className="text-sm text-[var(--text-muted)]">Choose a segment to see who is in it.</p> : (
              <DataTable columns={cols.slice(0, 2).concat(cols.slice(5, 6))} rows={seg.data?.items ?? null} loading={seg.loading} error={seg.error}
                onRetry={seg.reload} empty={{ title: "Nobody in this segment" }} onRowClick={(u) => router.push(`/superadmin/users/${u.id}`)} />
            )}
          </div>
        </div>
      )}

      <CreateUser open={creating} onClose={() => setCreating(false)} onDone={() => { setCreating(false); list.reload(); }} />
      <ConfirmDialog
        open={!!bulk} onClose={() => setBulk(null)} destructive={bulk === "suspend"} askReason reasonRequired={bulk === "suspend"}
        title={bulk === "suspend" ? `Suspend ${sel.size} users?` : `Reactivate ${sel.size} users?`}
        description="Each account is changed on its own. Anything that cannot be changed is reported afterwards."
        confirmLabel={bulk === "suspend" ? "Suspend users" : "Reactivate users"}
        onConfirm={async (v) => {
          const r = await sa.post<{ done: number; failed: { id: string; error: string }[] }>("/superadmin/accounts/bulk", { ids: [...sel], action: bulk, reason: v.reason || undefined });
          if (r.failed.length) toast.error(`${r.done} done, ${r.failed.length} failed: ${r.failed[0].error}`);
          else toast.success(`${r.done} users updated`);
          setSel(new Set());
          list.reload();
        }}
      />
    </div>
  );
}

function CreateUser({ open, onClose, onDone }: { open: boolean; onClose: () => void; onDone: () => void }) {
  const toast = useToast();
  const [v, setV] = useState({ full_name: "", email: "", account_type: "independent", password: "" });
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState("");
  const [temp, setTemp] = useState<string | null>(null);
  useEffect(() => { if (open) { setV({ full_name: "", email: "", account_type: "independent", password: "" }); setErr(""); setTemp(null); } }, [open]);
  const submit = async () => {
    setBusy(true); setErr("");
    try {
      const r = await sa.post<{ temporary_password: string | null }>("/superadmin/accounts", { ...v, password: v.password || undefined });
      toast.success("User created");
      if (r.temporary_password) setTemp(r.temporary_password); else onDone();
    } catch (e) { setErr(e instanceof Error ? e.message : "Could not create user"); } finally { setBusy(false); }
  };
  return (
    <Modal open={open} onClose={temp ? onDone : onClose} title="Add user" size="sm"
      footer={temp ? <Button size="sm" onClick={onDone}>Done</Button> : <><Button size="sm" variant="outline" onClick={onClose}>Cancel</Button><Button size="sm" loading={busy} disabled={!v.full_name || !v.email} onClick={submit}>Create user</Button></>}>
      {temp ? (
        <div className="space-y-2 text-sm">
          <p>Share this temporary password with the user securely. It is shown once and is not stored.</p>
          <code className="block rounded-md bg-[var(--surface-secondary)] p-3 font-mono text-base select-all">{temp}</code>
        </div>
      ) : (
        <div className="space-y-3">
          <Field label="Full name"><TextInput value={v.full_name} onChange={(e) => setV({ ...v, full_name: e.target.value })} /></Field>
          <Field label="Email"><TextInput type="email" value={v.email} onChange={(e) => setV({ ...v, email: e.target.value })} /></Field>
          <Field label="Account type"><Select value={v.account_type} onChange={(e) => setV({ ...v, account_type: e.target.value })}><option value="independent">Independent (personal fitness)</option><option value="unassigned">No workspace yet</option></Select></Field>
          <Field label="Password" hint="Leave empty to generate a temporary password."><TextInput type="password" minLength={8} value={v.password} onChange={(e) => setV({ ...v, password: e.target.value })} autoComplete="new-password" /></Field>
          {err && <p role="alert" className="text-xs text-[var(--error)]">{err}</p>}
        </div>
      )}
    </Modal>
  );
}
