"use client";

import React, { useState, useEffect } from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import {
  LayoutDashboard,
  Building2,
  Users,
  Dumbbell,
  CreditCard,
  Banknote,
  HelpCircle,
  Bell,
  FileText,
  Activity,
  Settings,
  LogOut,
  Search,
  ChevronRight,
  ShieldCheck,
  X,
  BrainCircuit,
  Mail,
  BarChart3,
  Store,
  Handshake,
  ToggleRight,
  UserCog,
  Menu,
  PanelLeftClose,
  PanelLeftOpen,
  Inbox,
  Newspaper,
  PhoneCall,
  UserRound,
  Wallet,
} from "lucide-react";
import { logoutSession, getAuthUser, clearAuthCookie } from "@/lib/auth";
import { repsiApi } from "@/lib/api";
import { sa, type AdminMe } from "@/lib/superadmin-api";
import { AdminProvider, ToastProvider } from "@/components/superadmin/kit";
import { ThemeToggle } from "@/components/ui/theme-toggle";

type NavItem = {
  name: string; href: string; icon: React.ComponentType<{ className?: string }>; perm?: string;
  /** Other words people search for. */ words?: string;
  /** Tasks (from /superadmin/control/tasks) whose count shows beside the item. */ tasks?: string[];
};

/** The control-center sections by what they are for. An item shows only when the signed-in admin holds its permission. */
const NAV: { title: string; items: NavItem[] }[] = [
  { title: "", items: [{ name: "Home", href: "/superadmin/overview", icon: LayoutDashboard, perm: "overview.read", words: "overview dashboard tasks" }] },
  { title: "Customers", items: [
    { name: "Gyms", href: "/superadmin/gyms", icon: Building2, perm: "gyms.read", tasks: ["gym_approvals"], words: "businesses studios approvals workspaces" },
    { name: "Gyms to call", href: "/superadmin/gyms-to-call", icon: PhoneCall, perm: "gyms.read", words: "at risk churn inactive trial ending" },
    { name: "Users", href: "/superadmin/users", icon: Users, perm: "users.read", words: "accounts people owners" },
    { name: "Members", href: "/superadmin/members", icon: UserRound, perm: "gyms.read" },
    { name: "Trainers", href: "/superadmin/trainers", icon: Dumbbell, perm: "gyms.read", words: "coaches" },
    { name: "Support", href: "/superadmin/support", icon: HelpCircle, perm: "support.read", tasks: ["tickets"], words: "tickets help" },
  ] },
  { title: "Money", items: [
    { name: "Subscriptions", href: "/superadmin/subscriptions", icon: CreditCard, perm: "billing.read", tasks: ["expirations", "trial_endings"], words: "plans trials renewals" },
    { name: "Payments", href: "/superadmin/payments", icon: Banknote, perm: "billing.read", tasks: ["failed_payments"], words: "refunds coupons revenue" },
  ] },
  { title: "Website and marketing", items: [
    { name: "Blog", href: "/superadmin/blog", icon: Newspaper, perm: "content.read", words: "posts articles content write publish" },
    { name: "Website inbox", href: "/superadmin/inbox", icon: Inbox, perm: "support.read", tasks: ["site_messages"], words: "partners careers jobs applications forms" },
    { name: "Shop", href: "/superadmin/shop", icon: Store, perm: "shop.read", tasks: ["product_approvals"], words: "products nutrabay amazon" },
    { name: "Affiliates", href: "/superadmin/affiliates", icon: Handshake, perm: "shop.read", words: "commission partners" },
    { name: "Email", href: "/superadmin/email", icon: Mail, perm: "comms.read", words: "campaigns templates" },
    { name: "Notifications", href: "/superadmin/notifications", icon: Bell, perm: "comms.read", words: "push announcement broadcast" },
  ] },
  { title: "Numbers", items: [
    { name: "Analytics", href: "/superadmin/analytics", icon: BarChart3, perm: "analytics.read", words: "reports export charts" },
    { name: "Costs and traffic", href: "/superadmin/costs", icon: Wallet, perm: "analytics.read", tasks: ["wallet_low", "ai_budget", "codes_failing"], words: "gemini spend fast2sms whatsapp otp messages visits clicks visitors profit money" },
    { name: "AI usage", href: "/superadmin/ai", icon: BrainCircuit, perm: "analytics.read" },
  ] },
  { title: "System", items: [
    { name: "Admins", href: "/superadmin/admins", icon: UserCog, perm: "admins.manage", words: "super admins team permissions 2fa" },
    { name: "Features", href: "/superadmin/features", icon: ToggleRight, perm: "features.manage", words: "flags rollout" },
    { name: "Audit log", href: "/superadmin/audit-logs", icon: FileText, perm: "audit.read", words: "history security" },
    { name: "System health", href: "/superadmin/health", icon: Activity, perm: "health.read", words: "status jobs database" },
    { name: "Settings", href: "/superadmin/settings", icon: Settings, perm: "settings.read", words: "maintenance notice branding" },
  ] },
];

