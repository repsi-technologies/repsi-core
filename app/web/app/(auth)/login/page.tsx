"use client";

import { Suspense, useEffect, useRef, useState } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { Eye, EyeOff, Loader2 } from "lucide-react";
import { useGoogleLogin } from "@react-oauth/google";

import { PhoneInput } from "@/components/ui/phone-input";
import { AuthOptions, BackToOptions } from "@/components/auth/auth-options";
import { Button } from "@/components/ui/button";
import { OtpVerification } from "@/components/auth/otp-verification";
import { ApiError, SIGNUP_TICKET_KEY, applySession, authApi, safeRedirect, type SessionToken } from "@/lib/auth-client";
import { isValidPhone, splitPhone } from "@/lib/countries";
import { getAuthUser, hasAuthSession } from "@/lib/auth";
import { cn } from "@/lib/utils";
import { useTranslation } from "@/lib/i18n";

// The seeded test account exists only on a local API (reset_db); never ship the shortcut.
const SHOW_DEV_LOGIN = process.env.NODE_ENV !== "production";

const inputClass =
  "flex h-11 w-full border bg-[var(--surface)] px-3 text-sm text-[var(--text)] placeholder:text-[var(--text-muted)] outline-none transition-colors focus-visible:ring-2 focus-visible:ring-[var(--ring)] focus-visible:border-[var(--ring)]";

