"use client";

import { useEffect } from "react";
import { usePathname, useRouter } from "next/navigation";
import { isMarketingPath } from "@/lib/marketing-routes";
import { isDesktopApp } from "@/lib/saas-billing";

/**
 * Inside the REPSI desktop (Tauri) shell the app behaves like the mobile app: it opens on sign-in,
 * never shows the marketing site, and has no browser right-click menu outside text fields.
 */
export function DesktopShell() {
  const pathname = usePathname();
  const router = useRouter();

  useEffect(() => {
    if (!isDesktopApp()) return;
    document.documentElement.dataset.shell = "desktop";
    const onContextMenu = (e: MouseEvent) => {
      const el = e.target as HTMLElement | null;
      if (el?.closest("input, textarea, [contenteditable='true']")) return;
      e.preventDefault();
    };
    document.addEventListener("contextmenu", onContextMenu);
    return () => document.removeEventListener("contextmenu", onContextMenu);
  }, []);

  useEffect(() => {
    if (pathname && isDesktopApp() && isMarketingPath(pathname)) router.replace("/login");
  }, [pathname, router]);

  return null;
}
