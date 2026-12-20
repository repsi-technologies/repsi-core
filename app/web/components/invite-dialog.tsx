"use client";

import { useState } from "react";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { repsiApi } from "@/lib/api";
import { useTranslation } from "@/lib/i18n";

/** Emails a join link. Adding someone by mobile number or REPSI ID is in the Add member / Add trainer dialogs. */
export function InviteDialog({ open, onOpenChange, role, onSuccess }: {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  role: "member" | "trainer";
  onSuccess?: () => void;
}) {
  const { t } = useTranslation();
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [sentTo, setSentTo] = useState("");

  const change = (next: boolean) => {
    onOpenChange(next);
    if (!next) { setError(""); setSentTo(""); }
  };

  async function send(e: React.FormEvent) {
    e.preventDefault();
    if (!name.trim() || !/^\S+@\S+\.\S+$/.test(email.trim())) {
      setError(t("people.name_and_email_required", "Enter their name and a valid email address."));
      return;
    }
    setBusy(true);
    setError("");
    try {
      await repsiApi.sendInvitation({ name: name.trim(), email: email.trim(), role });
      setSentTo(email.trim());
      setName("");
      setEmail("");
      onSuccess?.();
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setBusy(false);
    }
  }

  const label = "text-sm font-medium text-[var(--text)]";
  return (
    <Dialog open={open} onOpenChange={change}>
      <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-md">
        <DialogHeader>
          <DialogTitle>{role === "trainer" ? t("people.invite_trainer_email", "Invite a trainer by email") : t("people.invite_member_email", "Invite a member by email")}</DialogTitle>
          <DialogDescription>{t("people.invite_email_hint", "They get a link to join your gym with Google or a password.")}</DialogDescription>
        </DialogHeader>
        {sentTo ? (
          <div className="space-y-4">
            <p role="status" className="border border-[var(--success)] bg-[var(--success-soft)] p-4 text-sm font-semibold text-[var(--text)]">
              {t("people.invite_sent", "Invitation sent to {name}", { name: sentTo })}
            </p>
            <DialogFooter>
              <Button type="button" variant="outline" onClick={() => setSentTo("")}>{t("people.add_another", "Add someone else")}</Button>
              <Button type="button" onClick={() => change(false)}>{t("common.done", "Done")}</Button>
            </DialogFooter>
          </div>
        ) : (
          <form onSubmit={send} className="space-y-4" noValidate>
            <div className="space-y-1.5">
              <label htmlFor="inv-name" className={label}>{t("trainers.full_name")}</label>
              <Input id="inv-name" autoFocus autoComplete="off" value={name} onChange={(e) => setName(e.target.value)} />
            </div>
            <div className="space-y-1.5">
              <label htmlFor="inv-email" className={label}>{t("auth.email_address")}</label>
              <Input id="inv-email" type="email" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="name@example.com" />
            </div>
            {error && <p role="alert" className="text-sm text-[var(--error)]">{error}</p>}
            <DialogFooter>
              <Button type="button" variant="outline" onClick={() => change(false)} disabled={busy}>{t("common.cancel", "Cancel")}</Button>
              <Button type="submit" loading={busy}>{t("people.send_invite", "Send invitation")}</Button>
            </DialogFooter>
          </form>
        )}
      </DialogContent>
    </Dialog>
  );
}
