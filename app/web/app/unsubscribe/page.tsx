"use client";

import { Suspense, useState } from "react";
import { useSearchParams } from "next/navigation";
import { Button } from "@/components/ui/button";
import { API_BASE } from "@/lib/api-base";

function Unsubscribe() {
  const params = useSearchParams();
  const u = params.get("u");
  const t = params.get("t");
  const [state, setState] = useState<"idle" | "busy" | "done" | "error">("idle");
  const [error, setError] = useState("");

  const confirm = async () => {
    setState("busy");
    try {
      const res = await fetch(`${API_BASE}/platform-comms/unsubscribe`, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ user_id: u, token: t }) });
      if (!res.ok) throw new Error((await res.json().catch(() => null))?.detail || "This link could not be used.");
      setState("done");
    } catch (e) {
      setError(e instanceof Error ? e.message : "Something went wrong.");
      setState("error");
    }
  };

  return (
    <main className="mx-auto flex min-h-screen max-w-md flex-col items-center justify-center gap-4 p-6 text-center">
      <h1 className="text-2xl font-semibold text-[var(--text)]">Email preferences</h1>
      {!u || !t ? (
        <p className="text-sm text-[var(--error)]" role="alert">This unsubscribe link is incomplete. Open it again from the email.</p>
      ) : state === "done" ? (
        <p className="text-sm text-[var(--text-secondary)]">You are unsubscribed from REPSI announcements and promotions. Account and security emails still reach you.</p>
      ) : (
        <>
          <p className="text-sm text-[var(--text-secondary)]">Stop receiving REPSI announcement and promotional emails? Account and security emails will continue.</p>
          <Button onClick={confirm} loading={state === "busy"}>Unsubscribe</Button>
          {state === "error" && <p className="text-sm text-[var(--error)]" role="alert">{error}</p>}
        </>
      )}
    </main>
  );
}

export default function UnsubscribePage() {
  return (
    <Suspense>
      <Unsubscribe />
    </Suspense>
  );
}
