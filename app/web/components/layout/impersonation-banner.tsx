"use client";

import { useEffect, useState } from "react";
import { Eye } from "lucide-react";
import { API_BASE } from "@/lib/api-base";
import { setAuthCookie, clearAuthCookie } from "@/lib/auth";

type Support = { target: string; admin: string; until: number; return_to?: string };

/**
 * Shown on every page while a super admin is in read-only support mode. Leaving ends the support
 * session on the server (audited), restores the admin's own sign-in and returns to the user's page.
 */
export function ImpersonationBanner() {
  const [info, setInfo] = useState<Support | null>(null);
  const [left, setLeft] = useState("");
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    try {
      const raw = localStorage.getItem("repsi_support_mode");
      if (raw) setInfo(JSON.parse(raw));
    } catch {
      localStorage.removeItem("repsi_support_mode");
    }
  }, []);

  const restore = (returnTo?: string) => {
    try {
      const backup = JSON.parse(localStorage.getItem("repsi_sa_backup") || "{}") as Record<string, string | null>;
      const { cookie, ...store } = backup;
      Object.entries(store).forEach(([k, v]) => (v === null ? localStorage.removeItem(k) : localStorage.setItem(k, v)));
      if (cookie) setAuthCookie(cookie);
      else clearAuthCookie();
    } catch {
      /* fall through to a clean sign-out below */
    }
    localStorage.removeItem("repsi_sa_backup");
    localStorage.removeItem("repsi_support_mode");
    window.location.assign(returnTo || "/superadmin/users");
  };

  const exit = async (returnTo?: string) => {
    setBusy(true);
    try {
      await fetch(`${API_BASE}/superadmin/accounts/support-mode/end`, { method: "POST", headers: { Authorization: `Bearer ${localStorage.getItem("repsi_auth_token")}` } });
    } catch {
      /* the token expires on its own within 30 minutes */
    }
    restore(returnTo);
  };

  useEffect(() => {
    if (!info) return;
    const tick = () => {
      const ms = info.until - Date.now();
      if (ms <= 0) { void exit(info.return_to); return; }
      setLeft(`${Math.floor(ms / 60000)}:${String(Math.floor((ms % 60000) / 1000)).padStart(2, "0")}`);
    };
    tick();
    const id = setInterval(tick, 1000);
    return () => clearInterval(id);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [info]);

  if (!info) return null;
  return (
    <div role="status" className="sticky top-0 z-[100] flex items-center justify-center gap-3 bg-[var(--warning)] px-3 py-1.5 text-xs font-medium text-black">
      <Eye className="h-3.5 w-3.5 shrink-0" />
      <span className="truncate">Support mode: viewing as {info.target} (read-only) · {left} left</span>
      <button disabled={busy} onClick={() => exit(info.return_to)} className="shrink-0 rounded bg-black/80 px-2 py-0.5 text-white hover:bg-black disabled:opacity-60">
        {busy ? "Exiting…" : "Exit"}
      </button>
    </div>
  );
}
