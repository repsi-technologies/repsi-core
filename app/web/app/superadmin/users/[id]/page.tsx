"use client";

import Link from "next/link";
import { useParams, useRouter } from "next/navigation";
import { useState } from "react";
import { ArrowLeft, Eye, KeyRound, ShieldAlert, UserCheck } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import { getAuthCookie } from "@/lib/auth";
import { applySession, type SessionToken } from "@/lib/auth-client";
import {
  Badge, Card, ConfirmDialog, EmptyBlock, ErrorBlock, Field, Modal, SkeletonRows, StatusBadge, Tabs, TextArea, TextInput,
  fmtDateTime, fmtNum, useAdmin, useAsync, useToast,
} from "@/components/superadmin/kit";

type Profile = {
  id: string; rep_id?: string; full_name: string; email: string; phone?: string; created_at: string; role: string; mode: string;
  account_type: string; status: string; email_verified: boolean; admin_verified: boolean; last_login?: string; last_active?: string; total_workouts: number;
  subscription_status?: string; gym_name?: string; preferred_language?: string;
  personal: { fitness_mode?: string; status_reason?: string };
  fitness_profile: Record<string, unknown> | null;
  goals_progress: { goal?: string; latest_measurements: { metric: string; value: number; unit: string; measured_on: string }[] };
  workouts: { total: number; personal: { id: string; type: string; title: string; started_at: string; duration_seconds?: number; calories_kcal?: number }[]; gym: { id: string; day: string; status: string; started_at: string }[] };
  memberships: { workspace_id: string; gym_name: string; role: string; active: boolean; plan?: string; plan_status?: string; period_end?: string }[];
  payments: { id: string; amount: number; currency: string; status: string; method?: string; created_at: string; failure_reason?: string }[];
  affiliate_activity: { available: boolean; note: string };
  login_history: { id: string; at: string; ip?: string; device?: string; revoked: boolean; revoked_reason?: string }[];
  devices: { platform: string; last_seen_at?: string; revoked: boolean }[];
  support_requests: { id: string; number: string; subject: string; status: string; priority: string; created_at: string }[];
  restrictions: { status: string; reason?: string; changed_at?: string };
  activity_logs: { id: string; action: string; outcome: string; at: string; admin?: string }[];
  timeline: { at: string; type: string; text: string }[];
};

type Tab = "timeline" | "fitness" | "gyms" | "billing" | "security" | "support" | "admin";

