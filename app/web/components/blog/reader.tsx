"use client";

import { useEffect, useState } from "react";
import { Share2 } from "lucide-react";
import { API_BASE } from "@/lib/api-base";

/** Counts one read, without storing who. */
export function CountView({ slug }: { slug: string }) {
  useEffect(() => {
    fetch(`${API_BASE}/blog/posts/${slug}/view`, { method: "POST" }).catch(() => {});
  }, [slug]);
  return null;
}

export function ShareButton({ title }: { title: string }) {
  const [copied, setCopied] = useState(false);
  const share = async () => {
    const url = window.location.href;
    try {
      if (navigator.share) await navigator.share({ title, url });
      else {
        await navigator.clipboard.writeText(url);
        setCopied(true);
        setTimeout(() => setCopied(false), 2000);
      }
    } catch {
      /* closed the share sheet */
    }
  };
  return (
    <button onClick={share} className="inline-flex min-h-10 items-center gap-1.5 rounded-lg border border-[var(--border)] bg-[var(--surface)] px-4 text-sm font-semibold text-[var(--text)] hover:bg-[var(--surface-secondary)]">
      <Share2 className="h-4 w-4" /> {copied ? "Link copied" : "Share"}
    </button>
  );
}
