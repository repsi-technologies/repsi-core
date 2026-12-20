"use client";

import { useEffect, useRef, useState } from "react";
import { Loader2 } from "lucide-react";
import { applySession, authApi, safeRedirect } from "@/lib/auth-client";
import { appLink } from "@/lib/app-url";

/**
 * Way into the platform control center. There is no sign-in form on this site: super admins sign in to
 * the REPSI app, which opens this page with a one-time code (#handoff=CODE, never sent to a server in
 * the URL). It is outside app/superadmin so the control-center shell doesn't wrap it.
 */
export default function SuperAdminEnterPage() {
  const started = useRef(false);
  const [message, setMessage] = useState("");

  useEffect(() => {
    if (started.current) return;
    started.current = true;
    const code = new URLSearchParams(window.location.hash.slice(1)).get("handoff");
    const query = new URLSearchParams(window.location.search);
    const to = safeRedirect(query.get("to") ?? query.get("redirect"));
    window.history.replaceState(null, "", window.location.pathname);
    const signIn = code ? authApi.consumeLoginHandoff(code) : Promise.reject(new Error("no code"));
    signIn
      .then((session) => {
        applySession(session);
        window.location.replace(to?.startsWith("/superadmin/") && !to.startsWith("/superadmin/enter") ? to : "/superadmin/overview");
      })
      .catch(() =>
        setMessage(code ? "This sign-in link has expired or was already used." : "Sign in to the REPSI app as a super admin, then open the control center from there.")
      );
  }, []);

  return (
    <main className="mx-auto flex min-h-screen max-w-md flex-col items-center justify-center gap-5 px-6 text-center">
      {message ? (
        <>
          <h1 className="text-2xl font-semibold text-[var(--text)]">Open the control center from the app</h1>
          <p className="text-[var(--text-secondary)]">{message}</p>
          <a href={appLink("/admin/dashboard")} className="inline-flex h-12 items-center rounded-lg bg-[var(--primary)] px-5 font-medium text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)]">
            Open the REPSI app
          </a>
        </>
      ) : (
        <p role="status" className="flex items-center gap-2 text-[var(--text-muted)]">
          <Loader2 className="h-4 w-4 animate-spin" aria-hidden /> Signing you in from the app…
        </p>
      )}
    </main>
  );
}
