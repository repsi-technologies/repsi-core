"use client";

import { useState, useEffect } from "react";
import { Camera, UserCheck, CheckCircle2, Eye, EyeOff } from "lucide-react";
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
import { PhoneInput } from "@/components/ui/phone-input";
import { localDateKey } from "@/lib/personal-api";
import { cn, formatCurrency } from "@/lib/utils";
import { repsiApi, type MemberCategory } from "@/lib/api";
import { useMemberSections } from "@/features/members/use-member-sections";
import { useTranslation, richText } from "@/lib/i18n";

interface AddMemberDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onSubmit?: (data: AddMemberFormData) => Promise<void>;
}

export interface AddMemberFormData {
  name: string;
  email: string;
  phone: string;
  password?: string;
  /** Name of one of the gym plans; empty = add without a plan. */
  plan?: string;
  gender?: string;
  dateOfBirth?: string;
  photo?: File;
  startDate: string;
  useExistingUser?: boolean;
  /** College gyms. Empty = not a student record. */
  category?: MemberCategory;
  feeExempt?: boolean;
  rollNumber?: string;
  department?: string;
  academicYear?: string;
  hostelName?: string;
}

const emptyForm = (today: string): AddMemberFormData => ({
  name: "", email: "", phone: "+91 ", password: "", plan: "", gender: "", dateOfBirth: "", photo: undefined, startDate: today,
  useExistingUser: false, category: undefined, feeExempt: undefined, rollNumber: "", department: "", academicYear: "", hostelName: "",
});
/** PhoneInput keeps the country code in the field, so "+91 " alone is an empty number. */
const hasPhone = (phone: string) => phone.replace(/\D/g, "").length >= 8;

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
      <label htmlFor={htmlFor} className="text-xs font-bold uppercase tracking-wider text-slate-700 dark:text-zinc-300">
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
}: AddMemberDialogProps) {
  const { t } = useTranslation();
  const today = localDateKey();
  const [form, setForm] = useState<AddMemberFormData>(() => emptyForm(today));
  const [plans, setPlans] = useState<Array<{ id: string; name: string; price: number }>>([]);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [showPassword, setShowPassword] = useState(false);
  const [errors, setErrors] = useState<Partial<Record<keyof AddMemberFormData | "dbEmail" | "dbPhone", string>>>({});
  const [generalError, setGeneralError] = useState<string | null>(null);
  const { sections } = useMemberSections();
  const [loading, setLoading] = useState(false);
  const [checkingEmail, setCheckingEmail] = useState(false);
  const [checkingPhone, setCheckingPhone] = useState(false);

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

  // Check email onBlur
  const handleCheckEmail = async () => {
    if (!form.email.trim() || !/^\S+@\S+\.\S+$/.test(form.email)) return;
    setCheckingEmail(true);
    try {
      const res = await repsiApi.checkAvailability({ email: form.email.trim() });
      if (res.email_exists) {
        setErrors((prev) => ({ ...prev, email: "⚠️ Email address is already registered" }));
      } else {
        setErrors((prev) => {
          const updated = { ...prev };
          delete updated.email;
          return updated;
        });
      }
    } catch {
      // Ignore
    } finally {
      setCheckingEmail(false);
    }
  };

  // Check phone onBlur
  const handleCheckPhone = async () => {
    if (!hasPhone(form.phone)) return;
    setCheckingPhone(true);
    try {
      const res = await repsiApi.checkAvailability({ phone: form.phone.trim() });
      if (res.phone_exists) {
        setErrors((prev) => ({ ...prev, phone: "⚠️ Mobile number is already registered" }));
      } else {
        setErrors((prev) => {
          const updated = { ...prev };
          delete updated.phone;
          return updated;
        });
      }
    } catch {
      // Ignore
    } finally {
      setCheckingPhone(false);
    }
  };

  function validate(): boolean {
    const newErrors: typeof errors = {};
    if (!form.name.trim()) newErrors.name = "Full name is required";
    if (!form.email.trim()) {
      if (!hasPhone(form.phone)) newErrors.phone = "Enter a mobile number or an email address";
    } else if (!/^\S+@\S+\.\S+$/.test(form.email)) {
      newErrors.email = "Enter a valid email address";
    }
    setErrors((prev) => ({ ...prev, ...newErrors }));
    return !newErrors.name && !newErrors.email && !newErrors.phone;
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!validate()) return;
    setLoading(true);
    setGeneralError(null);

    try {
      await onSubmit?.({ ...form, phone: hasPhone(form.phone) ? form.phone : "" });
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
      <DialogContent className="sm:max-w-lg rounded-2xl border border-slate-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 p-6 shadow-xl">
        <DialogHeader className="space-y-2">
          <div className="flex items-center gap-2">
            <DialogTitle className="text-xl font-extrabold text-slate-900 dark:text-white">{t("members.add_new_member")}</DialogTitle>
            <span className="inline-flex items-center gap-1 px-2.5 py-0.5 rounded-lg text-xs font-bold bg-emerald-50 text-emerald-700 dark:bg-[var(--nav-active-bg)] dark:text-emerald-400 border border-emerald-200/60 dark:border-emerald-800/40">
              {richText(t("members.checkcircle2direct_active"), { checkcircle2: <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400" /> })}</span>
          </div>
          <DialogDescription className="text-xs text-slate-500 dark:text-zinc-400 leading-relaxed">
            {t("members.this_member_will_be_added_to")}{" "}<strong>{t("layout.active")}</strong> immediately.
          </DialogDescription>
        </DialogHeader>

        {generalError && (
          <div className="rounded-xl bg-rose-500/10 border border-rose-500/20 p-3 text-xs sm:text-sm text-rose-600 dark:text-rose-400 font-medium flex items-start gap-2.5 mt-2">
            <span className="text-base leading-none">⚠️</span>
            <div className="flex-1 leading-snug">
              <p>{generalError}</p>
            </div>
          </div>
        )}

        <form onSubmit={handleSubmit} className="space-y-4 mt-2">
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

          {/* Full Name */}
          <FormField label={t("site.full_name")} htmlFor="member-name" error={errors.name}>
            <Input
              id="member-name"
              placeholder={t("members.e_g_rahul_kumar")}
              value={form.name}
              onChange={(e) => setForm((f) => ({ ...f, name: e.target.value }))}
              className={cn("rounded-xl h-10 text-sm", errors.name ? "border-rose-500 focus:ring-rose-500" : "")}
              autoFocus
            />
          </FormField>

          {/* Contact Fields */}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3.5">
            <FormField label={t("members.email_address")} htmlFor="member-email" error={errors.email}>
              <div className="relative">
                <Input
                  id="member-email"
                  type="email"
                  placeholder="name@example.com"
                  value={form.email}
                  onChange={(e) => setForm((f) => ({ ...f, email: e.target.value }))}
                  onBlur={handleCheckEmail}
                  className={cn("rounded-xl h-10 text-sm", errors.email ? "border-rose-500 focus:ring-rose-500" : "")}
                />
                {checkingEmail && (
                  <span className="absolute right-3 top-1/2 -translate-y-1/2 text-xs text-slate-400 animate-pulse">{t("members.checking")}</span>
                )}
              </div>
            </FormField>

            <FormField label={t("members.mobile_number")} htmlFor="member-phone" error={errors.phone}>
              <PhoneInput
                id="member-phone"
                value={form.phone}
                onChange={(val) => setForm((f) => ({ ...f, phone: val }))}
                onBlur={handleCheckPhone}
              />
              {checkingPhone && (
                <span className="text-[10px] text-slate-400 animate-pulse">{t("members.checking_number")}</span>
              )}
            </FormField>
          </div>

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

          {/* Login Password */}
          <FormField label={t("members.login_password_optional")} htmlFor="member-password">
            <div className="relative">
              <Input
                id="member-password"
                type={showPassword ? "text" : "password"}
                placeholder={t("members.min_6_chars_auto_generated_if")}
                value={form.password || ""}
                onChange={(e) => setForm((f) => ({ ...f, password: e.target.value }))}
                className="rounded-xl h-10 pr-10 text-sm border-[#D5DDD7] dark:border-zinc-800 focus:ring-2 focus:ring-[var(--ring)] focus:border-[var(--ring)]"
              />
              <button
                type="button"
                onClick={() => setShowPassword(!showPassword)}
                className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 transition-colors p-1"
                aria-label={showPassword ? t("invite.hide_password") : t("invite.show_password")}
              >
                {showPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
              </button>
            </div>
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
                    "flex flex-col items-start rounded-xl border p-3 text-left transition-all duration-150 cursor-pointer",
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

          {/* Category (college / institution gyms) */}
          <FormField label="Section (optional)" htmlFor="member-category">
            <select
              id="member-category"
              value={form.category ?? ""}
              onChange={(e) => {
                const category = (e.target.value || undefined) as MemberCategory | undefined;
                setForm((f) => ({ ...f, category, feeExempt: sections.some((s) => s.key === category && s.fee_exempt) }));
              }}
              className="h-10 rounded-xl border border-slate-200 bg-white px-3 text-sm dark:border-zinc-800 dark:bg-zinc-900"
            >
              <option value="">Not set</option>
              {sections.map((s) => (
                <option key={s.key} value={s.key}>{s.fee_exempt ? `${s.label} (no fee)` : s.label}</option>
              ))}
            </select>
          </FormField>
          {form.category && (
            <div className="space-y-3 rounded-xl border border-slate-200 p-3 dark:border-zinc-800">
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
                  <Input id="member-roll" value={form.rollNumber ?? ""} onChange={(e) => setForm((f) => ({ ...f, rollNumber: e.target.value }))} className="h-10 rounded-xl text-sm" />
                </FormField>
                <FormField label="Department" htmlFor="member-dept">
                  <Input id="member-dept" value={form.department ?? ""} onChange={(e) => setForm((f) => ({ ...f, department: e.target.value }))} className="h-10 rounded-xl text-sm" />
                </FormField>
                <FormField label="Year" htmlFor="member-year">
                  <Input id="member-year" value={form.academicYear ?? ""} onChange={(e) => setForm((f) => ({ ...f, academicYear: e.target.value }))} className="h-10 rounded-xl text-sm" />
                </FormField>
                {form.category === "hosteller" && (
                  <FormField label="Hostel" htmlFor="member-hostel">
                    <Input id="member-hostel" value={form.hostelName ?? ""} onChange={(e) => setForm((f) => ({ ...f, hostelName: e.target.value }))} className="h-10 rounded-xl text-sm" />
                  </FormField>
                )}
              </div>
            </div>
          )}

          {/* Start Date */}
          <FormField label={t("members.start_date")} htmlFor="member-start-date">
            <Input
              id="member-start-date"
              type="date"
              value={form.startDate}
              onChange={(e) => setForm((f) => ({ ...f, startDate: e.target.value }))}
              className="rounded-xl h-10 text-sm"
            />
          </FormField>

          <DialogFooter className="mt-4 pt-3 border-t border-slate-100 dark:border-zinc-800 gap-2">
            <Button
              type="button"
              variant="ghost"
              onClick={() => onOpenChange(false)}
              disabled={loading}
              className="rounded-xl text-slate-600 hover:bg-slate-100 dark:text-zinc-400 dark:hover:bg-zinc-800"
            >
              {t("common.cancel")}
            </Button>
            <Button type="submit" loading={loading} className="gap-2 bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] rounded-xl font-bold shadow-sm transition-all active:scale-[0.99] cursor-pointer">
              <UserCheck className="w-4 h-4" />
              {loading ? t("members.adding_member") : t("members.add_member")}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
