import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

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

  // One app for signed-in users: the Flutter app at my.repsi.app. Log in / sign up on the
  // marketing site hand over to it. `?web=1` keeps the classic web dashboard reachable for
  // screens that haven't moved to the app yet (see docs/FLUTTER_WEB_MIGRATION.md).
  const appUrl = process.env.NEXT_PUBLIC_REPSI_APP_URL || "https://my.repsi.app";
  const handoff: Record<string, string> = { "/login": "/auth/login", "/signup": "/auth/signup" };
  // `redirect=` means the visitor came from inside the web dashboard (expired session, invite,
  // pay link): keep them on web so they land back where they were.
  const staysOnWeb =
    request.nextUrl.searchParams.get("web") === "1" || request.nextUrl.searchParams.has("redirect");
  if (handoff[pathname] && !staysOnWeb) {
    const target = new URL(handoff[pathname], appUrl);
    // Carry referral / plan hints, but never an arbitrary redirect target.
    for (const key of ["plan", "ref", "utm_source", "utm_medium", "utm_campaign"]) {
      const value = request.nextUrl.searchParams.get(key);
      if (value) target.searchParams.set(key, value);
    }
    return NextResponse.redirect(target, 307);
  }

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
