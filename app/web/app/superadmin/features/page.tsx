"use client";

import { useState } from "react";
import { Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, ConfirmDialog, EmptyBlock, ErrorBlock, Field, Modal, PageHeader, Select, SkeletonRows, TextArea, TextInput, Toggle,
  fmtDateTime, useAsync, useToast,
} from "@/components/superadmin/kit";

type Flag = { id: string; key: string; name: string; description?: string; enabled: boolean; audience: string; rollout_percent: number; version: number; updated_at: string; overrides: { id: string; subject_type: string; subject_id: string; enabled: boolean }[] };
type Hist = { version: number; before: Record<string, unknown>; after: Record<string, unknown>; changed_at: string; changed_by?: string };

export default function FeaturesPage() {
  const toast = useToast();
  const q = useAsync(() => sa.get<Flag[]>("/superadmin/features"), []);
  const [creating, setCreating] = useState(false);
  const [detail, setDetail] = useState<Flag | null>(null);
  const [rolloutDraft, setRolloutDraft] = useState<Record<string, number>>({});
  const patch = (f: Flag, body: Record<string, unknown>, ok: string) =>
    sa.patch(`/superadmin/features/${f.id}`, body).then(() => { toast.success(ok); q.reload(); }).catch((e) => toast.error(e instanceof Error ? e.message : "Failed"));

  return (
    <div>
      <PageHeader title="Feature management" description="Turn features on for everyone, only gyms or only individual users, and roll them out gradually. Every change is versioned and can be rolled back."
        actions={<Button size="sm" onClick={() => setCreating(true)}><Plus /> New feature</Button>} />
      {q.error ? <ErrorBlock message={q.error} onRetry={q.reload} /> : q.loading && !q.data ? <SkeletonRows /> : !q.data?.length ? (
        <EmptyBlock title="No features yet" description="Create a flag to control a feature without a new release. Apps read flags from /features/evaluate." action={<Button size="sm" onClick={() => setCreating(true)}>New feature</Button>} />
      ) : (
        <div className="grid gap-3 lg:grid-cols-2">
          {q.data.map((f) => {
            const pct = rolloutDraft[f.id] ?? f.rollout_percent;
            return (
              <Card key={f.id}>
                <div className="flex items-start justify-between gap-3">
                  <div className="min-w-0">
                    <div className="font-medium">{f.name}</div>
                    <code className="text-xs text-[var(--text-muted)]">{f.key}</code>
                    {f.description && <p className="mt-1 text-xs text-[var(--text-secondary)]">{f.description}</p>}
                  </div>
                  <Toggle label={`Enable ${f.name}`} checked={f.enabled} onChange={(v) => patch(f, { enabled: v }, v ? "Feature enabled" : "Feature disabled")} />
                </div>
                <div className="mt-3 grid gap-3 sm:grid-cols-2">
                  <Field label="Audience">
                    <Select value={f.audience} onChange={(e) => patch(f, { audience: e.target.value }, "Audience updated")}>
                      <option value="all">Everyone</option><option value="gyms">Gym users only</option><option value="individuals">Individual users only</option>
                    </Select>
                  </Field>
                  <Field label={`Rollout: ${pct}%`}>
                    <input type="range" min={0} max={100} step={5} value={pct} className="w-full accent-[var(--primary)]" aria-label={`Rollout percent for ${f.name}`}
                      onChange={(e) => setRolloutDraft({ ...rolloutDraft, [f.id]: Number(e.target.value) })}
                      onMouseUp={() => pct !== f.rollout_percent && patch(f, { rollout_percent: pct }, `Rollout set to ${pct}%`)}
                      onTouchEnd={() => pct !== f.rollout_percent && patch(f, { rollout_percent: pct }, `Rollout set to ${pct}%`)}
                      onKeyUp={() => pct !== f.rollout_percent && patch(f, { rollout_percent: pct }, `Rollout set to ${pct}%`)} />
                  </Field>
                </div>
                <div className="mt-3 flex items-center justify-between text-xs text-[var(--text-muted)]">
                  <span>v{f.version} · {fmtDateTime(f.updated_at)}{f.overrides.length ? ` · ${f.overrides.length} override${f.overrides.length > 1 ? "s" : ""}` : ""}</span>
                  <Button size="sm" variant="outline" onClick={() => setDetail(f)}>History & overrides</Button>
                </div>
              </Card>
            );
          })}
        </div>
      )}
      <CreateFlag open={creating} onClose={() => setCreating(false)} onDone={() => { setCreating(false); q.reload(); }} />
      <FlagDetail flag={detail} onClose={() => setDetail(null)} onChanged={(f) => { q.reload(); if (f) setDetail(f); }} />
    </div>
  );
}

