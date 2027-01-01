import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";
import { APP_URL } from "@/lib/app-url";

// Reserved top-level system paths that belong to Repsi platform
const RESERVED_SLUGS = new Set([
  "dashboard",
  "independent",
  "members",
  "trainers",
  "memberships",
  "settings",
  "pay",
  "api",
  "login",
  "signup",
  "onboarding",
  "superadmin",
  "pricing",
  "features",
  "solutions",
  "site",
  "tour",
  "about",
  "contact",
  "blog",
  "compare",
  "guides",
  "help",
  "how-it-works",
  "integrations",
  "partners",
  "use-cases",
  "careers",
  "changelog",
  "cities",
  "docs",
  "download",
  "downloads",
  "privacy",
  "delete-account",
  "terms",
  "gym-management-software-india",
  "verify-email",
  "reset-password",
  "unsubscribe",
  "forgot-password",
  "invite",
  "admin",
  "crm",
  "activity",
  "analytics",
  "attendance",
  // The tablet at a gym entrance.
  "kiosk",
  "chat",
  "classes",
  "expenses",
  "machines",
  "member",
  "notifications",
  "payments",
  "reports",
  "trainer",
  "workouts",
  // Public how-to guides.
  "owner",
  "user",
]);

const APP_PATHS: Record<string, string> = {
  "/login": "/auth/login",
  "/signup": "/auth/signup",
  "/forgot-password": "/auth/forgot-password",
  "/verify-email": "/auth/login",
  "/reset-password": "/auth/reset-password",
  "/invite/accept": "/invite/accept",
  "/onboarding": "/get-started",
  "/independent": "/",
  "/dashboard": "/",
};

// What an old link may carry over. Never an arbitrary redirect target.
const KEPT_PARAMS = ["token", "plan", "ref", "utm_source", "utm_medium", "utm_campaign"];

// Former control center pages whose name changed.
const ADMIN_PAGES: Record<string, string> = {
  overview: "dashboard",
  enter: "dashboard",
  workspaces: "gyms",
  "content-growth": "blog",
};

/**
 * The same page of the control center in the app, for an old /superadmin address. Older apps open
 * /superadmin/enter?to=/superadmin/gyms, and the first ones /login?redirect=/superadmin/gyms.
 */
function adminTarget(url: NextRequest["nextUrl"]): URL | null {
  const path = url.pathname.replace(/\/+$/, "");
  const asked = path === "/login" ? url.searchParams.get("redirect")
    : path === "/superadmin/enter" ? url.searchParams.get("to")
    : path + url.search;
  // Only a page of the control center, never another site.
  const ours = /^\/superadmin(?:[/?]|$)/;
  if (!ours.test(path) && !ours.test(asked ?? "")) return null;
  const [, page = "", rest = ""] = asked?.match(/^\/superadmin\/([\w-]+)((?:\/[\w-]+)*(?:\?.*)?)$/) ?? [];
  return new URL(`/admin/${ADMIN_PAGES[page] ?? (page || "dashboard")}${rest}`, APP_URL);
}

/** Where an address of the former web dashboard lives in the app, or null for a page of this site. */
function appTarget(url: NextRequest["nextUrl"]): URL | null {
  const path = url.pathname.replace(/\/+$/, "");
  const [first, second] = path.split("/").filter(Boolean);
  // /{gym}/members and the like; /{gym} alone is that gym's public page.
  const wasDashboard = first === "onboarding" || first === "independent" || (second && !RESERVED_SLUGS.has(first.toLowerCase()));
  const to = APP_PATHS[path] ?? (wasDashboard ? "/" : null);
  if (!to) return null;
  const target = new URL(to, APP_URL);
  for (const key of KEPT_PARAMS) {
    const value = url.searchParams.get(key);
    if (value) target.searchParams.set(key, value);
  }
  if (path === "/signup") {
    const mode = url.searchParams.get("mode");
    if (mode) target.searchParams.set("as", mode === "gym" ? "owner" : "individual");
  }
  return target;
}

export function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl;

  // Ignore static assets, Next internals, api, and mascot files
  if (
    pathname.startsWith("/_next") ||
    pathname.startsWith("/api") ||
    pathname.startsWith("/mascot") ||
    pathname.startsWith("/images") ||
    pathname.includes(".")
  ) {
    return NextResponse.next();
  }

  // Handle /website/{slug} alias -> rewrite to /site/{slug}
  if (pathname.startsWith("/website/")) {
    const slug = pathname.replace("/website/", "").split("/")[0];
    if (slug) {
      const url = request.nextUrl.clone();
      url.pathname = `/site/${slug}`;
      return NextResponse.rewrite(url);
    }
  }

  // The app (Flutter, my.repsi.app) is the only place people sign in and work. Old web addresses,
  // bookmarks and email links land on the same thing there.
  const target = adminTarget(request.nextUrl) ?? appTarget(request.nextUrl);
  if (target) return NextResponse.redirect(target, 307);

  // Split path into segments
  const segments = pathname.split("/").filter(Boolean);

  // If it's a single segment (e.g. /fitzone, /ironhouse, /peakfitness)
  if (segments.length === 1) {
    const slug = segments[0].toLowerCase();

    // If it's not a reserved system route, rewrite to /site/{slug}
    if (!RESERVED_SLUGS.has(slug)) {
      const url = request.nextUrl.clone();
      url.pathname = `/site/${slug}`;
      return NextResponse.rewrite(url);
    }
  }

  return NextResponse.next();
}

export const config = {
  matcher: [
    /*
     * Match all request paths except for the ones starting with:
     * - _next/static (static files)
     * - _next/image (image optimization files)
     * - favicon.ico (favicon file)
     */
    "/((?!_next/static|_next/image|favicon.ico).*)",
  ],
};
