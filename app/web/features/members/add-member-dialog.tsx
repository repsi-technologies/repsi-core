"use client";

import { useState, useEffect } from "react";
import { Camera } from "lucide-react";
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogDescription,
  DialogFooter,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { PhoneInput, isValidPhone } from "@/components/ui/phone-input";
import { localDateKey } from "@/lib/personal-api";
import { cn, formatCurrency } from "@/lib/utils";
import { repsiApi, type MemberCategory } from "@/lib/api";
import { useMemberSections } from "@/features/members/use-member-sections";
import { useTranslation } from "@/lib/i18n";
import { RepsiIdForm, RepsiIdQuestion } from "@/components/people/repsi-id";

interface AddMemberDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onSubmit?: (data: AddMemberFormData) => Promise<void>;
  /** An invitation went out to someone who already has a REPSI ID. */
  onInvited?: () => void;
}

export interface AddMemberFormData {
  name: string;
  email: string;
  phone: string;
  /** Name of one of the gym plans; empty = add without a plan. */
  plan?: string;
  gender?: string;
  dateOfBirth?: string;
  photo?: File;
  startDate: string;
  /** College gyms. Empty = not a student record. */
  category?: MemberCategory;
  feeExempt?: boolean;
  rollNumber?: string;
  department?: string;
  academicYear?: string;
  hostelName?: string;
}

const emptyForm = (today: string): AddMemberFormData => ({
  name: "", email: "", phone: "", plan: "", gender: "", dateOfBirth: "", photo: undefined, startDate: today,
  category: undefined, feeExempt: undefined, rollNumber: "", department: "", academicYear: "", hostelName: "",
});
function FormField({
  label,
  htmlFor,
  error,
  children,
}: {
  label: string;
  htmlFor: string;
  error?: string;
  children: React.ReactNode;
}) {
  return (
    <div className="flex flex-col gap-1.5">
      <label htmlFor={htmlFor} className="text-sm font-medium text-[var(--text)]">
        {label}
      </label>
      {children}
      {error && <p className="text-xs font-medium text-rose-600 dark:text-rose-400 mt-0.5">{error}</p>}
    </div>
  );
}

