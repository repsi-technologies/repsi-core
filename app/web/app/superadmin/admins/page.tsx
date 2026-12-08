"use client";

import { useState } from "react";
import { Plus, ShieldCheck } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, ConfirmDialog, DataTable, EmptyBlock, ErrorBlock, Field, Modal, PageHeader, Select, StatusBadge, Tabs, TextInput,
  fmtDateTime, timeAgo, useAdmin, useAsync, useToast,
} from "@/components/superadmin/kit";

type Admin = {
  id: string; full_name: string; email: string; is_root: boolean; is_active: boolean; role_label: string; permissions: string[];
  two_factor_enabled: boolean; last_login?: string; last_active?: string; live_sessions: number; last_login_ip?: string;
};
type Catalog = { permissions: { key: string; description: string; root_only: boolean }[]; presets: Record<string, string[]> };
type Sess = { id: string; admin_id: string; admin_name: string; email: string; ip?: string; device?: string; created_at: string; last_used_at?: string; current: boolean };

export default function AdminsPage() {
  const { me, can } = useAdmin();
  const toast = useToast();
  const [tab, setTab] = useState<"admins" | "sessions" | "security">("admins");
  const isRoot = !!me?.is_root;
  const admins = useAsync(() => (isRoot ? sa.get<Admin[]>("/superadmin/admins") : Promise.resolve([] as Admin[])), [isRoot]);
  const catalog = useAsync(() => (isRoot ? sa.get<Catalog>("/superadmin/admins/permissions") : Promise.resolve(null)), [isRoot]);
  const sessions = useAsync(() => (can("security.manage") ? sa.get<Sess[]>("/superadmin/admins/sessions") : Promise.resolve([] as Sess[])), [can("security.manage")]);
  const [editing, setEditing] = useState<Admin | "new" | null>(null);
  const [action, setAction] = useState<{ kind: "remove" | "deactivate"; a: Admin } | null>(null);

  return (
    <div>
      <PageHeader
        title="Super admins"
        description="Only the root administrator can create, change or remove other administrators. Nobody can grant a permission they do not hold."
        actions={isRoot && <Button size="sm" onClick={() => setEditing("new")}><Plus /> Add admin</Button>}
      />
      <Tabs value={tab} onChange={setTab} tabs={[{ id: "admins", label: "Administrators" }, { id: "sessions", label: "Active sessions" }, { id: "security", label: "My security" }]} />

      {tab === "admins" && (!isRoot ? (
        <EmptyBlock title="Root administrator only" description="You can see your own permissions under My security." />
      ) : (
        <DataTable
          rows={admins.data} loading={admins.loading} error={admins.error} onRetry={admins.reload} empty={{ title: "No administrators" }}
          columns={[
            { key: "name", header: "Admin", render: (a: Admin) => <div><div className="font-medium">{a.full_name} {a.is_root && <Badge tone="primary">root</Badge>}</div><div className="text-xs text-[var(--text-muted)]">{a.email}</div></div> },
            { key: "role", header: "Role", hideBelow: "sm", render: (a: Admin) => <span className="capitalize">{a.role_label.replace(/_/g, " ")}</span> },
            { key: "perm", header: "Permissions", hideBelow: "lg", render: (a: Admin) => `${a.permissions.length}` },
            { key: "2fa", header: "2FA", hideBelow: "md", render: (a: Admin) => <Badge tone={a.two_factor_enabled ? "success" : "warning"}>{a.two_factor_enabled ? "on" : "off"}</Badge> },
            { key: "last", header: "Last active", hideBelow: "md", render: (a: Admin) => timeAgo(a.last_active) },
            { key: "status", header: "Status", render: (a: Admin) => <StatusBadge status={a.is_active ? "active" : "suspended"} /> },
            {
              key: "act", header: "", render: (a: Admin) => a.is_root || a.id === me?.id ? null : (
                <div className="flex justify-end gap-1.5">
                  <Button size="sm" variant="outline" onClick={() => setEditing(a)}>Edit</Button>
                  {a.is_active
                    ? <Button size="sm" variant="outline" onClick={() => setAction({ kind: "deactivate", a })}>Deactivate</Button>
                    : <Button size="sm" variant="outline" onClick={() => sa.post(`/superadmin/admins/${a.id}/reactivate`).then(() => { toast.success("Admin reactivated"); admins.reload(); }).catch((e) => toast.error(e.message))}>Reactivate</Button>}
                  <Button size="sm" variant="destructive" onClick={() => setAction({ kind: "remove", a })}>Remove</Button>
                </div>
              ),
            },
          ]}
        />
      ))}

      {tab === "sessions" && (!can("security.manage") ? <EmptyBlock title="You do not have permission to view sessions" /> : sessions.error ? <ErrorBlock message={sessions.error} onRetry={sessions.reload} /> : (
        <DataTable rows={sessions.data} loading={sessions.loading} empty={{ title: "No active admin sessions" }} columns={[
          { key: "admin", header: "Admin", render: (s: Sess) => <div><div className="font-medium">{s.admin_name} {s.current && <Badge tone="success">this session</Badge>}</div><div className="text-xs text-[var(--text-muted)]">{s.email}</div></div> },
          { key: "ip", header: "IP", hideBelow: "sm", render: (s: Sess) => s.ip ?? "–" },
          { key: "dev", header: "Device", hideBelow: "lg", render: (s: Sess) => <span className="block max-w-[260px] truncate">{s.device ?? "–"}</span> },
          { key: "used", header: "Last used", render: (s: Sess) => timeAgo(s.last_used_at) },
          { key: "act", header: "", render: (s: Sess) => !s.current && (
            <Button size="sm" variant="outline" onClick={() => sa.post(`/superadmin/admins/sessions/${s.id}/revoke`).then(() => { toast.success("Session revoked"); sessions.reload(); }).catch((e) => toast.error(e.message))}>Revoke</Button>
          ) },
        ]} />
      ))}

      {tab === "security" && <MySecurity />}

      <AdminForm target={editing} catalog={catalog.data} onClose={() => setEditing(null)} onDone={() => { setEditing(null); admins.reload(); }} />
      <ConfirmDialog
        open={!!action} onClose={() => setAction(null)} destructive askReason reasonRequired={action?.kind === "remove"} askPassword={action?.kind === "remove"}
        title={action?.kind === "remove" ? `Remove ${action.a.full_name} as super admin?` : `Deactivate ${action?.a.full_name}?`}
        description={action?.kind === "remove" ? "They lose all administrator access and their sessions end. The account stays as an ordinary user. Enter your password to confirm." : "They are signed out immediately and cannot sign in until reactivated."}
        confirmLabel={action?.kind === "remove" ? "Remove admin" : "Deactivate"}
        onConfirm={async (v) => {
          if (action!.kind === "remove") await sa.post(`/superadmin/admins/${action!.a.id}/remove`, { password: v.password, reason: v.reason });
          else await sa.post(`/superadmin/admins/${action!.a.id}/deactivate`);
          toast.success(action!.kind === "remove" ? "Admin removed" : "Admin deactivated");
          admins.reload();
        }}
      />
    </div>
  );
}