export default function UserProfilePage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const { can } = useAdmin();
  const toast = useToast();
  const [tab, setTab] = useState<Tab>("timeline");
  const q = useAsync(() => sa.get<Profile>(`/superadmin/accounts/${id}`), [id]);
  const [dlg, setDlg] = useState<null | "suspend" | "block" | "delete" | "edit" | "support" | "reset">(null);
  const p = q.data;

  const act = async (fn: () => Promise<unknown>, ok: string) => {
    await fn();
    toast.success(ok);
    q.reload();
  };

  return (
    <div>
      <Link href="/superadmin/users" className="mb-3 inline-flex items-center gap-1 text-xs text-[var(--text-secondary)] hover:text-[var(--text)]"><ArrowLeft className="h-3.5 w-3.5" /> All users</Link>
      {q.error ? <ErrorBlock message={q.error} onRetry={q.reload} /> : !p ? <SkeletonRows rows={6} /> : (
        <>
          <div className="mb-5 flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
            <div>
              <h1 className="text-2xl font-semibold">{p.full_name}</h1>
              <p className="text-sm text-[var(--text-secondary)]">{p.email}{p.phone ? ` · ${p.phone}` : ""}</p>
              <div className="mt-2 flex flex-wrap gap-1.5">
                <StatusBadge status={p.status} />
                <Badge tone="primary">{p.role.replace("_", " ").toLowerCase()}</Badge>
                <Badge>{p.mode}</Badge>
                <Badge tone={p.email_verified ? "success" : "warning"}>{p.email_verified ? "verified" : "unverified"}</Badge>
                {p.rep_id && <Badge>REP ID {p.rep_id}</Badge>}
              </div>
            </div>
            <div className="flex flex-wrap gap-2">
              {can("users.impersonate") && p.status === "active" && <Button size="sm" variant="secondary" onClick={() => setDlg("support")}><Eye /> Support mode</Button>}
              {can("users.write") && (
                <>
                  <Button size="sm" variant="outline" onClick={() => setDlg("edit")}>Edit</Button>
                  <Button size="sm" variant="outline" onClick={() => setDlg("reset")}><KeyRound /> Reset password</Button>
                  <Button size="sm" variant="outline" onClick={() => act(() => sa.post(`/superadmin/accounts/${id}/verify`, { verified: !p.email_verified }), "Verification updated")}><UserCheck /> {p.email_verified ? "Unverify" : "Verify"}</Button>
                  {p.status === "active" ? (
                    <>
                      <Button size="sm" variant="outline" onClick={() => setDlg("suspend")}>Suspend</Button>
                      <Button size="sm" variant="destructive" onClick={() => setDlg("block")}><ShieldAlert /> Block</Button>
                    </>
                  ) : p.status === "blocked" ? (
                    <Button size="sm" onClick={() => act(() => sa.post(`/superadmin/accounts/${id}/status`, { action: "unblock" }), "User unblocked")}>Unblock</Button>
                  ) : p.status === "suspended" ? (
                    <Button size="sm" onClick={() => act(() => sa.post(`/superadmin/accounts/${id}/status`, { action: "reactivate" }), "User reactivated")}>Reactivate</Button>
                  ) : null}
                </>
              )}
              {can("users.delete") && (p.status === "deleted" ? (
                <Button size="sm" onClick={() => act(() => sa.post(`/superadmin/accounts/${id}/restore`), "Account restored")}>Restore</Button>
              ) : <Button size="sm" variant="destructive" onClick={() => setDlg("delete")}>Delete</Button>)}
            </div>
          </div>
          {p.restrictions.reason && <p className="mb-4 rounded-md bg-[var(--warning-soft)] p-3 text-sm text-[var(--warning)]">Restriction reason: {p.restrictions.reason}</p>}

          <div className="mb-5 grid grid-cols-2 gap-3 lg:grid-cols-4 text-sm">
            {[["Joined", fmtDateTime(p.created_at)], ["Last login", fmtDateTime(p.last_login)], ["Last active", fmtDateTime(p.last_active)], ["Workouts", fmtNum(p.total_workouts)]].map(([k, v]) => (
              <div key={k} className="rounded-[10px] border border-[var(--border)] p-3"><div className="text-xs text-[var(--text-muted)]">{k}</div><div className="font-medium">{v}</div></div>
            ))}
          </div>

          <Tabs<Tab>
            value={tab} onChange={setTab}
            tabs={[
              { id: "timeline", label: "Timeline" }, { id: "fitness", label: "Fitness" }, { id: "gyms", label: "Gyms", badge: p.memberships.length },
              { id: "billing", label: "Billing", badge: p.payments.length }, { id: "security", label: "Logins & devices" },
              { id: "support", label: "Support", badge: p.support_requests.length }, { id: "admin", label: "Admin activity", badge: p.activity_logs.length },
            ]}
          />

          {tab === "timeline" && (p.timeline.length ? (
            <ol className="space-y-2">
              {p.timeline.map((e, i) => (
                <li key={i} className="flex gap-3 rounded-[10px] border border-[var(--border)] p-3 text-sm">
                  <Badge>{e.type}</Badge><span className="flex-1">{e.text}</span><span className="text-xs text-[var(--text-muted)] whitespace-nowrap">{fmtDateTime(e.at)}</span>
                </li>
              ))}
            </ol>
          ) : <EmptyBlock title="No activity yet" />)}

          {tab === "fitness" && (
            <div className="grid gap-4 lg:grid-cols-2">
              <Card title="Profile & goal">
                {p.fitness_profile ? (
                  <dl className="grid grid-cols-2 gap-x-3 gap-y-1.5 text-sm">
                    {Object.entries(p.fitness_profile).filter(([, v]) => v !== null && v !== "" && typeof v !== "object").map(([k, v]) => (
                      <div key={k} className="contents"><dt className="text-[var(--text-muted)]">{k.replace(/_/g, " ")}</dt><dd>{String(v)}</dd></div>
                    ))}
                  </dl>
                ) : <p className="text-sm text-[var(--text-muted)]">No personal fitness profile.</p>}
              </Card>
              <Card title="Latest measurements">
                {p.goals_progress.latest_measurements.length ? p.goals_progress.latest_measurements.map((m) => (
                  <div key={m.metric} className="flex justify-between py-1 text-sm"><span className="capitalize">{m.metric.replace(/_/g, " ")}</span><span>{m.value} {m.unit} · {m.measured_on}</span></div>
                )) : <p className="text-sm text-[var(--text-muted)]">No measurements.</p>}
              </Card>
              <Card title="Recent workouts" className="lg:col-span-2">
                {[...p.workouts.personal.map((w) => ({ k: w.id, t: `${w.type}: ${w.title}`, at: w.started_at, extra: w.calories_kcal ? `${Math.round(w.calories_kcal)} kcal` : "" })),
                  ...p.workouts.gym.map((w) => ({ k: w.id, t: `Gym: ${w.day} (${w.status})`, at: w.started_at, extra: "" }))].map((w) => (
                  <div key={w.k} className="flex justify-between border-t border-[var(--border)] py-1.5 text-sm first:border-0"><span>{w.t}</span><span className="text-[var(--text-muted)]">{w.extra} {fmtDateTime(w.at)}</span></div>
                ))}
                {!p.workouts.personal.length && !p.workouts.gym.length && <p className="text-sm text-[var(--text-muted)]">No workouts logged.</p>}
              </Card>
            </div>
          )}

          {tab === "gyms" && (p.memberships.length ? (
            <div className="grid gap-3 sm:grid-cols-2">
              {p.memberships.map((m) => (
                <Link key={m.workspace_id} href={`/superadmin/gyms/${m.workspace_id}`} className="rounded-[10px] border border-[var(--border)] p-3 text-sm hover:bg-[var(--surface-secondary)]">
                  <div className="font-medium">{m.gym_name}</div>
                  <div className="mt-1 flex gap-1.5"><Badge tone="primary">{m.role.toLowerCase()}</Badge>{!m.active && <Badge tone="error">inactive</Badge>}{m.plan && <Badge>{m.plan}</Badge>}{m.plan_status && <StatusBadge status={m.plan_status} />}</div>
                </Link>
              ))}
            </div>
          ) : <EmptyBlock title="Not part of any gym" description={p.mode === "individual" ? "This is an independent (personal) account." : undefined} />)}

          {tab === "billing" && (p.payments.length ? (
            <div className="space-y-2">{p.payments.map((x) => (
              <div key={x.id} className="flex flex-wrap items-center justify-between gap-2 rounded-[10px] border border-[var(--border)] p-3 text-sm">
                <span>{x.amount.toFixed(2)} {x.currency} {x.method ? `· ${x.method}` : ""}</span><StatusBadge status={x.status} />
                <span className="text-xs text-[var(--text-muted)]">{fmtDateTime(x.created_at)}{x.failure_reason ? ` · ${x.failure_reason}` : ""}</span>
              </div>))}
            </div>
          ) : <EmptyBlock title="No subscription payments" description="Payments appear for gym owners. Affiliate activity: " />)}

          {tab === "security" && (
            <div className="space-y-4">
              <Card title="Sign-in history">
                {p.login_history.map((s) => (
                  <div key={s.id} className="flex flex-wrap justify-between gap-2 border-t border-[var(--border)] py-1.5 text-sm first:border-0">
                    <span>{s.ip || "unknown IP"} <span className="text-[var(--text-muted)] truncate">· {(s.device || "").slice(0, 60)}</span></span>
                    <span className="text-xs text-[var(--text-muted)]">{fmtDateTime(s.at)}{s.revoked ? ` · revoked (${s.revoked_reason})` : ""}</span>
                  </div>
                ))}
                {!p.login_history.length && <p className="text-sm text-[var(--text-muted)]">No sessions.</p>}
              </Card>
              <Card title="Devices">
                {p.devices.map((d, i) => <div key={i} className="flex justify-between py-1 text-sm"><span className="capitalize">{d.platform}</span><span className="text-xs text-[var(--text-muted)]">{fmtDateTime(d.last_seen_at)}{d.revoked ? " · revoked" : ""}</span></div>)}
                {!p.devices.length && <p className="text-sm text-[var(--text-muted)]">No registered devices.</p>}
              </Card>
              <p className="text-xs text-[var(--text-muted)]">{p.affiliate_activity.note}</p>
            </div>
          )}

          {tab === "support" && (p.support_requests.length ? p.support_requests.map((t) => (
            <Link key={t.id} href="/superadmin/support" className="mb-2 flex flex-wrap items-center justify-between gap-2 rounded-[10px] border border-[var(--border)] p-3 text-sm hover:bg-[var(--surface-secondary)]">
              <span><b>{t.number}</b> {t.subject}</span><span className="flex gap-1.5"><StatusBadge status={t.priority} /><StatusBadge status={t.status} /></span>
            </Link>
          )) : <EmptyBlock title="No support requests" />)}

          {tab === "admin" && (p.activity_logs.length ? p.activity_logs.map((a) => (
            <div key={a.id} className="flex justify-between gap-2 border-t border-[var(--border)] py-2 text-sm first:border-0"><span>{a.action.replace(/_/g, " ").toLowerCase()} <span className="text-[var(--text-muted)]">by {a.admin ?? "system"}</span></span><span className="text-xs text-[var(--text-muted)]">{fmtDateTime(a.at)}</span></div>
          )) : <EmptyBlock title="No admin actions on this account" />)}

          <ConfirmDialog open={dlg === "suspend" || dlg === "block"} onClose={() => setDlg(null)} destructive askReason reasonRequired
            title={dlg === "block" ? `Block ${p.full_name}?` : `Suspend ${p.full_name}?`}
            description="They are signed out everywhere immediately. You can reverse this later." confirmLabel={dlg === "block" ? "Block user" : "Suspend user"}
            onConfirm={(v) => act(() => sa.post(`/superadmin/accounts/${id}/status`, { action: dlg, reason: v.reason }), dlg === "block" ? "User blocked" : "User suspended")} />
          <ConfirmDialog open={dlg === "delete"} onClose={() => setDlg(null)} destructive askReason reasonRequired askPassword requireText={p.email}
            title="Delete this account?" description="The account is hidden and disabled and all sessions end. Data is kept, so it can be restored later." confirmLabel="Delete account"
            onConfirm={(v) => act(() => sa.post(`/superadmin/accounts/${id}/delete`, { confirm_email: v.typed, password: v.password, reason: v.reason }), "Account deleted")} />
          <ConfirmDialog open={dlg === "reset"} onClose={() => setDlg(null)} title="Send password reset?" confirmLabel="Send reset link"
            description="The user receives a single-use reset link by email and is signed out everywhere. You never see or set their password."
            onConfirm={() => act(() => sa.post(`/superadmin/accounts/${id}/reset-password`), "Reset link sent")} />
          <EditUser open={dlg === "edit"} p={p} onClose={() => setDlg(null)} onDone={() => { setDlg(null); q.reload(); }} />
          <SupportMode open={dlg === "support"} p={p} onClose={() => setDlg(null)} onStarted={() => router.push("/")} />
        </>
      )}
    </div>
  );
}

