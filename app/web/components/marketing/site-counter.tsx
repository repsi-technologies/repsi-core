"use client";

import { useEffect, useRef } from "react";
import { usePathname } from "next/navigation";
import { API_BASE } from "@/lib/api-base";
import { APP_URL } from "@/lib/app-url";
import { GITHUB_REPO_URL } from "@/lib/releases";

type Press = "start_free" | "sign_in" | "download" | "contact";
type SiteEvent = { kind: "view"; path: string; source?: string } | { kind: "click"; path: string; name: Press };

/** Sent without waiting and without reading the answer, so it also goes out while the page is closing. No cookie is set. */
function send(event: SiteEvent) {
  // Test copies of the site (previews) talk to the live API, so they must not count.
  if (!/^((www\.)?repsi\.app|localhost|127\.0\.0\.1)$/.test(window.location.hostname)) return;
  // A string goes as plain text, which a browser may send to api.repsi.app without asking it first.
  navigator.sendBeacon?.(`${API_BASE}/site/event`, JSON.stringify(event));
}

export const countPress = (name: Press) => send({ kind: "click", name, path: window.location.pathname });

/** Where this visit came from; nothing when the visitor was already on the site. */
function source(): string | undefined {
  const tagged = new URLSearchParams(window.location.search).get("utm_source")?.trim().toLowerCase().replace(/\s+/g, "-");
  if (tagged) return tagged.slice(0, 80);
  if (!document.referrer) return "direct";
  const host = new URL(document.referrer).hostname;
  return host === window.location.hostname ? undefined : host.slice(0, 80) || "direct";
}

function pressOf(link: HTMLAnchorElement): Press | null {
  if (/^(mailto|tel):$/.test(link.protocol) || link.hostname === "wa.me") return "contact";
  if (link.href.startsWith(`${GITHUB_REPO_URL}/releases/`)) return "download";
  if (link.origin === new URL(APP_URL).origin) return "sign_in";
  if (link.origin !== window.location.origin) return null;
  return link.pathname === "/signup" ? "start_free" : link.pathname === "/login" ? "sign_in" : null;
}

/** Counts page visits and presses of the buttons that matter on repsi.app, for Super admin > Costs and traffic. */
export function SiteCounter() {
  const pathname = usePathname();
  const last = useRef<string | null>(null);

  useEffect(() => {
    if (last.current === pathname) return; // React runs effects twice in development
    send({ kind: "view", path: pathname, source: last.current === null ? source() : undefined });
    last.current = pathname;
  }, [pathname]);

  useEffect(() => {
    const onClick = (e: MouseEvent) => {
      const link = e.target instanceof Element ? e.target.closest<HTMLAnchorElement>("a[href]") : null;
      const name = link && pressOf(link);
      if (name) countPress(name);
    };
    document.addEventListener("click", onClick, { capture: true });
    return () => document.removeEventListener("click", onClick, { capture: true });
  }, []);

  return null;
}