function AdminForm({ target, catalog, onClose, onDone }: { target: Admin | "new" | null; catalog: Catalog | null; onClose: () => void; onDone: () => void }) {
  const toast = useToast();
  const isNew = target === "new";
  const a = target && target !== "new" ? target : null;
  const [v, setV] = useState({ full_name: "", email: "", password: "", preset: "read_only" });
  const [perms, setPerms] = useState<Set<string>>(new Set());
  const [custom, setCustom] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState("");
  const [seed, setSeed] = useState<unknown>(null);
  if (target !== seed) {
    setSeed(target);
    setErr(""); setCustom(false);
    setV({ full_name: a?.full_name ?? "", email: a?.email ?? "", password: "", preset: "read_only" });
    setPerms(new Set(a?.permissions ?? catalog?.presets.read_only ?? []));
  }
  const choosePreset = (p: string) => { setV({ ...v, preset: p }); setPerms(new Set(catalog?.presets[p] ?? [])); setCustom(false); };
  const save = async () => {
    setBusy(true); setErr("");
    try {
      const access = custom || (a && !Object.keys(catalog?.presets ?? {}).includes(v.preset)) ? { permissions: [...perms] } : { preset: v.preset };
      if (isNew) await sa.post("/superadmin/admins", { full_name: v.full_name, email: v.email, password: v.password || undefined, ...access });
      else await sa.patch(`/superadmin/admins/${a!.id}`, { full_name: v.full_name, ...(custom ? { permissions: [...perms] } : { preset: v.preset }) });
      toast.success(isNew ? "Administrator created" : "Administrator updated");
      onDone();
    } catch (e) { setErr(e instanceof Error ? e.message : "Could not save"); } finally { setBusy(false); }
  };
  return (
    <Modal open={!!target} onClose={onClose} title={isNew ? "Add super admin" : `Edit ${a?.full_name}`} size="lg"
      footer={<><Button size="sm" variant="outline" onClick={onClose}>Cancel</Button><Button size="sm" loading={busy} disabled={!v.full_name || (isNew && !v.email)} onClick={save}>{isNew ? "Create admin" : "Save changes"}</Button></>}>
      <div className="space-y-4">
        <div className="grid gap-3 sm:grid-cols-2">
          <Field label="Full name"><TextInput value={v.full_name} onChange={(e) => setV({ ...v, full_name: e.target.value })} /></Field>
          {isNew && <Field label="Email"><TextInput type="email" value={v.email} onChange={(e) => setV({ ...v, email: e.target.value })} /></Field>}
          {isNew && <Field label="Password" hint="At least 10 characters. Needed for a new account; leave empty to promote an existing user."><TextInput type="password" value={v.password} onChange={(e) => setV({ ...v, password: e.target.value })} autoComplete="new-password" /></Field>}
          <Field label="Role preset"><Select value={v.preset} onChange={(e) => choosePreset(e.target.value)}>{Object.keys(catalog?.presets ?? {}).map((p) => <option key={p} value={p}>{p.replace(/_/g, " ")}</option>)}</Select></Field>
        </div>
        <div>
          <label className="mb-2 flex items-center gap-2 text-sm"><input type="checkbox" checked={custom} onChange={(e) => setCustom(e.target.checked)} /> Customise individual permissions</label>
          <div className="grid gap-1.5 sm:grid-cols-2">
            {(catalog?.permissions ?? []).map((p) => (
              <label key={p.key} className={`flex items-start gap-2 rounded-lg border border-[var(--border)] p-2 text-xs ${!custom || p.root_only ? "opacity-60" : ""}`}>
                <input type="checkbox" disabled={!custom || p.root_only} checked={perms.has(p.key)} onChange={(e) => { const n = new Set(perms); e.target.checked ? n.add(p.key) : n.delete(p.key); setPerms(n); }} />
                <span><b className="font-medium">{p.key}</b><br /><span className="text-[var(--text-muted)]">{p.description}</span></span>
              </label>
            ))}
          </div>
        </div>
        {err && <p role="alert" className="text-xs text-[var(--error)]">{err}</p>}
      </div>
    </Modal>
  );
}