function CreateFlag({ open, onClose, onDone }: { open: boolean; onClose: () => void; onDone: () => void }) {
  const toast = useToast();
  const [v, setV] = useState({ key: "", name: "", description: "", audience: "all", rollout_percent: 100, enabled: false });
  const [err, setErr] = useState("");
  const save = async () => {
    setErr("");
    try { await sa.post("/superadmin/features", { ...v, description: v.description || null, rollout_percent: Number(v.rollout_percent) }); toast.success("Feature created"); setV({ key: "", name: "", description: "", audience: "all", rollout_percent: 100, enabled: false }); onDone(); }
    catch (e) { setErr(e instanceof Error ? e.message : "Could not create"); }
  };
  return (
    <Modal open={open} onClose={onClose} title="New feature" size="sm" footer={<><Button size="sm" variant="outline" onClick={onClose}>Cancel</Button><Button size="sm" disabled={v.key.length < 2 || v.name.length < 2} onClick={save}>Create</Button></>}>
      <div className="space-y-3">
        <Field label="Key" hint="Lowercase letters, numbers, dot, dash or underscore. Used by the apps."><TextInput value={v.key} onChange={(e) => setV({ ...v, key: e.target.value.toLowerCase() })} /></Field>
        <Field label="Name"><TextInput value={v.name} onChange={(e) => setV({ ...v, name: e.target.value })} /></Field>
        <Field label="Description"><TextArea value={v.description} onChange={(e) => setV({ ...v, description: e.target.value })} className="min-h-[64px]" /></Field>
        <div className="grid grid-cols-2 gap-3">
          <Field label="Audience"><Select value={v.audience} onChange={(e) => setV({ ...v, audience: e.target.value })}><option value="all">Everyone</option><option value="gyms">Gym users</option><option value="individuals">Individuals</option></Select></Field>
          <Field label="Rollout %"><TextInput type="number" min={0} max={100} value={v.rollout_percent} onChange={(e) => setV({ ...v, rollout_percent: Number(e.target.value) })} /></Field>
        </div>
        <label className="flex items-center gap-2 text-sm"><Toggle label="Start enabled" checked={v.enabled} onChange={(x) => setV({ ...v, enabled: x })} /> Start enabled</label>
        {err && <p role="alert" className="text-xs text-[var(--error)]">{err}</p>}
      </div>
    </Modal>
  );
}

function FlagDetail({ flag, onClose, onChanged }: { flag: Flag | null; onClose: () => void; onChanged: (f?: Flag) => void }) {
  const toast = useToast();
  const hist = useAsync(async () => (flag ? sa.get<Hist[]>(`/superadmin/features/${flag.id}/history`) : []), [flag?.id, flag?.version]);
  const [ov, setOv] = useState({ subject_type: "user", subject_id: "", enabled: true });
  const [rb, setRb] = useState<Hist | null>(null);
  const run = (fn: () => Promise<Flag | unknown>, ok: string) => fn().then((r) => { toast.success(ok); onChanged(r && typeof r === "object" && "id" in r ? (r as Flag) : undefined); }).catch((e) => toast.error(e instanceof Error ? e.message : "Failed"));
  return (
    <Modal open={!!flag} onClose={onClose} title={flag ? `${flag.name} · v${flag.version}` : ""} size="lg">
      {flag && (
        <div className="space-y-5 text-sm">
          <section>
            <h3 className="mb-2 font-medium">Overrides</h3>
            <p className="mb-2 text-xs text-[var(--text-muted)]">An override beats the rollout. Use it to test with one user or gym, or to exclude them.</p>
            {flag.overrides.map((o) => (
              <div key={o.id} className="flex items-center justify-between border-t border-[var(--border)] py-1.5 first:border-0">
                <span>{o.subject_type} <code className="text-xs">{o.subject_id.slice(0, 12)}</code> → <Badge tone={o.enabled ? "success" : "error"}>{o.enabled ? "on" : "off"}</Badge></span>
                <Button size="sm" variant="ghost" onClick={() => run(() => sa.del(`/superadmin/features/${flag.id}/overrides/${o.id}`).then(() => ({ ...flag, overrides: flag.overrides.filter((x) => x.id !== o.id) })), "Override removed")}>Remove</Button>
              </div>
            ))}
            <div className="mt-2 grid gap-2 sm:grid-cols-[120px_1fr_100px_auto]">
              <Select value={ov.subject_type} onChange={(e) => setOv({ ...ov, subject_type: e.target.value })}><option value="user">User</option><option value="workspace">Gym</option></Select>
              <TextInput placeholder="User or gym ID" value={ov.subject_id} onChange={(e) => setOv({ ...ov, subject_id: e.target.value.trim() })} />
              <Select value={ov.enabled ? "on" : "off"} onChange={(e) => setOv({ ...ov, enabled: e.target.value === "on" })}><option value="on">On</option><option value="off">Off</option></Select>
              <Button size="sm" disabled={!ov.subject_id} onClick={() => run(() => sa.post<Flag>(`/superadmin/features/${flag.id}/overrides`, ov).then((r) => { setOv({ ...ov, subject_id: "" }); return r; }), "Override saved")}>Add</Button>
            </div>
          </section>
          <section>
            <h3 className="mb-2 font-medium">Version history</h3>
            {hist.loading && !hist.data ? <SkeletonRows rows={3} /> : (hist.data ?? []).map((h) => (
              <div key={h.version} className="flex items-center justify-between gap-2 border-t border-[var(--border)] py-2 first:border-0">
                <div className="min-w-0"><span className="font-medium">v{h.version}</span> <span className="text-xs text-[var(--text-muted)]">{fmtDateTime(h.changed_at)} · {h.changed_by ?? "system"}</span>
                  <div className="truncate text-xs text-[var(--text-secondary)]">{Object.entries(h.after).filter(([k, val]) => h.before[k] !== val).map(([k, val]) => `${k}: ${String(h.before[k] ?? "–")} → ${String(val)}`).join(" · ") || "Created"}</div></div>
                {h.version !== flag.version && <Button size="sm" variant="outline" onClick={() => setRb(h)}>Roll back to this</Button>}
              </div>
            ))}
          </section>
        </div>
      )}
      <ConfirmDialog open={!!rb} onClose={() => setRb(null)} title={`Roll back to v${rb?.version}?`} confirmLabel="Roll back" description="The feature returns to that version's settings. The rollback is saved as a new version, so history is kept."
        onConfirm={() => run(() => sa.post<Flag>(`/superadmin/features/${flag!.id}/rollback`, { to_version: rb!.version }), "Rolled back")} />
    </Modal>
  );
}
