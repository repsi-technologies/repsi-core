"use client";

import { useEffect, useState } from "react";
import { usePathname, useRouter } from "next/navigation";
import { RepsiBrandLoader } from "@/components/ui/repsi-brand-loader";
import { authApi } from "@/lib/auth-client";
import { getAuthUser, hasAuthSession } from "@/lib/auth";

export function IndependentAuthGuard({ children }: { children: React.ReactNode }) {
  const router = useRouter();
  const pathname = usePathname();
  const [authorized, setAuthorized] = useState(false);

  useEffect(() => {
    let active = true;
    const redirectToAccountHome = (workspaceSlug: string, role: string) => {
      const route = role === "USER" || role === "MEMBER" ? "member/dashboard" : "dashboard";
      router.replace(`/${workspaceSlug}/${route}`);
    };

    async function authorize() {
      if (!hasAuthSession()) {
        router.replace(`/login?redirect=${encodeURIComponent(pathname)}`);
        return;
      }

      const cached = getAuthUser();
      if (!cached) {
        router.replace(`/login?redirect=${encodeURIComponent(pathname)}`);
        return;
      }
      if (cached.workspaceSlug) {
        redirectToAccountHome(cached.workspaceSlug, cached.role);
        return;
      }
      if (cached.fitnessMode === "independent") {
        if (active) setAuthorized(true);
        return;
      }

      try {
        const user = await authApi.me();
        if (!active) return;
        if (user.workspace_slug) {
          redirectToAccountHome(user.workspace_slug, user.role || "USER");
          return;
        }
        if (user.fitness_mode === "independent") {
          localStorage.setItem("repsi_user", JSON.stringify({ ...cached, fitnessMode: user.fitness_mode }));
          setAuthorized(true);
          return;
        }
        router.replace("/onboarding");
      } catch {
        if (active) router.replace(`/login?redirect=${encodeURIComponent(pathname)}`);
      }
    }

    void authorize();
    return () => {
      active = false;
    };
  }, [pathname, router]);

  if (!authorized) return <RepsiBrandLoader showText={false} fullScreen />;
  return <>{children}</>;
}