function LoginForm() {
  const { t } = useTranslation();
  const router = useRouter();
  const params = useSearchParams();
  const redirect = safeRedirect(params.get("redirect"));

  const [method, setMethod] = useState<"choose" | "email" | "phone">("choose");
  const [googleLoading, setGoogleLoading] = useState(false);
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  const [phone, setPhone] = useState("");
  const [country, setCountry] = useState("IN");
  const [otpPhone, setOtpPhone] = useState<string | null>(null);
  const [resendIn, setResendIn] = useState(30);
  const [testMode, setTestMode] = useState(false);
  const [otpError, setOtpError] = useState("");
  const [verifying, setVerifying] = useState(false);
  const [resending, setResending] = useState(false);

  // Opened from the app with a one-time sign-in (#handoff=CODE, never sent to the server in the URL):
  // exchange it for a session and go straight on. The code is dropped from the address bar first.
  const handoffStarted = useRef(false);
  const [handingOff, setHandingOff] = useState(false);
  useEffect(() => {
    const code = new URLSearchParams(window.location.hash.slice(1)).get("handoff");
    if (!code || handoffStarted.current) return;
    handoffStarted.current = true;
    window.history.replaceState(null, "", window.location.pathname + window.location.search);
    setHandingOff(true);
    authApi
      .consumeLoginHandoff(code)
      .then(finish)
      .catch(() => {
        setHandingOff(false);
        setError("That sign-in link from the app has expired or was already used. Please sign in.");
      });
    // eslint-disable-next-line react-hooks/exhaustive-deps -- runs once, on arrival
  }, []);

  // Already signed in (e.g. reopening the desktop app): go straight to the workspace.
  useEffect(() => {
    if (handoffStarted.current) return; // the one-time sign-in above decides where to go
    const user = hasAuthSession() ? getAuthUser() : null;
    if (!user) return;
    const wantsAdmin = redirect?.startsWith("/superadmin") ?? false;
    if (user.role === "SUPER_ADMIN") {
      router.replace(redirect || "/superadmin/overview");
      return;
    }
    // Signed in with another account but heading for the control center: show the form so the
    // super admin can sign in, instead of bouncing back to a page that would send them here again.
    if (wantsAdmin) return;
    if (user.onboardingRequired) router.replace("/onboarding");
    else if (user.workspaceSlug) router.replace(redirect || `/${user.workspaceSlug}/dashboard`);
    else if (user.fitnessMode === "independent") router.replace(redirect || "/independent");
    else router.replace("/onboarding");
  }, [redirect, router]);

  // Warm up the pages people land on after signing in, so the hand-off feels instant.
  useEffect(() => {
    router.prefetch("/independent");
    router.prefetch("/onboarding");
  }, [router]);

  function finish(session: SessionToken) {
    const next = applySession(session);
    // Deep links are honoured once the account has somewhere to land; invitation links
    // always are, since accepting one is how a new person joins an organization.
    // The control center only for super admins; anyone else goes to their own home.
    const isAdmin = (session.role || session.user?.role) === "SUPER_ADMIN";
    const honour =
      redirect &&
      (!redirect.startsWith("/superadmin") || isAdmin) &&
      (!session.onboarding_required || redirect.startsWith("/invite"));
    router.replace(honour ? redirect : next);
  }

  async function handlePasswordLogin(e: React.FormEvent) {
    e.preventDefault();
    setError("");
    if (!email.trim() || !password) {
      setError(t("login.enter_your_email_or_phone_number"));
      return;
    }
    setLoading(true);
    try {
      const looksLikePhone = !email.includes("@");
      finish(await authApi.login(email.trim(), password, looksLikePhone ? "IN" : undefined));
    } catch (err) {
      setError(err instanceof ApiError ? err.message : t("login.sign_in_failed_please_try_again"));
      setLoading(false);
    }
  }

  async function handleIndividualLogin() {
    setError("");
    setMethod("email");
    setEmail("indi@repsi.app");
    setPassword("12345678");
    setLoading(true);
    try {
      finish(await authApi.login("indi@repsi.app", "12345678"));
    } catch (err) {
      setError(err instanceof ApiError ? err.message : t("login.sign_in_failed_please_try_again"));
      setLoading(false);
    }
  }

  async function sendOtp(e?: React.FormEvent) {
    e?.preventDefault();
    setError("");
    const { national } = splitPhone(phone, country as never);
    if (!national || !isValidPhone(phone, country as never)) {
      setError(t("login.enter_a_valid_mobile_number_for"));
      return;
    }
    setLoading(true);
    try {
      const res = await authApi.requestOtp(national, country, "login");
      setOtpPhone(res.phone);
      setResendIn(res.resend_in);
      setTestMode(res.test_mode);
      setOtpError("");
    } catch (err) {
      setError(err instanceof ApiError ? err.message : t("login.couldn_t_send_the_code_please"));
    } finally {
      setLoading(false);
    }
  }

  async function resendOtp() {
    if (!otpPhone) return;
    setResending(true);
    setOtpError("");
    try {
      const res = await authApi.requestOtp(otpPhone, country, "login");
      setResendIn(res.resend_in);
    } catch (err) {
      setOtpError(err instanceof ApiError ? err.message : t("login.couldn_t_resend_the_code"));
    } finally {
      setResending(false);
    }
  }

  async function verifyOtp(code: string) {
    if (!otpPhone) return;
    setVerifying(true);
    setOtpError("");
    try {
      const res = await authApi.verifyOtp(otpPhone, country, code);
      if (res.status === "authenticated" && res.token) {
        finish(res.token);
        return;
      }
      // Verified number without an account: continue sign-up with the verified phone.
      sessionStorage.setItem(
        SIGNUP_TICKET_KEY,
        JSON.stringify({ token: res.registration_token, phone: res.phone, at: Date.now() })
      );
      router.push("/signup?continue=1");
    } catch (err) {
      setOtpError(err instanceof ApiError ? err.message : t("login.verification_failed_please_try_again"));
      setVerifying(false);
    }
  }

  const isGoogleConfigured = Boolean(
    process.env.NEXT_PUBLIC_GOOGLE_CLIENT_ID &&
    process.env.NEXT_PUBLIC_GOOGLE_CLIENT_ID !== "placeholder"
  );

  const handleGoogleLogin = useGoogleLogin({
    onSuccess: async (tokenResponse) => {
      setError("");
      try {
        finish(await authApi.google(tokenResponse.access_token));
      } catch (err) {
        setError(err instanceof ApiError ? err.message : t("login.google_sign_in_failed_please_try"));
        setGoogleLoading(false);
      }
    },
    onError: () => {
      setGoogleLoading(false);
      setError(t("login.google_sign_in_was_cancelled_or"));
    },
    onNonOAuthError: () => setGoogleLoading(false),
  });

  function onGoogleClick() {
    if (!isGoogleConfigured) {
      setError(t("login.google_sign_in_is_not_configured"));
      return;
    }
    setGoogleLoading(true);
    handleGoogleLogin();
  }

  if (handingOff) {
    return (
      <div role="status" className="flex w-full max-w-[400px] items-center justify-center gap-2 py-16 text-sm text-[var(--text-muted)]">
        <Loader2 className="h-4 w-4 animate-spin" aria-hidden /> Signing you in from the app…
      </div>
    );
  }

  return (
    <div className="w-full max-w-[400px]">
      <div className="mb-6 text-center">
        <h1 className="text-[28px] font-bold tracking-tight text-[var(--text)] sm:text-[30px]">{t("login.welcome_back")}</h1>
        <p className="mt-1.5 text-[15px] text-[var(--text-muted)]">{t("login.subtitle", "Sign in to your gym or your own fitness")}</p>
      </div>

      {otpPhone ? (
        <div className="space-y-4">
          <OtpVerification
            phone={otpPhone}
            resendIn={resendIn}
            testMode={testMode}
            verifying={verifying}
            resending={resending}
            error={otpError}
            onVerify={verifyOtp}
            onResend={resendOtp}
            onChangeNumber={() => {
              setOtpPhone(null);
              setOtpError("");
            }}
            submitLabel="Verify & sign in"
          />
        </div>
      ) : (
        <div className="space-y-4">
          <div aria-live="polite">
            {error && (
              <div role="alert" className="border border-[var(--error)] bg-[var(--error-soft)] px-3.5 py-2.5 text-sm text-[var(--error)]">
                {error}
              </div>
            )}
          </div>

          {method === "choose" ? (
            <>
              <AuthOptions
                mode="login"
                busy={loading || googleLoading}
                googleLoading={googleLoading}
                onGoogle={onGoogleClick}
                onMobile={() => { setMethod("phone"); setError(""); }}
                onEmail={() => { setMethod("email"); setError(""); }}
              />
            {SHOW_DEV_LOGIN && (
              <button
                type="button"
                onClick={handleIndividualLogin}
                disabled={loading}
                className="inline-flex h-8 w-full cursor-pointer items-center justify-center rounded-lg border border-dashed border-[var(--border)] px-3 text-xs font-medium text-[var(--text-muted)] transition-colors hover:text-[var(--text)] disabled:cursor-not-allowed disabled:opacity-60"
              >
                Dev · Independent test login
              </button>
            )}
            </>
          ) : method === "email" ? (
            <form onSubmit={handlePasswordLogin} className="space-y-4" noValidate>
              <div>
                <label htmlFor="email" className="mb-1.5 block text-sm font-medium text-[var(--text)]">
                  {t("login.email_or_phone")}
                </label>
                <input
                  id="email"
                  type="text"
                  autoComplete="username"
                  autoFocus
                  placeholder="you@example.com"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  className={cn(inputClass, "border-[var(--border)]")}
                />
              </div>
              <div>
                <div className="mb-1.5 flex items-center justify-between">
                  <label htmlFor="password" className="text-sm font-medium text-[var(--text)]">
                    {t("login.password")}
                  </label>
                  <Link href="/forgot-password" className="text-xs text-[var(--text-muted)] hover:text-[var(--primary-dark)]">
                    {t("login.forgot_password")}
                  </Link>
                </div>
                <div className="relative">
                  <input
                    id="password"
                    type={showPassword ? "text" : "password"}
                    autoComplete="current-password"
                    placeholder="••••••••"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    className={cn(inputClass, "border-[var(--border)] pr-10")}
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword(!showPassword)}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-[var(--text-muted)] hover:text-[var(--text)]"
                    aria-label={showPassword ? t("login.hide_password") : t("login.show_password")}
                  >
                    {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                  </button>
                </div>
              </div>

              <SubmitButton loading={loading} label={t("auth.signIn")} />
              <BackToOptions onClick={() => { setMethod("choose"); setError(""); }} disabled={loading} />
            </form>
          ) : (
            <form onSubmit={sendOtp} className="space-y-4" noValidate>
              <div>
                <label htmlFor="login-phone" className="mb-1.5 block text-sm font-medium text-[var(--text)]">
                  {t("login.mobile_number")}
                </label>
                <PhoneInput
                  id="login-phone"
                  value={phone}
                  onChange={(v) => {
                    setPhone(v);
                    setError("");
                  }}
                  onCountryChange={(c) => setCountry(c.code)}
                />
                <p className="mt-1.5 text-xs text-[var(--text-muted)]">{t("login.we_ll_send_a_one_time")}</p>
              </div>
              <SubmitButton loading={loading} label={t("login.send_code")} />
              <BackToOptions onClick={() => { setMethod("choose"); setError(""); }} disabled={loading} />
            </form>
          )}
        </div>
      )}

      <div className="mt-8 border-t border-[var(--border)] pt-5 text-center text-sm text-[var(--text-muted)]">
        <p>
          {t("login.don_t_have_an_account")}{" "}
          <Link href="/signup?mode=independent" className="font-semibold text-[var(--link)] hover:underline">
            {t("login.start_free", "Start free personal fitness")}
          </Link>
        </p>
        <p className="mt-1.5 text-xs">
          {t("login.run_a_gym", "Run a gym or studio?")}{" "}
          <Link href="/signup?mode=gym" className="font-medium text-[var(--text)] underline-offset-2 hover:underline">
            {t("login.set_up_gym", "Set up a gym")}
          </Link>
        </p>
      </div>
    </div>
  );
}

function SubmitButton({ loading, label }: { loading: boolean; label: string }) {
  return <Button type="submit" className="h-11 w-full" loading={loading}>{label}</Button>;
}

export default function LoginPage() {
  return (
    <Suspense fallback={null}>
      <LoginForm />
    </Suspense>
  );
}
