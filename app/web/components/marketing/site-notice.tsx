"use client";

import { useEffect, useState } from "react";
import { X } from "lucide-react";
import { API_BASE } from "@/lib/api-base";

type Notice = { text: string; url: string | null };
const KEY = "repsi_notice_closed";

/** The notice set in the control center (Settings → Website notice). Closing it hides that text for good, not the next one. */
export function SiteNotice() {
  const [notice, setNotice] = useState<Notice | null>(null);
  useEffect(() => {
    let gone = false;
    fetch(`${API_BASE}/public/platform`)
      .then((r) => (r.ok ? r.json() : null))
      .then((d) => {
        if (!gone && d?.announcement && localStorage.getItem(KEY) !== d.announcement) setNotice({ text: d.announcement, url: d.announcement_url });
      })
      .catch(() => {});
    return () => { gone = true; };
  }, []);
  if (!notice) return null;
  const close = () => { localStorage.setItem(KEY, notice.text); setNotice(null); };
  return (
    <div role="region" aria-label="Notice" className="flex items-center gap-3 bg-[var(--primary)] px-4 py-2 text-[var(--primary-foreground)]">
      <p className="flex-1 text-center text-sm font-semibold">
        {notice.url ? <a href={notice.url} className="underline underline-offset-4">{notice.text}</a> : notice.text}
      </p>
      <button onClick={close} aria-label="Close notice" className="rounded-md p-2 hover:bg-black/10"><X className="h-4 w-4" /></button>
    </div>
  );
}