export function AddMemberDialog({
  open,
  onOpenChange,
  onSubmit,
  onInvited,
}: AddMemberDialogProps) {
  const { t } = useTranslation();
  const today = localDateKey();
  const [form, setForm] = useState<AddMemberFormData>(() => emptyForm(today));
  const [plans, setPlans] = useState<Array<{ id: string; name: string; price: number }>>([]);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [hasId, setHasId] = useState(false);
  const [errors, setErrors] = useState<Partial<Record<keyof AddMemberFormData, string>>>({});
  const [generalError, setGeneralError] = useState<string | null>(null);
  const { sections } = useMemberSections();
  const [loading, setLoading] = useState(false);
  useEffect(() => {
    if (open) repsiApi.getMembershipPlans().then((all) => setPlans(all.filter((p) => p.is_active !== false)));
  }, [open]);

  useEffect(() => {
    if (!form.photo) { setPhotoPreview(null); return; }
    const url = URL.createObjectURL(form.photo);
    setPhotoPreview(url);
    return () => URL.revokeObjectURL(url);
  }, [form.photo]);

  // Clear errors when dialog closes or opens
  useEffect(() => {
    if (!open) {
      setGeneralError(null);
      setErrors({});
    }
  }, [open]);

  function validate(): boolean {
    const found: typeof errors = {};
    if (!form.name.trim()) found.name = t("people.name_required", "Enter their name.");
    if (!isValidPhone(form.phone)) found.phone = t("people.mobile_required", "Enter a valid mobile number.");
    if (form.email.trim() && !/^\S+@\S+\.\S+$/.test(form.email)) found.email = t("people.email_invalid", "Enter a valid email address, or leave it empty.");
    setErrors(found);
    return Object.keys(found).length === 0;
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!validate()) return;
    setLoading(true);
    setGeneralError(null);

    try {
      await onSubmit?.(form);
      setLoading(false);
      onOpenChange(false);
      setForm(emptyForm(today));
      setErrors({});
      setGeneralError(null);
    } catch (err: any) {
      setLoading(false);
      const msg = typeof err === "string" ? err : err?.message || t("members.failed_to_create_member");
      if (/email/i.test(msg) && !/workspace|subscription|plan/i.test(msg)) {
        setErrors((prev) => ({ ...prev, email: msg }));
      } else if (/phone|mobile/i.test(msg) && !/workspace|subscription|plan/i.test(msg)) {
        setErrors((prev) => ({ ...prev, phone: msg }));
      } else {
        setGeneralError(msg);
      }
    }
  }

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-lg">
        <DialogHeader>
          <DialogTitle>{t("members.add_new_member")}</DialogTitle>
          <DialogDescription>{t("people.one_account", "One REPSI account works in every gym they train or work at.")}</DialogDescription>
        </DialogHeader>
        <RepsiIdQuestion hasId={hasId} onChange={setHasId} />
        {hasId && <RepsiIdForm role="member" onClose={() => onOpenChange(false)} onSent={onInvited} />}

        {!hasId && generalError && (
          <p role="alert" className="border border-[var(--error)] bg-[var(--error-soft)] p-3 text-sm text-[var(--error)]">{generalError}</p>
        )}

        {!hasId && <form onSubmit={handleSubmit} className="space-y-4" noValidate>
          {/* Full Name */}
          <FormField label={t("site.full_name")} htmlFor="member-name" error={errors.name}>
            <Input
              id="member-name"
              placeholder={t("members.e_g_rahul_kumar")}
              value={form.name}
              onChange={(e) => setForm((f) => ({ ...f, name: e.target.value }))}
              className={cn("h-10 text-sm", errors.name ? "border-rose-500 focus:ring-rose-500" : "")}
              autoFocus
            />
          </FormField>

          <FormField label={t("members.mobile_number")} htmlFor="member-phone" error={errors.phone}>
            <PhoneInput id="member-phone" value={form.phone} onChange={(phone) => setForm((f) => ({ ...f, phone }))} />
            <p className="text-xs text-[var(--text-secondary)]">{t("people.sign_in_hint", "They sign in to REPSI with this number. No password to share.")}</p>
          </FormField>

          {/* Membership Plan */}
          <FormField label={t("members.membership_plan")} htmlFor="member-plan">
            <div className="grid grid-cols-2 gap-2.5">
              {[{ id: "none", name: "", price: 0 }, ...plans].map((plan) => (
                <button
                  key={plan.id}
                  type="button"
                  aria-pressed={form.plan === plan.name}
                  onClick={() => setForm((f) => ({ ...f, plan: plan.name }))}
                  className={cn(
                    "flex flex-col items-start border p-3 text-left transition-all duration-150 cursor-pointer",
                    form.plan === plan.name
                      ? "border-[var(--primary)] bg-[var(--primary-soft)] dark:bg-[var(--primary-soft)] shadow-2xs"
                      : "border-slate-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 hover:border-slate-300"
                  )}
                >
                  <span
                    className={cn(
                      "text-xs font-bold",
                      form.plan === plan.name
                        ? "text-[var(--primary-dark)] dark:text-[var(--primary-dark)]"
                        : "text-slate-800 dark:text-zinc-200"
                    )}
                  >
                    {plan.name || "No plan yet"}
                  </span>
                  <span className="text-xs font-semibold text-slate-500 dark:text-zinc-400 tabular-nums mt-0.5">
                    {plan.name ? formatCurrency(plan.price) : "Add it later"}
                  </span>
                </button>
              ))}
            </div>
          </FormField>

          {/* Start Date */}
          <FormField label={t("members.start_date")} htmlFor="member-start-date">
            <Input
              id="member-start-date"
              type="date"
              value={form.startDate}
              onChange={(e) => setForm((f) => ({ ...f, startDate: e.target.value }))}
              className="h-10 text-sm"
            />
          </FormField>

          <details className="border-t border-[var(--border)] pt-3">
            <summary className="cursor-pointer text-sm font-semibold text-[var(--text)]">{t("people.more_details", "More details (optional)")}</summary>
            <div className="mt-3 space-y-4">
              {/* Photo */}
              <label className="flex cursor-pointer items-center gap-4 focus-within:ring-2 focus-within:ring-[var(--ring)]">
                <span className="flex h-20 w-20 shrink-0 items-center justify-center overflow-hidden bg-[var(--surface-secondary)] text-[var(--text-muted)]">
                  {photoPreview ? (
                    // eslint-disable-next-line @next/next/no-img-element
                    <img src={photoPreview} alt="" className="h-full w-full object-cover" />
                  ) : <Camera className="h-6 w-6" aria-hidden />}
                </span>
                <span className="text-sm">
                  <span className="block font-semibold">{form.photo ? "Change photo" : "Add a photo (optional)"}</span>
                  <span className="text-xs text-[var(--text-muted)]">Helps the front desk know who is who.</span>
                </span>
                <input type="file" accept="image/png,image/jpeg,image/webp" className="sr-only"
                  onChange={(e) => { const photo = e.target.files?.[0]; if (photo) setForm((f) => ({ ...f, photo })); }} />
              </label>

              <FormField label={t("members.email_address")} htmlFor="member-email" error={errors.email}>
                <Input id="member-email" type="email" placeholder="name@example.com" value={form.email}
                  onChange={(e) => setForm((f) => ({ ...f, email: e.target.value }))} className="h-10 text-sm" />
              </FormField>
              <div className="grid grid-cols-1 gap-3.5 sm:grid-cols-2">
                <FormField label="Gender (optional)" htmlFor="member-gender">
                  <select id="member-gender" value={form.gender} onChange={(e) => setForm((f) => ({ ...f, gender: e.target.value }))}
                    className="h-10 border border-[var(--border)] bg-[var(--surface)] px-3 text-sm">
                    <option value="">Not set</option>
                    <option value="Male">Male</option>
                    <option value="Female">Female</option>
                    <option value="Other">Other</option>
                  </select>
                </FormField>
                <FormField label="Date of birth (optional)" htmlFor="member-dob">
                  <Input id="member-dob" type="date" max={today} value={form.dateOfBirth} className="h-10 text-sm"
                    onChange={(e) => setForm((f) => ({ ...f, dateOfBirth: e.target.value }))} />
                </FormField>
              </div>

              {/* Category (college / institution gyms) */}
              <FormField label="Section (optional)" htmlFor="member-category">
                <select
                  id="member-category"
                  value={form.category ?? ""}
                  onChange={(e) => {
                    const category = (e.target.value || undefined) as MemberCategory | undefined;
                    setForm((f) => ({ ...f, category, feeExempt: sections.some((s) => s.key === category && s.fee_exempt) }));
                  }}
                  className="h-10 border border-slate-200 bg-white px-3 text-sm dark:border-zinc-800 dark:bg-zinc-900"
                >
                  <option value="">Not set</option>
                  {sections.map((s) => (
                    <option key={s.key} value={s.key}>{s.fee_exempt ? `${s.label} (no fee)` : s.label}</option>
                  ))}
                </select>
              </FormField>
              {form.category && (
                <div className="space-y-3 border border-slate-200 p-3 dark:border-zinc-800">
                  <label className="flex items-start gap-2 text-sm">
                    <input
                      type="checkbox"
                      className="mt-0.5"
                      checked={!!form.feeExempt}
                      onChange={(e) => setForm((f) => ({ ...f, feeExempt: e.target.checked }))}
                    />
                    <span>
                      <span className="font-semibold">No fee (fee-exempt)</span>
                      <span className="block text-xs text-slate-500 dark:text-zinc-400">
                        No dues, invoices or payment reminders. On by default for no-fee sections.
                      </span>
                    </span>
                  </label>
                  <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                    <FormField label="Roll / register no." htmlFor="member-roll">
                      <Input id="member-roll" value={form.rollNumber ?? ""} onChange={(e) => setForm((f) => ({ ...f, rollNumber: e.target.value }))} className="h-10 text-sm" />
                    </FormField>
                    <FormField label="Department" htmlFor="member-dept">
                      <Input id="member-dept" value={form.department ?? ""} onChange={(e) => setForm((f) => ({ ...f, department: e.target.value }))} className="h-10 text-sm" />
                    </FormField>
                    <FormField label="Year" htmlFor="member-year">
                      <Input id="member-year" value={form.academicYear ?? ""} onChange={(e) => setForm((f) => ({ ...f, academicYear: e.target.value }))} className="h-10 text-sm" />
                    </FormField>
                    {form.category === "hosteller" && (
                      <FormField label="Hostel" htmlFor="member-hostel">
                        <Input id="member-hostel" value={form.hostelName ?? ""} onChange={(e) => setForm((f) => ({ ...f, hostelName: e.target.value }))} className="h-10 text-sm" />
                      </FormField>
                    )}
                  </div>
                </div>
              )}
            </div>
          </details>

          <DialogFooter className="mt-4 pt-3 border-t border-slate-100 dark:border-zinc-800 gap-2">
            <Button
              type="button"
              variant="ghost"
              onClick={() => onOpenChange(false)}
              disabled={loading}
              className="text-slate-600 hover:bg-slate-100 dark:text-zinc-400 dark:hover:bg-zinc-800"
            >
              {t("common.cancel")}
            </Button>
            <Button type="submit" loading={loading}>
              {loading ? t("members.adding_member") : t("members.add_member")}
            </Button>
          </DialogFooter>
        </form>}
      </DialogContent>
    </Dialog>
  );
}
