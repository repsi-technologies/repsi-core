"use client";

import { Suspense, useEffect, useState } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { CheckCircle2, Eye, EyeOff } from "lucide-react";
import { useGoogleLogin } from "@react-oauth/google";

import { AuthOptions, BackToOptions } from "@/components/auth/auth-options";
import { OtpVerification, useCountdown } from "@/components/auth/otp-verification";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { PhoneInput } from "@/components/ui/phone-input";
import { ApiError, SIGNUP_TICKET_KEY, applySession, authApi, type SessionToken } from "@/lib/auth-client";
import { formatPhone, isValidPhone, splitPhone } from "@/lib/countries";
import { cn } from "@/lib/utils";
import { useTranslation, richText } from "@/lib/i18n";

const TICKET_TTL_MS = 18 * 60 * 1000;

type Step = "choose" | "mobile" | "details" | "emailCode";
type Errors = Partial<Record<"name" | "email" | "phone" | "password" | "code" | "form", string>>;

function Field({ id, label, error, hint, children }: {
  id: string;
  label: string;
  error?: string;
  hint?: string;
  children: React.ReactNode;
}) {
  return (
    <div>
      <label htmlFor={id} className="mb-1.5 block text-sm font-medium text-[var(--text)]">{label}</label>
      {children}
      {error
        ? <p id={`${id}-error`} role="alert" className="mt-1 text-sm text-[var(--error)]">{error}</p>
        : hint ? <p className="mt-1 text-xs text-[var(--text-secondary)]">{hint}</p> : null}
    </div>
  );
}

/**
 * One decision per screen: choose how to sign up (Google first), then
 * mobile: number, WhatsApp code, name; or email: name, email and password, emailed code.
 * The email path never asks for a mobile number, so it costs no WhatsApp code.
 */
