"use client";

import { useEffect, useState } from "react";
import { useRouter, usePathname } from "next/navigation";
import { RepsiBrandLoader } from "@/components/ui/repsi-brand-loader";

const PUBLIC_PREFIXES = [
  "/",
  "/features",
  "/pricing",
  "/pay", // central checkout: shows its own sign-in prompt and must receive app handoff links unauthenticated
  "/about",
  "/contact",
  "/kiosk", // check-in tablet: opened with its own key, no account signed in
  "/unsubscribe", // signed one-click link from announcement emails; no sign-in
  "/superadmin/enter", // one-time sign-in from the app
  "/how-it-works",
  "/integrations",
  "/tour",
  "/changelog",
  "/solutions",
  "/use-cases",
  "/blog",
  "/guides",
  "/help",
  "/docs",
  "/owner", // public how-to guides (lib/guides-data.ts)
  "/trainer",
  "/user",
  "/download",
  "/downloads",
  "/careers",
  "/partners",
  "/privacy",
  "/delete-account",
  "/terms",
  "/compare",
  "/cities",
  "/gym-management-software-india",
];

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const router = useRouter();
  const pathname = usePathname();
  const [authorized, setAuthorized] = useState<boolean | null>(null);

  useEffect(() => {
    if (!pathname) return;

    const normalizedPath = pathname.replace(/\/+$/, "") || "/";

    const isPublic = PUBLIC_PREFIXES.some((prefix) => {
      if (prefix === "/") return normalizedPath === "/";
      return normalizedPath === prefix || normalizedPath.startsWith(`${prefix}/`);
    });

    const hasToken = document.cookie.split("; ").some((row) => row.startsWith("repsi_session="));

    if (!isPublic && !hasToken) {
      router.replace("/superadmin/enter");
    } else {
      setAuthorized(true);
    }
  }, [pathname, router]);

  const normalizedPath = pathname ? (pathname.replace(/\/+$/, "") || "/") : "/";
  const isPublic = PUBLIC_PREFIXES.some((prefix) => {
    if (prefix === "/") return normalizedPath === "/";
    return normalizedPath === prefix || normalizedPath.startsWith(`${prefix}/`);
  });

  // Show signature R loading screen while verifying auth on protected routes
  if (!isPublic && authorized === null) {
    return <RepsiBrandLoader showText={false} fullScreen={true} />;
  }

  return <>{children}</>;
}
