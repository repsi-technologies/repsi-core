"use client";

import { useEffect, useState } from "react";
import { useRouter, usePathname } from "next/navigation";
import { RepsiBrandLoader } from "@/components/ui/repsi-brand-loader";

/**
 * Only the control center needs a signed-in session on this site. Everything else is public, gym owners'
 * own pages (/{gym}) included, so new public pages need no entry here. The API checks the role itself.
 */
function needsSession(pathname: string | null): boolean {
  const path = (pathname ?? "").replace(/\/+$/, "");
  return (path === "/superadmin" || path.startsWith("/superadmin/")) && path !== "/superadmin/enter";
}

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const router = useRouter();
  const guarded = needsSession(usePathname());
  const [authorized, setAuthorized] = useState(false);

  useEffect(() => {
    if (!guarded) return;
    if (document.cookie.split("; ").some((row) => row.startsWith("repsi_session="))) setAuthorized(true);
    else router.replace("/superadmin/enter");
  }, [guarded, router]);

  // The brand loader stands in while the session is checked.
  if (guarded && !authorized) return <RepsiBrandLoader showText={false} fullScreen={true} />;
  return <>{children}</>;
}