function SignupForm() {
  const { t } = useTranslation();
  const router = useRouter();
  const params = useSearchParams();

  const [step, setStep] = useState<Step>("choose");
  const [accountType, setAccountType] = useState<"gym_owner" | "independent">(params.get("mode") === "gym" ? "gym_owner" : "independent");
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [phone, setPhone] = useState("");
  const [country, setCountry] = useState("IN");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [code, setCode] = useState("");
  const [errors, setErrors] = useState<Errors>({});
  const [busy, setBusy] = useState(false);
  const [googleLoading, setGoogleLoading] = useState(false);
  const [otp, setOtp] = useState<{ phone: string; resendIn: number; testMode: boolean } | null>(null);
  const [emailTestMode, setEmailTestMode] = useState(false);
  const [emailResendIn, setEmailResendIn] = useCountdown(0);
  /** A number just proven by a WhatsApp code: signing up needs only a name after that. */
  const [ticket, setTicket] = useState<{ token: string; phone: string } | null>(null);

  const owner = accountType === "gym_owner";

  // Sign-in sends new numbers here with their verified-phone ticket.
  useEffect(() => {
    if (params.get("continue") !== "1") return;
    try {
      const saved = JSON.parse(sessionStorage.getItem(SIGNUP_TICKET_KEY) || "null");
      if (saved?.token && Date.now() - saved.at < TICKET_TTL_MS) {
        setTicket({ token: saved.token, phone: saved.phone });
        setStep("details");
      }
    } catch {
      /* ignore malformed storage */
    }
  }, [params]);

  const go = (next: Step) => { setErrors({}); setStep(next); };
  const messageOf = (err: unknown, fallback: string) => (err instanceof ApiError ? err.message : fallback);

  function finish(session: SessionToken, existing = false) {
    sessionStorage.removeItem(SIGNUP_TICKET_KEY);
    const next = applySession(session);
    router.replace(!existing && !owner ? "/independent/onboarding" : next);
  }

  const googleSignup = useGoogleLogin({
    onSuccess: async (tokenResponse) => {
      setErrors({});
      try {
        finish(await authApi.google(tokenResponse.access_token, accountType));
      } catch (err) {
        setErrors({ form: messageOf(err, t("login.google_sign_in_failed_please_try")) });
        setGoogleLoading(false);
      }
    },
    onError: () => { setGoogleLoading(false); setErrors({ form: t("login.google_sign_in_was_cancelled_or") }); },
    onNonOAuthError: () => setGoogleLoading(false),
  });

  function onGoogle() {
    const id = process.env.NEXT_PUBLIC_GOOGLE_CLIENT_ID;
    if (!id || id === "placeholder") {
      setErrors({ form: t("login.google_sign_in_is_not_configured") });
      return;
    }
    setGoogleLoading(true);
    googleSignup();
  }

  // ─── Mobile ─────────────────────────────────────────────────────────
  async function sendPhoneCode(e?: React.FormEvent) {
    e?.preventDefault();
    if (!isValidPhone(phone, country as never)) {
      setErrors({ phone: t("login.enter_a_valid_mobile_number_for") });
      return;
    }
    setBusy(true);
    setErrors({});
    try {
      const res = await authApi.requestOtp(splitPhone(phone, country as never).national, country);
      setOtp({ phone: res.phone, resendIn: res.resend_in, testMode: res.test_mode });
    } catch (err) {
      setErrors(otp ? { code: messageOf(err, t("login.couldn_t_resend_the_code")) } : { phone: messageOf(err, t("login.couldn_t_send_the_code_please")) });
    } finally {
      setBusy(false);
    }
  }

  async function verifyPhoneCode(value: string) {
    if (!otp) return;
    setBusy(true);
    setErrors({});
    try {
      const res = await authApi.verifyOtp(otp.phone, country, value);
      if (res.status === "authenticated" && res.token) {
        finish(res.token, true); // this number already has an account, or a gym added it
        return;
      }
      setTicket({ token: res.registration_token as string, phone: res.phone });
      go("details");
    } catch (err) {
      setErrors({ code: messageOf(err, t("login.verification_failed_please_try_again")) });
    } finally {
      setBusy(false);
    }
  }

  // ─── Details, then the emailed code ─────────────────────────────────
  async function sendEmailCode() {
    setBusy(true);
    try {
      const res = await authApi.requestEmailOtp(email.trim());
      setEmailResendIn(res.resend_in);
      setEmailTestMode(res.test_mode);
      setCode("");
      go("emailCode");
    } catch (err) {
      setErrors({ form: messageOf(err, t("signup.couldn_t_send_email_verification_code")) });
    } finally {
      setBusy(false);
    }
  }

  async function submitDetails(e: React.FormEvent) {
    e.preventDefault();
    const found: Errors = {};
    const emailNeeded = !ticket || owner;
    if (name.trim().length < 2) found.name = t("signup.enter_full_name", "Enter your full name.");
    if (email.trim() ? !/^\S+@\S+\.\S+$/.test(email.trim()) : emailNeeded) found.email = t("signup.enter_valid_email", "Enter a valid email address.");
    if (!ticket && password.length < 8) found.password = t("signup.at_least_8_characters");
    setErrors(found);
    if (Object.keys(found).length) return;
    if (!ticket) return sendEmailCode();
    setBusy(true);
    try {
      finish(await authApi.signup({
        registration_token: ticket.token, full_name: name.trim(), email: email.trim() || undefined, account_type: accountType,
      }));
    } catch (err) {
      setErrors({ form: messageOf(err, t("signup.couldn_t_create_account")) });
      setBusy(false);
    }
  }

  async function createWithEmailCode(e: React.FormEvent) {
    e.preventDefault();
    if (code.length !== 6) return;
    setBusy(true);
    setErrors({});
    try {
      finish(await authApi.signup({
        full_name: name.trim(), email: email.trim(), password, email_code: code, account_type: accountType,
      }));
    } catch (err) {
      setErrors({ code: messageOf(err, t("login.verification_failed_please_try_again")) });
      setBusy(false);
    }
  }

  // ─── Layout ─────────────────────────────────────────────────────────
  const [title, subtitle] = {
    choose: owner
      ? [t("signup.gym_title", "Create your gym account"), t("signup.start_your_14_day_free_trial")]
      : [t("signup.solo_title", "Start free personal fitness"), t("signup.solo_subtitle", "Track workouts, food and progress. No gym or payment needed.")],
    mobile: [t("signup.mobile_title", "What's your mobile number?"), t("login.we_ll_send_a_one_time")],
    details: ticket
      ? [t("signup.almost_there", "Almost there"), t("signup.almost_there_subtitle", "Your number is verified. Tell us your name.")]
      : [t("signup.email_title", "Sign up with email"), t("signup.email_subtitle", "We'll email you a 6-digit code to confirm it's you.")],
    emailCode: [t("signup.check_email", "Check your email"), t("signup.check_email_subtitle", "Enter the code we sent to {email}.", { email: email.trim() })],
  }[step];

  return (
    <div className="mx-auto w-full max-w-[400px]">
      {!(step === "mobile" && otp) && (
        <div className="mb-6 text-center">
          <h1 className="text-[28px] font-bold tracking-tight text-[var(--text)] sm:text-[30px]">{title}</h1>
          <p className="mt-1.5 text-[15px] text-[var(--text-secondary)]">{subtitle}</p>
        </div>
      )}

      {errors.form && (
        <div role="alert" className="mb-4 border border-[var(--error)] bg-[var(--error-soft)] px-3.5 py-2.5 text-sm text-[var(--error)]">
          {errors.form}{" "}
          {errors.form.toLowerCase().includes("sign in") && <Link href="/login" className="font-semibold underline">{t("signup.go_to_sign_in")}</Link>}
        </div>
      )}

      {step === "choose" && (
        <div className="space-y-6">
          <fieldset>
            <legend className="mb-2 text-sm font-semibold text-[var(--text)]">{t("signup.who_for", "What do you want to do?")}</legend>
            <div className="grid grid-cols-2 gap-2">
              {([
                { value: "independent", title: t("signup.for_me", "Track my fitness"), hint: t("signup.for_me_hint", "Free, no gym needed") },
                { value: "gym_owner", title: t("signup.for_gym", "Run my gym"), hint: t("signup.for_gym_hint", "14-day free trial") },
              ] as const).map((o) => (
                <label
                  key={o.value}
                  className={cn(
                    "cursor-pointer border p-3 focus-within:ring-2 focus-within:ring-[var(--ring)]",
                    accountType === o.value ? "border-[var(--primary)] bg-[var(--primary-soft)]" : "border-[var(--border)] bg-[var(--surface)]"
                  )}
                >
                  <input type="radio" name="account_type" value={o.value} className="sr-only" checked={accountType === o.value} onChange={() => setAccountType(o.value)} />
                  <span className="block text-sm font-semibold text-[var(--text)]">{o.title}</span>
                  <span className="mt-0.5 block text-xs text-[var(--text-secondary)]">{o.hint}</span>
                </label>
              ))}
            </div>
          </fieldset>
          <AuthOptions mode="signup" busy={busy} googleLoading={googleLoading} onGoogle={onGoogle} onMobile={() => go("mobile")} onEmail={() => go("details")} />
        </div>
      )}

      {step === "mobile" && (otp ? (
        <OtpVerification
          phone={otp.phone} resendIn={otp.resendIn} testMode={otp.testMode} verifying={busy} resending={busy} error={errors.code}
          onVerify={verifyPhoneCode} onResend={() => void sendPhoneCode()} onChangeNumber={() => { setOtp(null); setErrors({}); }}
          submitLabel={t("signup.continue")}
        />
      ) : (
        <form onSubmit={sendPhoneCode} className="space-y-4" noValidate>
          <Field id="signup-phone" label={t("login.mobile_number")} error={errors.phone}>
            <PhoneInput id="signup-phone" value={phone} onChange={(v) => { setPhone(v); setErrors({}); }} onCountryChange={(c) => setCountry(c.code)} error={Boolean(errors.phone)} />
          </Field>
          <Button type="submit" className="h-11 w-full" loading={busy}>{t("login.send_code")}</Button>
          <BackToOptions onClick={() => go("choose")} disabled={busy} />
        </form>
      ))}

      {step === "details" && (
        <form onSubmit={submitDetails} className="space-y-4" noValidate>
          {ticket && (
            <p className="flex items-center gap-2 border border-[var(--success)] bg-[var(--success-soft)] px-3 py-2.5 text-sm text-[var(--text)]">
              <CheckCircle2 className="h-4 w-4 shrink-0 text-[var(--success)]" aria-hidden />
              <span>{richText(t("signup.valueverified_on_whatsapp"), { value: <span className="font-semibold">{formatPhone(ticket.phone)} </span> })}</span>
            </p>
          )}
          <Field id="name" label={t("signup.full_name")} error={errors.name}>
            <Input id="name" autoComplete="name" autoFocus placeholder={t("signup.arjun_nair")} value={name} onChange={(e) => setName(e.target.value)} aria-invalid={Boolean(errors.name) || undefined} className="h-11" />
          </Field>
          <Field
            id="email" error={errors.email}
            label={ticket && !owner ? t("signup.email_optional", "Email address (optional)") : t("auth.email_address")}
            hint={ticket && owner ? t("signup.email_receipts", "For receipts and account recovery.") : undefined}
          >
            <Input id="email" type="email" autoComplete="email" placeholder="you@example.com" value={email} onChange={(e) => setEmail(e.target.value)} aria-invalid={Boolean(errors.email) || undefined} className="h-11" />
          </Field>
          {!ticket && (
            <Field id="password" label={t("signup.password")} error={errors.password} hint={t("signup.at_least_8_characters")}>
              <div className="relative">
                <Input id="password" type={showPassword ? "text" : "password"} autoComplete="new-password" value={password} onChange={(e) => setPassword(e.target.value)} aria-invalid={Boolean(errors.password) || undefined} className="h-11 pr-11" />
                <button
                  type="button" onClick={() => setShowPassword((v) => !v)}
                  className="absolute right-0 top-0 flex h-11 w-11 items-center justify-center text-[var(--text-secondary)] hover:text-[var(--text)]"
                  aria-label={showPassword ? t("signup.hide_password") : t("signup.show_password")}
                >
                  {showPassword ? <EyeOff className="h-4 w-4" aria-hidden /> : <Eye className="h-4 w-4" aria-hidden />}
                </button>
              </div>
            </Field>
          )}
          <Button type="submit" className="h-11 w-full" loading={busy}>{ticket ? t("signup.create_account") : t("signup.continue")}</Button>
          {!ticket && <BackToOptions onClick={() => go("choose")} disabled={busy} />}
        </form>
      )}

      {step === "emailCode" && (
        <form onSubmit={createWithEmailCode} className="space-y-4" noValidate>
          <Field id="email-code" label={t("signup.email_code", "Email verification code")} error={errors.code} hint={t("signup.check_spam", "Not in your inbox? Check Spam or Promotions.")}>
            <Input
              id="email-code" value={code} autoFocus inputMode="numeric" autoComplete="one-time-code" maxLength={6}
              onChange={(e) => setCode(e.target.value.replace(/\D/g, "").slice(0, 6))}
              className="h-12 text-center text-lg font-semibold tabular-nums tracking-[0.4em]"
            />
          </Field>
          {emailTestMode && <p className="text-center text-xs text-[var(--text-secondary)]">Test server: use code 123456</p>}
          <Button type="submit" className="h-11 w-full" loading={busy} disabled={code.length !== 6}>{t("signup.create_account")}</Button>
          <div className="flex justify-between">
            <Button type="button" variant="ghost" onClick={() => go("details")} disabled={busy}>{t("signup.edit_details", "Edit details")}</Button>
            <Button type="button" variant="ghost" onClick={() => void sendEmailCode()} disabled={busy || emailResendIn > 0}>
              {emailResendIn > 0 ? t("signup.resend_in", "Resend in {seconds}s", { seconds: emailResendIn }) : t("signup.resend", "Resend code")}
            </Button>
          </div>
        </form>
      )}

      <p className="mt-8 border-t border-[var(--border)] pt-5 text-center text-sm text-[var(--text-secondary)]">
        {t("signup.already_have_an_account")}{" "}
        <Link href="/login" className="font-semibold text-[var(--link)] underline-offset-2 hover:underline">{t("auth.signIn")}</Link>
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
