"use client";

import { useEffect } from "react";
import { usePathname } from "next/navigation";
import { useTranslation } from "@/lib/i18n";

// Dedicated mapping of static route titles
const STATIC_TITLES: Record<string, string> = {
  "/": "Repsi",
  "/pricing": "Pricing",
  "/features": "Features",
  "/about": "About",
  "/contact": "Contact",
  "/download": "Download App",
  "/downloads": "Download App",
  "/login": "Sign In",
  "/signup": "Create Account",
  "/forgot-password": "Forgot Password",
  "/reset-password": "Reset Password",
  "/onboarding": "Onboarding",
  "/onboarding/wizard": "Gym Onboarding",
  "/changelog": "Changelog",
  "/careers": "Careers",
  "/privacy": "Privacy Policy",
  "/delete-account": "Delete your account",
  "/terms": "Terms of Service",
  "/help": "Help Center",
  "/docs": "Documentation",
  "/blog": "Blog",
  "/dashboard": "Dashboard",
};

// Workspace sub-feature display names
const FEATURE_TITLES: Record<string, string> = {
  dashboard: "Dashboard",
  members: "Members",
  memberships: "Memberships",
  attendance: "Attendance",
  trainers: "Trainers",
  classes: "Classes",
  events: "Events",
  tablets: "Check-in tablets",
  workouts: "Workouts",
  nutrition: "Nutrition & Diets",
  payments: "Payments",
  expenses: "Expenses",
  reports: "Reports",
  analytics: "Analytics",
  insights: "AI Insights",
  broadcasts: "Broadcasts",
  notifications: "Notifications",
  activity: "Activity",
  settings: "Settings",
  website: "Website Builder",
  machines: "Equipment & Machines",
  crm: "Leads & CRM",
  chat: "Team Chat",
  member: "Member Portal",
  trainer: "Trainer Portal",
};

export function DynamicPageTitle() {
  const { t } = useTranslation();
  const pathname = usePathname();

  useEffect(() => {
    if (!pathname) return;

    if (pathname === "/") {
      document.title = "Repsi";
      return;
    }

    if (STATIC_TITLES[pathname]) {
      document.title = t("layout.value_repsi", undefined, { value: STATIC_TITLES[pathname] });
      return;
    }

    const segments = pathname.split("/").filter(Boolean);
    if (segments.length === 0) {
      document.title = "Repsi";
      return;
    }

    // SuperAdmin routes: /superadmin/...
    if (segments[0] === "superadmin") {
      const sub = segments[1] ? segments[1].charAt(0).toUpperCase() + segments[1].slice(1) : t("layout.overview");
      document.title = t("layout.sub_superadmin_repsi", undefined, { sub });
      return;
    }

    // Workspace routes: /[workspace]/[feature]
    const subRoute = segments[1] || "dashboard";
    const titleName = FEATURE_TITLES[subRoute] || (subRoute.charAt(0).toUpperCase() + subRoute.slice(1).replace(/-/g, " "));

    document.title = t("layout.titlename_repsi", undefined, { titleName });
  }, [pathname]);

  return null;
}
