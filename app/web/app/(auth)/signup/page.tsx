"use client";

import { Suspense, useEffect, useState } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { ArrowLeft, ArrowRight, CheckCircle2, Eye, EyeOff, Loader2, Mail, RefreshCw, Send } from "lucide-react";
import { useGoogleLogin } from "@react-oauth/google";

import { PhoneInput } from "@/components/ui/phone-input";
import { DualOtpVerification } from "@/components/auth/dual-otp-verification";
import { ApiError, SIGNUP_TICKET_KEY, applySession, authApi } from "@/lib/auth-client";
import { formatPhone, isValidPhone, splitPhone } from "@/lib/countries";
import { cn } from "@/lib/utils";
import { useTranslation, richText } from "@/lib/i18n";

const TICKET_TTL_MS = 18 * 60 * 1000;

const inputClass =
  "flex h-10 w-full rounded-lg border bg-[var(--surface)] px-3 text-sm text-[var(--text)] placeholder:text-[var(--text-muted)] outline-none transition-colors focus-visible:ring-2 focus-visible:ring-[var(--ring)] focus-visible:border-[var(--ring)]";

type Errors = Partial<Record<"name" | "email" | "phone" | "password" | "confirm" | "form", string>>;

function Field({
  id,
  label,
  error,
  hint,
  children,
}: {
  id: string;
  label: string;
  error?: string;
  hint?: string;
  children: React.ReactNode;
}) {
  return (
    <div>
      <label htmlFor={id} className="mb-1.5 block text-sm font-medium text-[var(--text)]">
        {label}
      </label>
      {children}
      {error ? (
        <p id={`${id}-error`} className="mt-1 text-xs font-medium text-[var(--error,#DC2626)]">
          {error}
        </p>
      ) : hint ? (
        <p className="mt-1 text-xs text-[var(--text-muted)]">{hint}</p>
      ) : null}
    </div>
  );
}

