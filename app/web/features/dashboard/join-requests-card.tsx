"use client";

import { useCallback, useEffect, useState } from "react";
import { Check, UserPlus, X } from "lucide-react";
import { Button } from "@/components/ui/button";
import { repsiApi, type JoinRequest } from "@/lib/api";

/**
 * Owner dashboard: people who asked to join this gym (by code, link or QR). Approving adds them as
 * a member; assigning a plan stays a separate, explicit step. Hidden when nothing is waiting or
 * the signed-in role can't review requests.
 */
export function JoinRequestsCard({ onChange }: { onChange?: () => void }) {
  const [rows, setRows] = useState<JoinRequest[] | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(() => {
    repsiApi
      .listJoinRequests()
      .then(setRows)
      .catch(() => setRows([]));
  }, []);

  useEffect(load, [load]);

  async function review(id: string, approve: boolean) {
    setBusy(id);
    setError(null);
    try {
      await (approve ? repsiApi.approveJoinRequest(id) : repsiApi.declineJoinRequest(id));
      setRows((r) => (r ?? []).filter((x) => x.id !== id));
      onChange?.();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Couldn't update the request");
    } finally {
      setBusy(null);
    }
  }

  if (!rows || rows.length === 0) return null;
  return (
    <section
      aria-labelledby="join-requests-title"
      className="rounded-2xl border border-[var(--primary)]/30 bg-[var(--surface)] p-5"
    >
      <div className="flex items-center gap-2">
        <UserPlus className="h-4 w-4 text-[var(--primary)]" aria-hidden />
        <h2 id="join-requests-title" className="text-sm font-semibold text-[var(--text)]">
          {rows.length === 1 ? "1 person wants to join" : `${rows.length} people want to join`}
        </h2>
      </div>
      <ul className="mt-4 divide-y divide-[var(--border)]">
        {rows.map((r) => (
          <li key={r.id} className="flex flex-wrap items-center gap-3 py-3">
            <div className="min-w-0 flex-1">
              <p className="truncate font-medium text-[var(--text)]">{r.user_name || "New member"}</p>
              <p className="truncate text-xs text-[var(--text-muted)]">
                {[r.user_email, r.user_phone].filter(Boolean).join(" · ")}
                {r.message ? ` — "${r.message}"` : ""}
              </p>
            </div>
            <div className="flex gap-2">
              <Button
                size="sm"
                variant="outline"
                disabled={busy === r.id}
                onClick={() => review(r.id, false)}
                aria-label={`Decline ${r.user_name || "request"}`}
              >
                <X className="h-4 w-4" aria-hidden /> Decline
              </Button>
              <Button
                size="sm"
                disabled={busy === r.id}
                onClick={() => review(r.id, true)}
                aria-label={`Approve ${r.user_name || "request"}`}
              >
                <Check className="h-4 w-4" aria-hidden /> Approve
              </Button>
            </div>
          </li>
        ))}
      </ul>
      {error && (
        <p role="alert" className="mt-2 text-sm text-[var(--error)]">
          {error}
        </p>
      )}
    </section>
  );
}
