"use client";

import { useState } from "react";
import { Button } from "@/components/ui/button";
import { DialogFooter } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { repsiApi } from "@/lib/api";
import { useTranslation } from "@/lib/i18n";
import { cn } from "@/lib/utils";

/** First question when adding anyone: people who already use REPSI keep their one account. */
export function RepsiIdQuestion({ hasId, onChange }: { hasId: boolean; onChange: (hasId: boolean) => void }) {
  const { t } = useTranslation();
  const options = [
    { value: false, title: t("people.new_to_repsi", "No, they're new"), hint: t("people.new_to_repsi_hint", "Add their name and mobile number") },
    { value: true, title: t("people.has_id", "Yes, they have one"), hint: t("people.has_id_hint", "Enter the ID from their profile") },
  ];
  return (
    <fieldset>
      <legend className="mb-2 text-sm font-semibold text-[var(--text)]">{t("people.question", "Do they have a REPSI ID?")}</legend>
      <div className="grid grid-cols-2 gap-2">
        {options.map((o) => (
          <label
            key={String(o.value)}
            className={cn(
              "cursor-pointer border p-3 focus-within:ring-2 focus-within:ring-[var(--ring)]",
              hasId === o.value ? "border-[var(--primary)] bg-[var(--primary-soft)]" : "border-[var(--border)] bg-[var(--surface)]"
            )}
          >
            <input type="radio" name="has-repsi-id" className="sr-only" checked={hasId === o.value} onChange={() => onChange(o.value)} />
            <span className="block text-sm font-semibold text-[var(--text)]">{o.title}</span>
            <span className="mt-0.5 block text-xs text-[var(--text-secondary)]">{o.hint}</span>
          </label>
        ))}
      </div>
    </fieldset>
  );
}

/** Invites an existing REPSI user by their ID. They join after accepting. */
export function RepsiIdForm({ role, onClose, onSent }: { role: "member" | "trainer"; onClose: () => void; onSent?: () => void }) {
  const { t } = useTranslation();
  const [repId, setRepId] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [sentTo, setSentTo] = useState("");

  async function send(e: React.FormEvent) {
    e.preventDefault();
    if (repId.trim().length < 3) {
      setError(t("people.id_required", "Enter the REPSI ID from their profile, for example REP7K2M9Q."));
      return;
    }
    setBusy(true);
    setError("");
    try {
      const res = await repsiApi.inviteByRepsiId(repId.trim(), role);
      setSentTo(res.user_name || repId.trim());
      onSent?.();
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  }

  if (sentTo) {
    return (
      <div className="space-y-4" role="status">
        <div className="border border-[var(--success)] bg-[var(--success-soft)] p-4 text-sm text-[var(--text)]">
          <p className="font-semibold">{t("people.invite_sent", "Invitation sent to {name}", { name: sentTo })}</p>
          <p className="mt-1">{t("people.invite_sent_hint", "Ask them to open REPSI and tap Accept. They're added to your gym as soon as they do.")}</p>
        </div>
        <DialogFooter>
          <Button type="button" variant="outline" onClick={() => { setSentTo(""); setRepId(""); }}>{t("people.add_another", "Add someone else")}</Button>
          <Button type="button" onClick={onClose}>{t("common.done", "Done")}</Button>
        </DialogFooter>
      </div>
    );
  }

  return (
    <form onSubmit={send} className="space-y-4" noValidate>
      <div className="space-y-1.5">
        <label htmlFor="repsi-id" className="text-sm font-medium text-[var(--text)]">{t("people.repsi_id", "REPSI ID")}</label>
        <Input
          id="repsi-id" value={repId} autoFocus autoComplete="off" autoCapitalize="characters" spellCheck={false}
          placeholder="REP7K2M9Q" aria-invalid={Boolean(error)} aria-describedby="repsi-id-help"
          onChange={(e) => setRepId(e.target.value.toUpperCase())}
        />
        <p id="repsi-id-help" className={cn("text-xs", error ? "text-[var(--error)]" : "text-[var(--text-secondary)]")} role={error ? "alert" : undefined}>
          {error || t("people.id_help", "It's on their REPSI profile. They accept the invitation before they join.")}
        </p>
      </div>
      <DialogFooter>
        <Button type="button" variant="outline" onClick={onClose} disabled={busy}>{t("common.cancel", "Cancel")}</Button>
        <Button type="submit" loading={busy}>{t("people.send_invite", "Send invitation")}</Button>
      </DialogFooter>
    </form>
  );
}