/** Things to do straight from Ctrl+K. */
const ACTIONS: NavItem[] = [
  { name: "Write a blog post", href: "/superadmin/blog/new", icon: Newspaper, perm: "content.write", words: "new article publish" },
  { name: "Put a notice on repsi.app", href: "/superadmin/settings", icon: Settings, perm: "settings.write", words: "announcement banner" },
  { name: "Review gym registrations", href: "/superadmin/gyms/approvals", icon: Building2, perm: "gyms.write", words: "approve reject" },
  { name: "Add shop products", href: "/superadmin/shop", icon: Store, perm: "shop.write", words: "nutrabay amazon many" },
];
type Task = { key: string; count: number };

export function SuperAdminShell({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const router = useRouter();
  const [currentUser, setCurrentUser] = useState<any>(null);
  const [me, setMe] = useState<AdminMe | null>(null);
  const [meError, setMeError] = useState<string | null>(null);
  const [collapsed, setCollapsed] = useState(false);
  const [drawer, setDrawer] = useState(false);

  // Omnibox Search Modal
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState("");
  const [searchResults, setSearchResults] = useState<any[]>([]);
  const [searchLoading, setSearchLoading] = useState(false);

  useEffect(() => {
    // Super admins sign in to the app, which opens the control center with a one-time code.
    const signIn = () => router.replace("/superadmin/enter");
    const u = getAuthUser();
    if (!u || u.role !== "SUPER_ADMIN") {
      signIn();
      return;
    }
    // A session the server no longer accepts (and that could not be refreshed): sign in again.
    const onExpired = () => {
      clearAuthCookie();
      localStorage.removeItem("repsi_auth_token");
      localStorage.removeItem("repsi_refresh_token");
      localStorage.removeItem("repsi_user");
      signIn();
    };
    window.addEventListener("repsi:auth_expired", onExpired);
    setCurrentUser(u);
    setCollapsed(localStorage.getItem("repsi_sa_collapsed") === "1");
    sa.get<AdminMe>("/superadmin/admins/me")
      .then(setMe)
      .catch((e) => setMeError(e instanceof Error ? e.message : "Could not load your permissions"));
    return () => window.removeEventListener("repsi:auth_expired", onExpired);
  }, [router]);

  useEffect(() => setDrawer(false), [pathname]);

  const toggleCollapsed = () => {
    setCollapsed((c) => {
      localStorage.setItem("repsi_sa_collapsed", c ? "0" : "1");
      return !c;
    });
  };
  const can = (perm?: string) => !perm || !me || me.is_root || me.permissions.includes(perm);
  const groups = NAV.map((g) => ({ ...g, items: g.items.filter((i) => can(i.perm)) })).filter((g) => g.items.length);
  const isActive = (href: string) => pathname === href || pathname.startsWith(href + "/");

  // How much is waiting, beside each menu item. Read again on each page change, so it drops as work gets done.
  const [waiting, setWaiting] = useState<Record<string, number>>({});
  useEffect(() => {
    if (!me || !(me.is_root || me.permissions.includes("overview.read"))) return;
    let gone = false;
    sa.get<{ tasks: Task[] }>("/superadmin/control/tasks")
      .then((d) => { if (!gone) setWaiting(Object.fromEntries(d.tasks.map((t) => [t.key, t.count]))); })
      .catch(() => {}); // the numbers are extra; the menu works without them
    return () => { gone = true; };
  }, [me, pathname]);
  const waits = (item: NavItem) => (item.tasks ?? []).reduce((n, k) => n + (waiting[k] ?? 0), 0);

  // Ctrl+K finds pages and actions too, not only gyms and people.
  const typed = searchQuery.trim().toLowerCase();
  const jumps = [...ACTIONS, ...NAV.flatMap((g) => g.items)]
    .filter((i) => can(i.perm) && typed.split(/\s+/).every((w) => `${i.name} ${i.words ?? ""}`.toLowerCase().includes(w)))
    .slice(0, typed ? 6 : 8);
  const jump = (href: string) => { setSearchOpen(false); setSearchQuery(""); router.push(href); };

  // Keyboard shortcut Ctrl+K / Cmd+K
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key === "k") {
        e.preventDefault();
        setSearchOpen((prev) => !prev);
      }
      if (e.key === "Escape") {
        setSearchOpen(false);
      }
    };
    window.addEventListener("keydown", handleKeyDown);
    return () => window.removeEventListener("keydown", handleKeyDown);
  }, []);

  useEffect(() => {
    if (!searchQuery || searchQuery.trim().length < 2) {
      setSearchResults([]);
      return;
    }
    const timer = setTimeout(async () => {
      setSearchLoading(true);
      try {
        const res = await repsiApi.superAdminSearch(searchQuery.trim());
        setSearchResults(res || []);
      } catch {
        setSearchResults([]);
      } finally {
        setSearchLoading(false);
      }
    }, 250);
    return () => clearTimeout(timer);
  }, [searchQuery]);

  const handleLogout = () => {
    logoutSession();
  };

  return (
    <div className="flex h-screen bg-[var(--surface)] text-[var(--text)] font-sans antialiased overflow-hidden">
      {/* ── Sidebar (desktop) and drawer (mobile) ──────────────────────── */}
      {drawer && <div className="fixed inset-0 z-40 bg-black/50 md:hidden" onClick={() => setDrawer(false)} aria-hidden />}
      <aside
        aria-label="Super admin navigation"
        className={`border-r border-[var(--border)] bg-[var(--surface)] flex-col shrink-0 select-none z-50 transition-all duration-200 md:flex ${
          drawer ? "fixed inset-y-0 left-0 flex w-72" : "hidden"
        } ${collapsed ? "md:w-[68px]" : "md:w-64"} md:static`}
      >
        <div className="h-16 flex items-center justify-between px-4 border-b border-[var(--border)]">
          <div className="flex items-center gap-2.5 min-w-0">
            <div className="h-8 w-8 shrink-0 rounded-xl bg-[var(--primary-soft)] text-[var(--primary-dark)] flex items-center justify-center border border-[var(--border)]">
              <ShieldCheck className="h-5 w-5" />
            </div>
            {(!collapsed || drawer) && (
              <div className="min-w-0">
                <span className="font-bold text-xs text-[var(--text)] block truncate">REPSI Control Center</span>
                <span className="text-xs text-[var(--primary-dark)] font-bold">
                  {me?.is_root ? "Root admin" : "Super Admin"}
                </span>
              </div>
            )}
          </div>
          <button onClick={toggleCollapsed} className="hidden md:block p-1.5 rounded-lg text-[var(--text-muted)] hover:bg-[var(--surface-secondary)]" aria-label={collapsed ? "Expand sidebar" : "Collapse sidebar"}>
            {collapsed ? <PanelLeftOpen className="h-4 w-4" /> : <PanelLeftClose className="h-4 w-4" />}
          </button>
        </div>

        <nav className="flex-1 overflow-y-auto p-3 space-y-1 text-sm">
          {!me && !meError && <div className="space-y-2 px-1" aria-busy>{Array.from({ length: 8 }).map((_, i) => <div key={i} className="h-9 rounded-xl bg-[var(--surface-secondary)] animate-pulse" />)}</div>}
          {meError && <p className="px-2 text-xs text-[var(--error)]" role="alert">{meError}</p>}
          {(me || meError) &&
            groups.map((g, n) => (
              <div key={g.title || "home"} role="group" aria-label={g.title || "Home"} className={n ? "pt-3" : ""}>
                {g.title && (collapsed && !drawer ? <div className="mx-3 mb-2 border-t border-[var(--border)]" /> : <p className="px-3.5 pb-1 text-xs font-medium text-[var(--text-muted)]">{g.title}</p>)}
                {g.items.map((item) => (
                  <NavLink key={item.href} item={item} active={isActive(item.href)} collapsed={collapsed && !drawer} count={waits(item)} />
                ))}
              </div>
            ))}
        </nav>

        <div className="p-3 border-t border-[var(--border)] flex items-center justify-between gap-2">
          <div className="flex items-center gap-2.5 min-w-0">
            <div className="h-8 w-8 shrink-0 rounded-xl bg-[var(--primary-soft)] text-[var(--primary-dark)] flex items-center justify-center font-bold text-xs">
              {currentUser?.name ? currentUser.name[0].toUpperCase() : "A"}
            </div>
            {(!collapsed || drawer) && (
              <div className="overflow-hidden">
                <p className="font-bold text-xs text-[var(--text)] truncate">{currentUser?.name || "Super Admin"}</p>
                <p className="text-xs text-[var(--text-muted)] truncate">{currentUser?.email}</p>
              </div>
            )}
          </div>
          {(!collapsed || drawer) && (
            <button
              onClick={handleLogout}
              className="p-2 rounded-xl text-[var(--text-muted)] hover:text-[var(--error)] hover:bg-[var(--error-soft)] transition-colors"
              aria-label="Sign out of Super Admin"
              title="Sign out of Super Admin"
            >
              <LogOut className="h-4 w-4" />
            </button>
          )}
        </div>
      </aside>

      {/* ── Main Area ────────────────────────────────────────────────────── */}
      <div className="flex-1 flex flex-col min-w-0 overflow-hidden bg-[var(--surface)]">
        <header className="h-14 shrink-0 border-b border-[var(--border)] flex items-center justify-between px-4 gap-2">
          <button className="md:hidden p-2 rounded-lg hover:bg-[var(--surface-secondary)]" onClick={() => setDrawer(true)} aria-label="Open navigation">
            <Menu className="h-5 w-5" />
          </button>
          <button onClick={() => setSearchOpen(true)} title="Search or jump to a page (Ctrl+K)"
            className="flex w-full max-w-md items-center gap-2 rounded-xl border border-[var(--border)] px-3 py-2 text-left text-xs text-[var(--text-muted)] transition-colors hover:border-[var(--border-strong)] hover:text-[var(--text)]">
            <Search className="h-3.5 w-3.5 shrink-0" />
            <span className="flex-1 truncate">Search or jump to a page</span>
            <kbd className="hidden rounded border border-[var(--border-strong)] bg-[var(--surface-secondary)] px-1.5 py-0.5 font-mono text-xs md:block">Ctrl K</kbd>
          </button>
          <div className="flex items-center gap-2 ml-auto">
            {collapsed && <button onClick={handleLogout} className="hidden md:block p-2 rounded-lg text-[var(--text-muted)] hover:text-[var(--error)]" aria-label="Sign out"><LogOut className="h-4 w-4" /></button>}
            <ThemeToggle />
          </div>
        </header>
        <main className="flex-1 overflow-y-auto p-4 sm:p-6 lg:p-8 pb-20 md:pb-8">
          <AdminProvider me={me}>
            <ToastProvider>{children}</ToastProvider>
          </AdminProvider>
        </main>
      </div>

      {/* ── Global Omnibox Search Modal (⌘K) ──────────────────────────────── */}
      {searchOpen && (
        <div className="fixed inset-0 z-50 bg-black/70 backdrop-blur-sm flex items-start justify-center pt-20 p-4 animate-in fade-in duration-150">
          <div className="w-full max-w-2xl bg-[var(--surface)] border border-[var(--border)] rounded-2xl shadow-2xl overflow-hidden flex flex-col">
            <div className="p-4 border-b border-[var(--border)] flex items-center gap-3">
              <Search className="h-5 w-5 text-[var(--text)] shrink-0" />
              <input
                autoFocus
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Find a gym, person or page, or type what you want to do"
                aria-label="Search"
                onKeyDown={(e) => { if (e.key === "Enter" && typed && jumps[0]) jump(jumps[0].href); }}
                className="w-full bg-transparent text-sm text-[var(--text)] placeholder-[var(--text-muted)] focus:outline-none"
              />
              <button
                onClick={() => setSearchOpen(false)}
                aria-label="Close search"
                className="p-1 rounded-lg text-[var(--text-muted)] hover:text-[var(--text)]"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            {jumps.length > 0 && (
              <ul aria-label="Pages and actions" className="border-b border-[var(--border)] p-2">
                {jumps.map((i, n) => (
                  <li key={i.name}>
                    <button onClick={() => jump(i.href)} className={`flex min-h-10 w-full items-center gap-3 rounded-lg px-3 text-left text-sm hover:bg-[var(--surface-secondary)] ${typed && n === 0 ? "bg-[var(--surface-secondary)]" : ""}`}>
                      <i.icon className="h-4 w-4 text-[var(--text-muted)]" /> {i.name}
                      {typed && n === 0 && <kbd className="ml-auto text-xs text-[var(--text-muted)]">Enter</kbd>}
                    </button>
                  </li>
                ))}
              </ul>
            )}
            <div className="max-h-96 overflow-y-auto p-2 divide-y divide-[var(--border)] text-xs">
              {searchLoading ? (
                <div className="p-8 text-center text-[var(--text-muted)]">Searching gyms and people…</div>
              ) : searchResults.length > 0 ? (
                searchResults.map((item) => (
                  <div
                    key={`${item.category}-${item.id}`}
                    onClick={() => {
                      setSearchOpen(false);
                      if (item.category === "gym") router.push(`/superadmin/gyms?q=${item.workspace_slug || item.title}`);
                      else if (item.category === "member") router.push(`/superadmin/members?q=${item.title}`);
                      else if (item.category === "trainer") router.push(`/superadmin/trainers?q=${item.title}`);
                      else router.push(`/superadmin/gyms`);
                    }}
                    className="p-3 hover:bg-[var(--surface-secondary)] rounded-xl cursor-pointer flex items-center justify-between group transition-colors"
                  >
                    <div className="flex items-center gap-3">
                      <div className="h-8 w-8 rounded-lg bg-[var(--surface-secondary)] text-[var(--text)] flex items-center justify-center font-bold">
                        {item.category === "gym" ? (
                          <Building2 className="h-4 w-4 text-[var(--success-foreground)]" />
                        ) : item.category === "trainer" ? (
                          <Dumbbell className="h-4 w-4 text-[var(--text)]" />
                        ) : (
                          <Users className="h-4 w-4 text-[var(--text)]" />
                        )}
                      </div>
                      <div>
                        <p className="font-bold text-[var(--text)] text-xs">{item.title}</p>
                        <p className="text-xs text-[var(--text-muted)]">{item.subtitle}</p>
                      </div>
                    </div>
                    <div className="flex items-center gap-2">
                      <span className="px-2 py-0.5 rounded text-xs font-bold bg-[var(--surface-secondary)] text-[var(--text)] border border-[var(--border-strong)]">
                        {item.badge}
                      </span>
                      <ChevronRight className="h-4 w-4 text-[var(--text-disabled)] group-hover:text-[var(--text)] transition-colors" />
                    </div>
                  </div>
                ))
              ) : searchQuery.trim().length >= 2 ? (
                <div className="p-8 text-center text-[var(--text-muted)]">No gyms or people match.</div>
              ) : (
                <div className="p-8 text-center text-[var(--text-muted)]">
                  Type a name to find a gym, member or trainer.
                </div>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

function NavLink({ item, active, collapsed, count }: { item: NavItem; active: boolean; collapsed: boolean; count: number }) {
  return (
    <Link
      href={item.href}
      title={collapsed ? item.name : undefined}
      aria-current={active ? "page" : undefined}
      className={`flex items-center gap-3 px-3.5 py-2.5 rounded-xl font-medium transition-all ${
        active
          ? "bg-[var(--primary)] text-[var(--primary-foreground)] font-semibold shadow-sm"
          : "text-[var(--text-muted)] hover:bg-[var(--surface-secondary)] hover:text-[var(--text)]"
      } ${collapsed ? "justify-center px-0" : ""}`}
    >
      <item.icon className="h-4 w-4 shrink-0" />
      {!collapsed && <span className="truncate">{item.name}</span>}
      {!collapsed && count > 0 && (
        <span aria-label={`${count} waiting`} className={`ml-auto rounded-md px-1.5 py-0.5 text-xs font-semibold tabular-nums ${active ? "bg-black/15" : "bg-[var(--primary-soft)] text-[var(--primary-dark)]"}`}>{count > 99 ? "99+" : count}</span>
      )}
    </Link>
  );
}
