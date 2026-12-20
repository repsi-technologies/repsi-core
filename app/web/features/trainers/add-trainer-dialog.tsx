"use client";

import { useState } from "react";
import { RepsiIdForm, RepsiIdQuestion } from "@/components/people/repsi-id";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { PhoneInput, isValidPhone } from "@/components/ui/phone-input";
import { repsiApi } from "@/lib/api";
import { useTranslation } from "@/lib/i18n";

const EMPTY = { name: "", phone: "", email: "", specialization: "General Fitness", hourly_rate: "", bio: "" };
// Saved in English (shown across web and mobile); only the label is translated.
const SPECIALIZATIONS = [
  ["General Fitness", "trainers.general_fitness"],
  ["Strength & Conditioning", "trainers.strength_conditioning"],
  ["Personal Training", "trainers.personal_training"],
  ["HIIT & Functional", "trainers.hiit_functional"],
  ["CrossFit", "trainers.crossfit"],
  ["Yoga & Mobility", "trainers.yoga_mobility"],
  ["Rehabilitation", "trainers.rehabilitation"],
] as const;

export function AddTrainerDialog({ open, onOpenChange, onAdded }: {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onAdded: () => void;
}) {
  const { t } = useTranslation();
  const [hasId, setHasId] = useState(false);
  const [form, setForm] = useState(EMPTY);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const set = (patch: Partial<typeof EMPTY>) => setForm((f) => ({ ...f, ...patch }));
  const close = () => { onOpenChange(false); setError(""); };

  async function save(e: React.FormEvent) {
    e.preventDefault();
    if (!form.name.trim() || !isValidPhone(form.phone)) {
      setError(t("people.name_and_mobile_required", "Enter their name and a valid mobile number."));
      return;
    }
    setBusy(true);
    setError("");
    try {
      await repsiApi.createTrainer({
        name: form.name.trim(),
        phone: form.phone.trim(),
        email: form.email.trim() || undefined,
        specialization: form.specialization,
        hourly_rate: Number(form.hourly_rate) || 0,
        bio: form.bio.trim() || undefined,
      });
      setForm(EMPTY);
      close();
      onAdded();
    } catch (err) {
      setError((err as Error).message || t("trainers.failed_to_create_trainer"));
    } finally {
      setBusy(false);
    }
  }

  const label = "text-sm font-medium text-[var(--text)]";
  return (
    <Dialog open={open} onOpenChange={(next) => (next ? onOpenChange(true) : close())}>
      <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-md">
        <DialogHeader>
          <DialogTitle>{t("trainers.add_new_trainer")}</DialogTitle>
          <DialogDescription>{t("people.one_account", "One REPSI account works in every gym they train or work at.")}</DialogDescription>
        </DialogHeader>
        <RepsiIdQuestion hasId={hasId} onChange={setHasId} />
        {hasId ? (
          <RepsiIdForm role="trainer" onClose={close} onSent={onAdded} />
        ) : (
          <form onSubmit={save} className="space-y-4" noValidate>
            <div className="space-y-1.5">
              <label htmlFor="trainer-name" className={label}>{t("trainers.full_name")}</label>
              <Input id="trainer-name" autoFocus autoComplete="off" value={form.name} onChange={(e) => set({ name: e.target.value })}
                placeholder={t("trainers.e_g_vikram_rathore")} />
            </div>
            <div className="space-y-1.5">
              <label htmlFor="trainer-phone" className={label}>{t("trainers.mobile_number")}</label>
              <PhoneInput id="trainer-phone" value={form.phone} onChange={(phone) => set({ phone })} />
              <p className="text-xs text-[var(--text-secondary)]">{t("people.sign_in_hint", "They sign in to REPSI with this number. No password to share.")}</p>
            </div>
            <div className="space-y-1.5">
              <label htmlFor="trainer-spec" className={label}>{t("trainers.specialization_track")}</label>
              <select id="trainer-spec" value={form.specialization} onChange={(e) => set({ specialization: e.target.value })}
                className="h-10 w-full border border-[var(--border)] bg-[var(--surface)] px-3 text-sm text-[var(--text)]">
                {SPECIALIZATIONS.map(([value, key]) => <option key={value} value={value}>{t(key)}</option>)}
              </select>
            </div>
            <details className="border-t border-[var(--border)] pt-3">
              <summary className="cursor-pointer text-sm font-semibold text-[var(--text)]">{t("people.more_details", "More details (optional)")}</summary>
              <div className="mt-3 space-y-4">
                <div className="space-y-1.5">
                  <label htmlFor="trainer-email" className={label}>{t("auth.email_address")}</label>
                  <Input id="trainer-email" type="email" value={form.email} onChange={(e) => set({ email: e.target.value })} placeholder="trainer@example.com" />
                </div>
                <div className="space-y-1.5">
                  <label htmlFor="trainer-rate" className={label}>{t("trainers.hourly_pt_rate")}</label>
                  <Input id="trainer-rate" type="number" min={0} step={50} value={form.hourly_rate} onChange={(e) => set({ hourly_rate: e.target.value })} placeholder="800" />
                </div>
                <div className="space-y-1.5">
                  <label htmlFor="trainer-bio" className={label}>{t("trainers.bio_certifications")}</label>
                  <textarea id="trainer-bio" rows={2} value={form.bio} onChange={(e) => set({ bio: e.target.value })}
                    placeholder={t("trainers.e_g_certified_ace_trainer_with")}
                    className="w-full resize-none border border-[var(--border)] bg-[var(--surface)] px-3 py-2 text-sm text-[var(--text)]" />
                </div>
              </div>
            </details>
            {error && <p role="alert" className="text-sm text-[var(--error)]">{error}</p>}
            <DialogFooter>
              <Button type="button" variant="outline" onClick={close} disabled={busy}>{t("common.cancel", "Cancel")}</Button>
              <Button type="submit" loading={busy}>{t("trainers.save_trainer")}</Button>
            </DialogFooter>
          </form>
        )}
      </DialogContent>
    </Dialog>
  );
}