function SignupForm() {
  const { t } = useTranslation();
  const router = useRouter();
  const params = useSearchParams();

  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [phone, setPhone] = useState("");
  const [country, setCountry] = useState("IN");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [accountType, setAccountType] = useState<"gym_owner" | "independent">("independent");
  const [showPwd, setShowPwd] = useState(false);
  const [errors, setErrors] = useState<Errors>({});
  const [loading, setLoading] = useState(false);

  const [ticket, setTicket] = useState<{ token: string; phone: string } | null>(null);

  const [showVerification, setShowVerification] = useState(false);
  const [emailOnlyVerification, setEmailOnlyVerification] = useState(false);
  const [verifiedPhone, setVerifiedPhone] = useState<string | null>(null);
  const [phoneCodeSent, setPhoneCodeSent] = useState(false);
  const [emailCodeSent, setEmailCodeSent] = useState(false);
  const [phoneSending, setPhoneSending] = useState(false);
  const [emailSending, setEmailSending] = useState(false);
  const [phoneResendIn, setPhoneResendIn] = useState(30);
  const [emailResendIn, setEmailResendIn] = useState(60);
  const [phoneTestMode, setPhoneTestMode] = useState(false);
  const [emailTestMode, setEmailTestMode] = useState(false);
  const [emailOtpCode, setEmailOtpCode] = useState("");
  const [otpError, setOtpError] = useState("");
  const [verifying, setVerifying] = useState(false);
  const [phoneResending, setPhoneResending] = useState(false);
  const [emailResending, setEmailResending] = useState(false);

  useEffect(() => {
    const mode = params.get("mode");
    if (mode === "gym") setAccountType("gym_owner");
    else if (mode === "independent") setAccountType("independent");
  }, [params]);

  useEffect(() => {
    if (params.get("continue") !== "1") return;
    try {
      const raw = sessionStorage.getItem(SIGNUP_TICKET_KEY);
      const saved = raw ? JSON.parse(raw) : null;
      if (saved?.token && Date.now() - saved.at < TICKET_TTL_MS) {
        setTicket({ token: saved.token, phone: saved.phone });
        setPhone(saved.phone);
      }
    } catch {
      /* ignore malformed storage */
    }
  }, [params]);

  const isGoogleConfigured = Boolean(
    process.env.NEXT_PUBLIC_GOOGLE_CLIENT_ID &&
    process.env.NEXT_PUBLIC_GOOGLE_CLIENT_ID !== "placeholder"
  );

  const handleGoogleSignup = useGoogleLogin({
    onSuccess: async (tokenResponse) => {
      setLoading(true);
      setErrors({});
      try {
        const session = await authApi.google(tokenResponse.access_token, accountType);
        finishSignup(session);
      } catch (err) {
        const api = err instanceof ApiError ? err : null;
        setErrors({ form: api?.message || "Google sign-up failed. Please try again." });
        setLoading(false);
      }
    },
    onError: () => setErrors({ form: "Google sign-up was cancelled or failed." }),
  });

  function onGoogleClick() {
    if (!isGoogleConfigured) {
      setErrors({ form: "Google sign-in is not configured in this environment." });
      return;
    }
    handleGoogleSignup();
  }

  function validate(): boolean {
    const e: Errors = {};
    if (name.trim().length < 2) e.name = "Enter your full name.";
    if (!/^\S+@\S+\.\S+$/.test(email.trim())) e.email = "Enter a valid email address.";
    const hasPhone = phone.trim().length > 0;
    if (!ticket) {
      if (accountType === "gym_owner" && !isValidPhone(phone, country as never)) {
        e.phone = "Enter a valid mobile number for the selected country.";
      } else if (accountType === "independent" && hasPhone && !isValidPhone(phone, country as never)) {
        e.phone = "Enter a valid mobile number or leave it blank to verify by email.";
      }
    }
    if (password.length < 8) e.password = "Use at least 8 characters.";
    if (confirm !== password) e.confirm = "Passwords don't match.";
    setErrors(e);
    return Object.keys(e).length === 0;
  }

  function finishSignup(session: Parameters<typeof applySession>[0]) {
    sessionStorage.removeItem(SIGNUP_TICKET_KEY);
    const next = applySession(session);
    router.replace(accountType === "independent" ? "/independent/onboarding" : next);
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!validate()) return;
    setErrors({});
    if (ticket) {
      setLoading(true);
      try {
        const session = await authApi.signup({
          registration_token: ticket.token,
          full_name: name.trim(),
          email: email.trim(),
          password,
          account_type: accountType,
        });
        finishSignup(session);
      } catch (err) {
        const api = err instanceof ApiError ? err : null;
        setErrors({ form: api?.message || t("signup.couldn_t_create_account") });
      } finally {
        setLoading(false);
      }
      return;
    }

    // Independent users may skip the phone. If they enter one, verify it by WhatsApp too:
    // the API never stores an unverified number, so an email-only signup would drop it.
    const useEmailOnly = accountType === "independent" && phone.trim().length === 0;
    setEmailOnlyVerification(useEmailOnly);
    setOtpError("");
    setEmailOtpCode("");
    setShowVerification(true);
  }

  async function handleSendPhoneCode() {
    setPhoneSending(true);
    setOtpError("");
    try {
      const { national } = splitPhone(phone, country as never);
      const res = await authApi.requestOtp(national, country);
      setVerifiedPhone(res.phone);
      setPhoneResendIn(res.resend_in);
      setPhoneTestMode(res.test_mode);
      setPhoneCodeSent(true);
    } catch (err) {
      setOtpError(err instanceof ApiError ? err.message : t("signup.couldn_t_send_whatsapp_verification_code"));
    } finally {
      setPhoneSending(false);
    }
  }

  async function handleSendEmailCode() {
    setEmailSending(true);
    setOtpError("");
    try {
      const res = await authApi.requestEmailOtp(email.trim());
      setEmailResendIn(res.resend_in);
      setEmailTestMode(res.test_mode);
      setEmailCodeSent(true);
    } catch (err) {
      setOtpError(err instanceof ApiError ? err.message : t("signup.couldn_t_send_email_verification_code"));
    } finally {
      setEmailSending(false);
    }
  }

  async function verifyDualOtp(phoneCode: string, emailCode: string) {
    setVerifying(true);
    setOtpError("");
    try {
      const session = await authApi.signup({
        full_name: name.trim(),
        email: email.trim(),
        password,
        phone: verifiedPhone || phone,
        country,
        phone_code: phoneCode,
        email_code: emailCode,
        account_type: accountType,
      });
      finishSignup(session);
    } catch (err) {
      setOtpError(err instanceof ApiError ? err.message : t("signup.verification_failed_please_check_both_codes"));
      setVerifying(false);
    }
  }

  async function verifyEmailOnlyOtp(e: React.FormEvent) {
    e.preventDefault();
    if (emailOtpCode.length !== 6) return;
    setVerifying(true);
    setOtpError("");
    try {
      const session = await authApi.signup({
        full_name: name.trim(),
        email: email.trim(),
        password,
        email_code: emailOtpCode,
        account_type: "independent",
      });
      finishSignup(session);
    } catch (err) {
      setOtpError(err instanceof ApiError ? err.message : "Verification failed. Check your 6-digit code.");
      setVerifying(false);
    }
  }

  async function resendPhone() {
    const target = verifiedPhone || phone;
    if (!target) return;
    setPhoneResending(true);
    setOtpError("");
    try {
      const { national } = splitPhone(target, country as never);
      const res = await authApi.requestOtp(national, country);
      setPhoneResendIn(res.resend_in);
      setPhoneTestMode(res.test_mode);
    } catch (err) {
      setOtpError(err instanceof ApiError ? err.message : t("signup.couldn_t_resend_whatsapp_code"));
    } finally {
      setPhoneResending(false);
    }
  }

  async function resendEmail() {
    if (!email) return;
    setEmailResending(true);
    setOtpError("");
    try {
      const res = await authApi.requestEmailOtp(email.trim());
      setEmailResendIn(res.resend_in);
      setEmailTestMode(res.test_mode);
    } catch (err) {
      setOtpError(err instanceof ApiError ? err.message : t("signup.couldn_t_resend_email_code"));
    } finally {
      setEmailResending(false);
    }
  }

  return (
    <div className="mx-auto w-full max-w-[440px] space-y-6">
      <div className="space-y-1.5 text-center">
        <h1 className="text-2xl font-bold tracking-tight text-[var(--text)] sm:text-[28px]">
          {showVerification
            ? t("signup.confirm_details_verify")
            : accountType === "independent"
              ? "Start free personal fitness"
              : t("signup.create_your_account")}
        </h1>
        <p className="text-sm text-[var(--text-muted)]">
          {showVerification
            ? (emailOnlyVerification
                ? "Send a 6-digit verification code to your email to finish creating your account."
                : t("signup.confirm_your_contact_details_and_click"))
            : accountType === "independent"
              ? "Free personal fitness — no gym, trainer, or subscription required."
              : t("signup.start_your_14_day_free_trial")}
        </p>
      </div>

      <div className="rounded-lg border border-[var(--border)] bg-[var(--surface)] p-6 shadow-[0_8px_30px_rgba(0,0,0,0.04)] sm:p-8">
        {showVerification ? (
          emailOnlyVerification ? (
            <form onSubmit={verifyEmailOnlyOtp} className="space-y-4">
              {otpError && (
                <div role="alert" className="rounded-lg border border-rose-200 bg-rose-50 px-3.5 py-2.5 text-sm text-rose-700">
                  {otpError}
                </div>
              )}
              <div className="rounded-lg border border-[var(--border)] bg-[var(--background)] p-4 space-y-3">
                <div className="flex items-center justify-between gap-3">
                  <div className="flex items-center gap-2.5 min-w-0">
                    <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-[var(--primary)] text-[var(--primary-foreground)]">
                      <Mail className="h-4 w-4" aria-hidden />
                    </span>
                    <div className="min-w-0">
                      <span className="block text-xs font-semibold uppercase tracking-wider text-[var(--text-muted)]">Email verification</span>
                      <span className="block truncate text-sm font-semibold text-[var(--text)]">{email}</span>
                    </div>
                  </div>
                  {!emailCodeSent ? (
                    <button
                      type="button"
                      onClick={handleSendEmailCode}
                      disabled={emailSending}
                      className="inline-flex h-8 items-center gap-1.5 rounded-lg bg-[var(--primary)] px-3 text-xs font-semibold text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)] disabled:opacity-50"
                    >
                      {emailSending ? <Loader2 className="h-3.5 w-3.5 animate-spin" /> : <Send className="h-3 w-3" />}
                      {emailSending ? "Sending" : "Send code"}
                    </button>
                  ) : (
                    <button
                      type="button"
                      onClick={resendEmail}
                      disabled={emailResending}
                      className="inline-flex items-center gap-1 text-xs font-semibold text-[var(--primary)] hover:underline disabled:opacity-50"
                    >
                      <RefreshCw className={cn("h-3 w-3", emailResending && "animate-spin")} />
                      {emailResending ? "Sending" : "Resend"}
                    </button>
                  )}
                </div>

                {emailCodeSent && (
                  <div className="space-y-2 pt-1">
                    <input
                      value={emailOtpCode}
                      onChange={(e) => setEmailOtpCode(e.target.value.replace(/\D/g, "").slice(0, 6))}
                      inputMode="numeric"
                      maxLength={6}
                      placeholder="Enter 6-digit code"
                      aria-label="Email verification code"
                      className="h-11 w-full rounded-lg border border-[var(--border)] bg-[var(--surface)] text-center text-lg font-semibold tracking-[0.4em] tabular-nums text-[var(--text)]"
                    />
                    {emailTestMode && (
                      <p className="text-xs text-amber-700 bg-amber-50 border border-amber-200 rounded px-2.5 py-1">
                        Test mode active: enter 123456
                      </p>
                    )}
                    <p className="text-[11px] text-[var(--text-muted)]">Check your Spam or Promotions folder if you don’t see the email.</p>
                  </div>
                )}
              </div>

              <button
                type="submit"
                disabled={!emailCodeSent || emailOtpCode.length !== 6 || verifying}
                className="inline-flex h-11 w-full items-center justify-center gap-2 rounded-lg bg-[var(--primary)] text-sm font-semibold text-[var(--primary-foreground)] shadow-xs transition-colors hover:bg-[var(--primary-hover)] disabled:cursor-not-allowed disabled:opacity-50"
              >
                {verifying && <Loader2 className="h-4 w-4 animate-spin" aria-hidden />}
                {verifying ? "Verifying…" : "Verify & Create Free Account"}
              </button>

              <div className="text-center">
                <button
                  type="button"
                  onClick={() => setShowVerification(false)}
                  className="inline-flex items-center gap-1.5 text-xs font-medium text-[var(--text-muted)] hover:text-[var(--text)]"
                >
                  <ArrowLeft className="h-3.5 w-3.5" aria-hidden /> Edit details
                </button>
              </div>
            </form>
          ) : (
            <DualOtpVerification
              phone={verifiedPhone || phone}
              email={email}
              phoneCodeSent={phoneCodeSent}
              emailCodeSent={emailCodeSent}
              phoneSending={phoneSending}
              emailSending={emailSending}
              phoneResendIn={phoneResendIn}
              emailResendIn={emailResendIn}
              phoneTestMode={phoneTestMode}
              verifying={verifying}
              phoneResending={phoneResending}
              emailResending={emailResending}
              error={otpError}
              onSendPhoneCode={handleSendPhoneCode}
              onSendEmailCode={handleSendEmailCode}
              onVerify={verifyDualOtp}
              onResendPhone={resendPhone}
              onResendEmail={resendEmail}
              onEditDetails={() => setShowVerification(false)}
            />
          )
        ) : (
          <form onSubmit={handleSubmit} className="space-y-4" noValidate>
            <fieldset className="space-y-2">
              <legend className="text-sm font-semibold text-[var(--text)]">Choose how to use REPSI</legend>
              <label className={cn(
                "flex cursor-pointer items-start gap-3 rounded-xl border p-3 transition-colors hover:bg-[var(--surface-hover)]",
                accountType === "independent" ? "border-[var(--primary)] bg-[var(--primary-soft)]/40" : "border-[var(--border)]"
              )}>
                <input
                  type="radio"
                  name="account_type"
                  value="independent"
                  checked={accountType === "independent"}
                  onChange={() => setAccountType("independent")}
                  className="mt-1 accent-[var(--primary)]"
                />
                <span>
                  <span className="block text-sm font-medium text-[var(--text)]">Independent fitness (Free)</span>
                  <span className="block text-xs text-[var(--text-muted)]">Track workouts, activities, and progress without joining a gym.</span>
                </span>
              </label>
              <label className={cn(
                "flex cursor-pointer items-start gap-3 rounded-xl border p-3 transition-colors hover:bg-[var(--surface-hover)]",
                accountType === "gym_owner" ? "border-[var(--primary)] bg-[var(--primary-soft)]/40" : "border-[var(--border)]"
              )}>
                <input
                  type="radio"
                  name="account_type"
                  value="gym_owner"
                  checked={accountType === "gym_owner"}
                  onChange={() => setAccountType("gym_owner")}
                  className="mt-1 accent-[var(--primary)]"
                />
                <span>
                  <span className="block text-sm font-medium text-[var(--text)]">Gym-connected</span>
                  <span className="block text-xs text-[var(--text-muted)]">Set up a gym workspace or continue through your gym invitation.</span>
                </span>
              </label>
            </fieldset>

            <button
              type="button"
              onClick={onGoogleClick}
              disabled={loading}
              className="flex h-10 w-full cursor-pointer items-center justify-center gap-2.5 rounded-lg border border-[var(--border)] bg-[var(--surface)] px-4 text-sm font-medium text-[var(--text)] shadow-xs transition-colors hover:bg-[var(--surface-hover)] disabled:opacity-60"
            >
              <svg className="h-4 w-4 shrink-0" viewBox="0 0 24 24" aria-hidden>
                <path fill="#4285F4" d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z" />
                <path fill="#34A853" d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z" />
                <path fill="#FBBC05" d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.06H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.94l2.85-2.22.81-.63z" />
                <path fill="#EA4335" d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.06l3.66 2.84c.87-2.6 3.3-4.52 6.16-4.52z" />
              </svg>
              Continue with Google
            </button>

            <div className="relative my-2">
              <div className="absolute inset-0 flex items-center">
                <div className="w-full border-t border-[var(--border)]" />
              </div>
              <div className="relative flex justify-center text-xs">
                <span className="bg-[var(--surface)] px-3 text-[var(--text-muted)]">or sign up with email</span>
              </div>
            </div>

            {errors.form && (
              <div role="alert" className="rounded-lg border border-rose-200 bg-rose-50 px-3.5 py-2.5 text-sm text-rose-700">
                {errors.form}{" "}
                {errors.form.toLowerCase().includes("sign in") && (
                  <Link href="/login" className="font-semibold underline">{t("signup.go_to_sign_in")}</Link>
                )}
              </div>
            )}

            <Field id="name" label={t("signup.full_name")} error={errors.name}>
              <input
                id="name"
                autoComplete="name"
                placeholder={t("signup.arjun_nair")}
                value={name}
                onChange={(e) => setName(e.target.value)}
                aria-invalid={Boolean(errors.name) || undefined}
                className={cn(inputClass, errors.name ? "border-[var(--error,#DC2626)]" : "border-[var(--border)]")}
                autoFocus
              />
            </Field>

            <Field id="email" label={accountType === "independent" ? "Email address" : t("signup.work_email")} error={errors.email}>
              <input
                id="email"
                type="email"
                autoComplete="email"
                placeholder={accountType === "independent" ? "you@example.com" : "you@gym.com"}
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                aria-invalid={Boolean(errors.email) || undefined}
                className={cn(inputClass, errors.email ? "border-[var(--error,#DC2626)]" : "border-[var(--border)]")}
              />
            </Field>

            {ticket ? (
              <div className="flex items-center gap-2 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2.5 text-sm text-emerald-800">
                <CheckCircle2 className="h-4 w-4 shrink-0" aria-hidden />
                <span>
                  {richText(t("signup.valueverified_on_whatsapp"), { value: <span className="font-semibold">{formatPhone(ticket.phone)}</span> })}
                </span>
              </div>
            ) : (
              <Field
                id="signup-phone"
                label={accountType === "independent" ? "Mobile number (Optional — WhatsApp OTP)" : t("signup.mobile_number_whatsapp")}
                error={errors.phone}
                hint={accountType === "independent" ? "Leave blank to verify using email only." : t("signup.we_ll_send_a_verification_code")}
              >
                <PhoneInput
                  id="signup-phone"
                  value={phone}
                  onChange={setPhone}
                  onCountryChange={(c) => setCountry(c.code)}
                  error={Boolean(errors.phone)}
                />
              </Field>
            )}

            <Field id="password" label={t("signup.password")} error={errors.password} hint={t("signup.at_least_8_characters")}>
              <div className="relative">
                <input
                  id="password"
                  type={showPwd ? "text" : "password"}
                  autoComplete="new-password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  aria-invalid={Boolean(errors.password) || undefined}
                  className={cn(inputClass, "pr-10", errors.password ? "border-[var(--error,#DC2626)]" : "border-[var(--border)]")}
                />
                <button
                  type="button"
                  onClick={() => setShowPwd((v) => !v)}
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-[var(--text-muted)] hover:text-[var(--text)]"
                  aria-label={showPwd ? t("signup.hide_password") : t("signup.show_password")}
                >
                  {showPwd ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                </button>
              </div>
            </Field>

            <Field id="confirm" label={t("signup.confirm_password")} error={errors.confirm}>
              <input
                id="confirm"
                type={showPwd ? "text" : "password"}
                autoComplete="new-password"
                value={confirm}
                onChange={(e) => setConfirm(e.target.value)}
                aria-invalid={Boolean(errors.confirm) || undefined}
                className={cn(inputClass, errors.confirm ? "border-[var(--error,#DC2626)]" : "border-[var(--border)]")}
              />
            </Field>

            <button
              type="submit"
              disabled={loading}
              className="mt-2 inline-flex h-10 w-full items-center justify-center gap-2 rounded-lg bg-[var(--primary)] text-sm font-semibold text-[var(--primary-foreground)] shadow-xs transition-colors hover:bg-[var(--primary-hover)] disabled:opacity-50"
            >
              {loading ? (
                <Loader2 className="h-4 w-4 animate-spin" aria-label={t("signup.loading")} />
              ) : (
                <>
                  {ticket ? t("signup.create_account") : t("signup.continue")}
                  <ArrowRight className="h-4 w-4" aria-hidden />
                </>
              )}
            </button>
          </form>
        )}
      </div>

      <p className="text-center text-sm text-[var(--text-muted)]">
        {t("signup.already_have_an_account")}{" "}
        <Link href="/login" className="font-semibold text-[var(--text)] hover:text-[var(--primary-dark)]">
          {t("auth.signIn")}
        </Link>
      </p>
    </div>
  );
}

export default function SignupPage() {
  return (
    <Suspense fallback={null}>
      <SignupForm />
    </Suspense>
  );
}
