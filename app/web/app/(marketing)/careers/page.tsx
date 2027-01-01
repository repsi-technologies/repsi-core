"use client";

import { useState } from "react";
import { CheckCircle2 } from "lucide-react";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { sendSiteMessage } from "@/lib/site-message";

const control = "w-full rounded-lg border border-[var(--border)] bg-[var(--surface)] px-3 text-base text-[var(--text)] placeholder:text-[var(--text-secondary)] focus:outline-none focus:ring-2 focus:ring-[var(--ring)]";

export default function CareersPage() {
  const [state, setState] = useState<"idle" | "sending" | "sent">("idle");
  const [error, setError] = useState("");

  const submit = async (e: React.FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    const f = new FormData(e.currentTarget);
    const text = (k: string) => String(f.get(k) ?? "").trim();
    setState("sending");
    setError("");
    try {
      await sendSiteMessage({ kind: "career", name: text("name"), email: text("email"), phone: text("phone"), subject: text("work"), details: { "About them": text("about"), Link: text("link") } });
      setState("sent");
    } catch (err) {
      setError(err instanceof Error ? err.message : "Please try again.");
      setState("idle");
    }
  };

  return (
    <div className="flex min-h-screen flex-col bg-[var(--background)] font-sans text-[var(--text)] antialiased">
      <MarketingNav />
      <main className="mx-auto w-full max-w-2xl flex-1 px-4 pb-20 pt-14 sm:px-6">
        <h1 className="text-4xl font-bold leading-tight sm:text-5xl">Work with Repsi</h1>
        <p className="mt-4 text-lg text-[var(--text-secondary)]">
          We build the software gyms, studios and trainers run their day on. There are no open roles listed right now, but we read every message, so tell us what you do.
        </p>

        {state === "sent" ? (
          <div role="status" className="mt-10 rounded-2xl border border-[var(--border)] bg-[var(--surface)] p-8 text-center">
            <CheckCircle2 className="mx-auto h-10 w-10 text-[var(--primary-dark)]" />
            <p className="mt-3 text-lg font-semibold">We have your message</p>
            <p className="mt-1 text-sm text-[var(--text-secondary)]">If there&apos;s a fit, we&apos;ll email you.</p>
          </div>
        ) : (
          <form onSubmit={submit} className="mt-10 space-y-4 rounded-2xl border border-[var(--border)] bg-[var(--surface)] p-6 sm:p-8">
            <div className="grid gap-4 sm:grid-cols-2">
              <label className="space-y-1 text-sm font-semibold">Name<input name="name" required minLength={2} maxLength={120} autoComplete="name" className={`${control} h-11 font-normal`} /></label>
              <label className="space-y-1 text-sm font-semibold">Email<input name="email" type="email" required autoComplete="email" className={`${control} h-11 font-normal`} /></label>
              <label className="space-y-1 text-sm font-semibold">Phone (optional)<input name="phone" type="tel" maxLength={40} autoComplete="tel" className={`${control} h-11 font-normal`} /></label>
              <label className="space-y-1 text-sm font-semibold">What you do<input name="work" required maxLength={160} placeholder="Design, sales, engineering" className={`${control} h-11 font-normal`} /></label>
            </div>
            <label className="block space-y-1 text-sm font-semibold">Link to your work or CV (optional)<input name="link" maxLength={500} className={`${control} h-11 font-normal`} /></label>
            <label className="block space-y-1 text-sm font-semibold">About you<textarea name="about" required minLength={10} maxLength={4000} rows={6} className={`${control} py-2 font-normal`} /></label>
            {error && <p role="alert" className="text-sm text-[var(--error)]">{error}</p>}
            <button type="submit" disabled={state === "sending"} className="min-h-11 w-full rounded-lg bg-[var(--primary)] px-5 text-sm font-bold text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)] disabled:opacity-60">
              {state === "sending" ? "Sending…" : "Send"}
            </button>
          </form>
        )}
      </main>
      <MarketingFooter />
    </div>
  );
}