function MySecurity() {
  const { me } = useAdmin();
  const toast = useToast();
  const [setup, setSetup] = useState<{ secret: string; otpauth_uri: string } | null>(null);
  const [code, setCode] = useState("");
  const [pw, setPw] = useState("");
  const [on, setOn] = useState<boolean | null>(null);
  const enabled = on ?? me?.two_factor_enabled ?? false;
  const run = (fn: () => Promise<unknown>) => fn().catch((e) => toast.error(e instanceof Error ? e.message : "Failed"));
  return (
    <div className="grid gap-4 lg:grid-cols-2">
      <Card title="Two-factor authentication" actions={<Badge tone={enabled ? "success" : "warning"}>{enabled ? "enabled" : "off"}</Badge>}>
        {enabled ? (
          <div className="space-y-3 text-sm">
            <p className="text-[var(--text-secondary)]">Sign-in asks for a code from your authenticator app. To turn it off, confirm your password and a current code.</p>
            <Field label="Password"><TextInput type="password" value={pw} onChange={(e) => setPw(e.target.value)} /></Field>
            <Field label="Authenticator code"><TextInput inputMode="numeric" value={code} onChange={(e) => setCode(e.target.value)} /></Field>
            <Button size="sm" variant="destructive" disabled={!pw || code.length < 6} onClick={() => run(async () => { await sa.post("/superadmin/admins/me/2fa/disable", { password: pw, code }); setOn(false); setPw(""); setCode(""); toast.success("Two-factor turned off"); })}>Turn off</Button>
          </div>
        ) : setup ? (
          <div className="space-y-3 text-sm">
            <p>Add this key to an authenticator app (Google Authenticator, 1Password, Authy), then enter the 6-digit code.</p>
            <code className="block break-all rounded-md bg-[var(--surface-secondary)] p-3 font-mono select-all">{setup.secret}</code>
            <a className="text-xs text-[var(--primary-dark)] underline" href={setup.otpauth_uri}>Open in authenticator app</a>
            <Field label="Code"><TextInput inputMode="numeric" value={code} onChange={(e) => setCode(e.target.value)} /></Field>
            <Button size="sm" disabled={code.length < 6} onClick={() => run(async () => { await sa.post("/superadmin/admins/me/2fa/enable", { code }); setOn(true); setSetup(null); setCode(""); toast.success("Two-factor enabled"); })}><ShieldCheck /> Enable</Button>
          </div>
        ) : (
          <div className="space-y-3 text-sm">
            <p className="text-[var(--text-secondary)]">Protect your administrator account with a time-based one-time code.</p>
            <Button size="sm" onClick={() => run(async () => setSetup(await sa.post("/superadmin/admins/me/2fa/setup")))}>Set up two-factor</Button>
          </div>
        )}
      </Card>
      <Card title="Your access">
        <p className="mb-2 text-sm">{me?.is_root ? "Root administrator: every permission." : `${me?.permissions.length ?? 0} permissions granted.`}</p>
        <div className="flex flex-wrap gap-1.5">{(me?.permissions ?? []).map((p) => <Badge key={p}>{p}</Badge>)}</div>
        <p className="mt-3 text-xs text-[var(--text-muted)]">Signed in as {me?.email}. Last check {fmtDateTime(new Date().toISOString())}.</p>
      </Card>
    </div>
  );
}