function EditUser({ open, p, onClose, onDone }: { open: boolean; p: Profile; onClose: () => void; onDone: () => void }) {
  const toast = useToast();
  const [v, setV] = useState({ full_name: p.full_name, email: p.email });
  const [err, setErr] = useState("");
  const [busy, setBusy] = useState(false);
  const save = async () => {
    setBusy(true); setErr("");
    try {
      const body: Record<string, string> = {};
      if (v.full_name !== p.full_name) body.full_name = v.full_name;
      if (v.email !== p.email) body.email = v.email;
      await sa.patch(`/superadmin/accounts/${p.id}`, body);
      toast.success("User updated");
      onDone();
    } catch (e) { setErr(e instanceof Error ? e.message : "Could not save"); } finally { setBusy(false); }
  };
  return (
    <Modal open={open} onClose={onClose} title="Edit user" size="sm" footer={<><Button size="sm" variant="outline" onClick={onClose}>Cancel</Button><Button size="sm" loading={busy} onClick={save}>Save</Button></>}>
      <div className="space-y-3">
        <Field label="Full name"><TextInput value={v.full_name} onChange={(e) => setV({ ...v, full_name: e.target.value })} /></Field>
        <Field label="Email" hint="Changing the email marks it unverified and signs the user out."><TextInput type="email" value={v.email} onChange={(e) => setV({ ...v, email: e.target.value })} /></Field>
        {err && <p role="alert" className="text-xs text-[var(--error)]">{err}</p>}
      </div>
    </Modal>
  );
}

