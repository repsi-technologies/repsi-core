"use client";

import { useEffect, useState } from "react";
import { CheckCircle2, CircleSlash } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, ConfirmDialog, ErrorBlock, Field, PageHeader, SkeletonRows, TextInput, Toggle, useAdmin, useAsync, useToast,
} from "@/components/superadmin/kit";

type Setting = { key: string; label: string; type: "text" | "url" | "email" | "color" | "bool"; group: string; value: string; is_default: boolean };
type Data = { settings: Setting[]; integrations: { name: string; configured: boolean; detail: string }[]; notes: string };

export default function SettingsPage() {
  const { can } = useAdmin();
  const toast = useToast();
  const q = useAsync(() => sa.get<Data>("/superadmin/system/settings"), []);
  const [draft, setDraft] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const [maint, setMaint] = useState<boolean | null>(null);
  useEffect(() => { if (q.data) setDraft(Object.fromEntries(q.data.settings.map((s) => [s.key, s.value]))); }, [q.data]);
  const canWrite = can("settings.write");
  const changed = (q.data?.settings ?? []).filter((s) => s.key !== "maintenance_mode" && draft[s.key] !== undefined && draft[s.key] !== s.value);

  const save = async () => {
    setBusy(true);
    try {
      await sa.put("/superadmin/system/settings", { values: Object.fromEntries(changed.map((s) => [s.key, s.type === "bool" ? draft[s.key] === "true" : draft[s.key]])) });
      toast.success("Settings saved");
      q.reload();
    } catch (e) { toast.error(e instanceof Error ? e.message : "Could not save"); } finally { setBusy(false); }
  };

  const groups = Array.from(new Set((q.data?.settings ?? []).map((s) => s.group)));
  const maintenance = q.data?.settings.find((s) => s.key === "maintenance_mode");
  const maintOn = maintenance?.value === "true";

  return (
    <div>
      <PageHeader title="System settings" description="Platform-wide configuration. Secrets such as passwords and API keys live in the server environment and are never shown or edited here."
        actions={canWrite && <Button size="sm" disabled={!changed.length} loading={busy} onClick={save}>Save {changed.length ? `${changed.length} change${changed.length > 1 ? "s" : ""}` : "changes"}</Button>} />
      {q.error ? <ErrorBlock message={q.error} onRetry={q.reload} /> : q.loading && !q.data ? <SkeletonRows rows={6} /> : q.data && (
        <div className="space-y-4">
          <Card title="Maintenance mode" actions={<Badge tone={maintOn ? "error" : "success"}>{maintOn ? "ON: platform is closed" : "off"}</Badge>}>
            <div className="flex items-center justify-between gap-4 text-sm">
              <p className="text-[var(--text-secondary)]">When on, everyone except super admins sees the maintenance message and cannot use the apps. Sign-in pages stay reachable.</p>
              <Toggle label="Maintenance mode" checked={maintOn} disabled={!canWrite} onChange={(v) => setMaint(v)} />
            </div>
          </Card>
          {groups.map((g) => (
            <Card key={g} title={g}>
              <div className="grid gap-3 sm:grid-cols-2">
                {q.data!.settings.filter((s) => s.group === g && s.key !== "maintenance_mode").map((s) => s.type === "bool" ? (
                  <label key={s.key} className="flex items-center justify-between gap-3 rounded-lg border border-[var(--border)] p-3 text-sm"><span>{s.label}</span><Toggle label={s.label} disabled={!canWrite} checked={draft[s.key] === "true"} onChange={(v) => setDraft({ ...draft, [s.key]: v ? "true" : "false" })} /></label>
                ) : (
                  <Field key={s.key} label={s.label}><TextInput type={s.type === "color" ? "color" : "text"} disabled={!canWrite} value={draft[s.key] ?? ""} onChange={(e) => setDraft({ ...draft, [s.key]: e.target.value })} className={s.type === "color" ? "h-10 w-24 p-1" : undefined} /></Field>
                ))}
              </div>
            </Card>
          ))}
          <Card title="Integrations">
            <ul className="divide-y divide-[var(--border)] text-sm">
              {q.data.integrations.map((i) => (
                <li key={i.name} className="flex items-center justify-between gap-3 py-2">
                  <span className="flex items-center gap-2">{i.configured ? <CheckCircle2 className="h-4 w-4 text-[var(--success)]" /> : <CircleSlash className="h-4 w-4 text-[var(--text-muted)]" />}{i.name}</span>
                  <span className="text-xs text-[var(--text-muted)]">{i.detail}</span>
                </li>
              ))}
            </ul>
            <p className="mt-3 text-xs text-[var(--text-muted)]">{q.data.notes}</p>
          </Card>
        </div>
      )}
      <ConfirmDialog open={maint !== null} onClose={() => setMaint(null)} destructive={maint === true} title={maint ? "Turn on maintenance mode?" : "Turn off maintenance mode?"}
        description={maint ? "Every user except super admins is locked out immediately, including gym owners and members." : "The platform opens to everyone again."}
        requireText={maint ? "maintenance" : undefined} confirmLabel={maint ? "Turn on" : "Turn off"}
        onConfirm={async () => { await sa.put("/superadmin/system/settings", { values: { maintenance_mode: !!maint } }); toast.success(maint ? "Maintenance mode is on" : "Maintenance mode is off"); q.reload(); }} />
    </div>
  );
}
