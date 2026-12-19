"use client";

import { useCallback, useEffect, useState } from "react";
import { Plus, TabletSmartphone } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { QrCodeView } from "@/components/ui/qr-code-view";
import { EmptyBlock, Field, LoadingRow, Modal, Notice } from "@/features/fitness/shared";
import { kioskApi, type Kiosk } from "@/lib/operations-api";
import { formatRelativeTime } from "@/lib/utils";

/** Tablets at the entrance where members type their mobile number to check in. */
export function TabletsManager() {
  const [tablets, setTablets] = useState<Kiosk[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [adding, setAdding] = useState(false);
  const [name, setName] = useState("Front entrance");
  const [busy, setBusy] = useState(false);
  const [link, setLink] = useState<{ name: string; url: string } | null>(null);

  const load = useCallback(() => kioskApi.list().then(setTablets).catch((e) => { setError(e.message); setTablets([]); }), []);
  useEffect(() => { load(); }, [load]);

  const add = async (e: React.FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const k = await kioskApi.create(name.trim());
      setAdding(false);
      // The key goes in the #fragment so it never reaches a server log.
      setLink({ name: k.name, url: `${window.location.origin}/kiosk#${k.token}` });
      await load();
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  };

  const remove = async (k: Kiosk) => {
    if (!confirm(`Remove ${k.name}? It stops taking check-ins straight away. Past visits stay in your records.`)) return;
    try {
      await kioskApi.remove(k.id);
      await load();
    } catch (err) {
      setError((err as Error).message);
    }
  };

  return (
    <div className="mx-auto max-w-3xl space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-2xl font-semibold text-[var(--text)]">Check-in tablets</h1>
          <p className="mt-1 max-w-xl text-sm text-[var(--text-muted)]">
            Put a tablet or phone at the entrance. Members type their mobile number, see their photo, and they&apos;re checked in.
          </p>
        </div>
        <Button onClick={() => { setError(null); setAdding(true); }}><Plus /> Add a tablet</Button>
      </div>
      {error && !adding && <Notice kind="error" onDismiss={() => setError(null)}>{error}</Notice>}

      {tablets === null ? <LoadingRow /> : tablets.length === 0 ? (
        <EmptyBlock title="No tablets yet">Any device with a web browser works.</EmptyBlock>
      ) : (
        <ul className="divide-y divide-[var(--border)] border border-[var(--border)] bg-[var(--surface)]">
          {tablets.map((k) => (
            <li key={k.id} className="flex items-center justify-between gap-3 p-4">
              <span className="flex min-w-0 items-center gap-3">
                <TabletSmartphone className="h-5 w-5 shrink-0 text-[var(--text-muted)]" aria-hidden />
                <span className="min-w-0">
                  <span className="block truncate font-medium">{k.name}</span>
                  <span className="text-sm text-[var(--text-muted)]">{k.last_used_at ? `Last check-in ${formatRelativeTime(k.last_used_at)}` : "Not used yet"}</span>
                </span>
              </span>
              <Button variant="ghost" size="sm" onClick={() => remove(k)} aria-label={`Remove ${k.name}`}>Remove</Button>
            </li>
          ))}
        </ul>
      )}

      {adding && (
        <Modal title="Add a tablet" onClose={() => setAdding(false)}>
          <form onSubmit={add} className="space-y-4">
            <Field label="Where is it?" htmlFor="tablet-name" hint="Helps you tell tablets apart.">
              <Input id="tablet-name" required minLength={2} maxLength={100} value={name} onChange={(e) => setName(e.target.value)} autoFocus />
            </Field>
            {error && <Notice kind="error">{error}</Notice>}
            <Button type="submit" loading={busy} className="w-full">Get the link</Button>
          </form>
        </Modal>
      )}
      {link && (
        <Modal title={`Open this on ${link.name}`} onClose={() => setLink(null)}>
          <div className="space-y-4">
            <p className="text-sm text-[var(--text-secondary)]">
              Scan it with the tablet, or copy the link. It is shown only once: if you lose it, remove this tablet and add it again.
              Anyone with the link can open your check-in screen, so don&apos;t share it.
            </p>
            <div className="flex justify-center"><QrCodeView value={link.url} size={220} showDownload={false} /></div>
            <Button className="w-full" onClick={() => setLink(null)}>Done</Button>
          </div>
        </Modal>
      )}
    </div>
  );
}