/** Starts a read-only, 30 minute support session. The admin's own token is parked so the banner can restore it. */
function SupportMode({ open, p, onClose, onStarted }: { open: boolean; p: Profile; onClose: () => void; onStarted: () => void }) {
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState("");
  const start = async () => {
    setBusy(true); setErr("");
    try {
      const r = await sa.post<{ access_token: string; user: unknown; target_name: string; admin_name: string; expires_in: number; workspace_slug?: string; next_path?: string }>(
        `/superadmin/accounts/${p.id}/support-mode`, { reason });
      const keep = ["repsi_auth_token", "repsi_refresh_token", "repsi_user", "repsi_workspace_slug"];
      const backup: Record<string, string | null> = {};
      keep.forEach((k) => (backup[k] = localStorage.getItem(k)));
      backup.cookie = getAuthCookie();
      localStorage.setItem("repsi_sa_backup", JSON.stringify(backup));
      localStorage.setItem("repsi_support_mode", JSON.stringify({ target: r.target_name, admin: r.admin_name, until: Date.now() + r.expires_in * 1000, return_to: window.location.pathname }));
      // Same session setup as a normal sign-in (cookie, user, gym), then drop the admin's refresh token
      // so the 30 minute support token cannot be renewed into a long-lived one.
      applySession(r as unknown as SessionToken);
      localStorage.removeItem("repsi_refresh_token");
      window.location.assign(r.next_path || "/");
      onStarted();
    } catch (e) { setErr(e instanceof Error ? e.message : "Could not start support mode"); setBusy(false); }
  };
  return (
    <Modal open={open} onClose={onClose} title={`Support mode: ${p.full_name}`} size="sm"
      footer={<><Button size="sm" variant="outline" onClick={onClose}>Cancel</Button><Button size="sm" loading={busy} disabled={reason.trim().length < 10} onClick={start}>Open read-only view</Button></>}>
      <div className="space-y-3 text-sm">
        <p className="text-[var(--text-secondary)]">You will see the app as this user. It is read-only, lasts 30 minutes and is recorded in the audit log. No password is revealed.</p>
        <Field label="Reason (at least 10 characters)"><TextArea value={reason} onChange={(e) => setReason(e.target.value)} className="min-h-[72px]" /></Field>
        {err && <p role="alert" className="text-xs text-[var(--error)]">{err}</p>}
      </div>
    </Modal>
  );
}
