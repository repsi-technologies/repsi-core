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
  MoreHorizontal,
} from "lucide-react";
import { logoutSession, getAuthUser, clearAuthCookie } from "@/lib/auth";
import { repsiApi } from "@/lib/api";
import { sa, type AdminMe } from "@/lib/superadmin-api";
import { AdminProvider, ToastProvider } from "@/components/superadmin/kit";
import { ThemeToggle } from "@/components/ui/theme-toggle";

type NavItem = { name: string; href: string; icon: React.ComponentType<{ className?: string }>; perm?: string };

/** The control-center sections. An item shows only when the signed-in admin holds its permission. */
const sidebarNavItems: NavItem[] = [
  { name: "Overview", href: "/superadmin/overview", icon: LayoutDashboard, perm: "overview.read" },
  { name: "Users", href: "/superadmin/users", icon: Users, perm: "users.read" },
  { name: "Gyms", href: "/superadmin/gyms", icon: Building2, perm: "gyms.read" },
  { name: "Super Admins", href: "/superadmin/admins", icon: UserCog, perm: "admins.manage" },
  { name: "Subscriptions", href: "/superadmin/subscriptions", icon: CreditCard, perm: "billing.read" },
  { name: "Payments", href: "/superadmin/payments", icon: Banknote, perm: "billing.read" },
  { name: "REPSI Shop", href: "/superadmin/shop", icon: Store, perm: "shop.read" },
  { name: "Affiliates", href: "/superadmin/affiliates", icon: Handshake, perm: "shop.read" },
  { name: "Email Center", href: "/superadmin/email", icon: Mail, perm: "comms.read" },
  { name: "Notifications", href: "/superadmin/notifications", icon: Bell, perm: "comms.read" },
  { name: "Analytics", href: "/superadmin/analytics", icon: BarChart3, perm: "analytics.read" },
  { name: "Support Center", href: "/superadmin/support", icon: HelpCircle, perm: "support.read" },
  { name: "Audit Logs", href: "/superadmin/audit-logs", icon: FileText, perm: "audit.read" },
  { name: "System Health", href: "/superadmin/health", icon: Activity, perm: "health.read" },
  { name: "Feature Management", href: "/superadmin/features", icon: ToggleRight, perm: "features.manage" },
  { name: "Settings", href: "/superadmin/settings", icon: Settings, perm: "settings.read" },
];

/** Existing sections that predate the control center; kept reachable so nothing is lost. */
const moreNavItems: NavItem[] = [
  { name: "Members", href: "/superadmin/members", icon: Users, perm: "gyms.read" },
  { name: "Trainers", href: "/superadmin/trainers", icon: Dumbbell, perm: "gyms.read" },
  { name: "Content & Growth", href: "/superadmin/content-growth", icon: BrainCircuit, perm: "shop.read" },
  { name: "AI Usage", href: "/superadmin/ai", icon: BrainCircuit, perm: "analytics.read" },
];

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
    // Sign in on the web and come back here. A bare /login would hand the visitor to the app
    // (my.repsi.app), which links straight back to this page, so the admin could never get in.
    const signIn = () =>
      router.replace(`/login?redirect=${encodeURIComponent(window.location.pathname + window.location.search)}`);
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
  const visible = sidebarNavItems.filter((i) => can(i.perm));
  const visibleMore = moreNavItems.filter((i) => can(i.perm));
  const isActive = (href: string) => pathname === href || pathname.startsWith(href + "/");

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
                <span className="font-bold text-xs tracking-tight text-[var(--text)] block truncate">REPSI Control Center</span>
                <span className="text-[10px] text-[var(--primary-dark)] font-bold tracking-wider uppercase">
                  {me?.is_root ? "Root admin" : "Super Admin"}
                </span>
              </div>
            )}
          </div>
          <button onClick={toggleCollapsed} className="hidden md:block p-1.5 rounded-lg text-[var(--text-muted)] hover:bg-[var(--surface-secondary)]" aria-label={collapsed ? "Expand sidebar" : "Collapse sidebar"}>
            {collapsed ? <PanelLeftOpen className="h-4 w-4" /> : <PanelLeftClose className="h-4 w-4" />}
          </button>
        </div>

        <div className="p-3 border-b border-[var(--border)]">
          <button
            onClick={() => setSearchOpen(true)}
            title="Search platform (Ctrl+K)"
            className="w-full flex items-center justify-between px-3 py-2 rounded-xl bg-[var(--surface)] border border-[var(--border)] text-[var(--text-muted)] hover:text-[var(--text)] hover:border-[var(--border-strong)] text-xs transition-all"
          >
            <div className="flex items-center gap-2">
              <Search className="h-3.5 w-3.5" />
              {(!collapsed || drawer) && <span>Search platform...</span>}
            </div>
            {(!collapsed || drawer) && (
              <kbd className="px-1.5 py-0.5 rounded bg-[var(--surface-secondary)] text-[10px] font-mono border border-[var(--border-strong)]">⌘K</kbd>
            )}
          </button>
        </div>

        <nav className="flex-1 overflow-y-auto p-3 space-y-1 text-xs">
          {!me && !meError && <div className="space-y-2 px-1" aria-busy>{Array.from({ length: 8 }).map((_, i) => <div key={i} className="h-9 rounded-xl bg-[var(--surface-secondary)] animate-pulse" />)}</div>}
          {meError && <p className="px-2 text-[11px] text-[var(--error)]" role="alert">{meError}</p>}
          {(me || meError) &&
            visible.map((item) => (
              <NavLink key={item.href} item={item} active={isActive(item.href)} collapsed={collapsed && !drawer} />
            ))}
          {visibleMore.length > 0 && (
            <>
              <div className="pt-3 pb-1 px-3.5 text-[10px] uppercase tracking-wider text-[var(--text-muted)]">
                {collapsed && !drawer ? <MoreHorizontal className="h-3 w-3" /> : "More"}
              </div>
              {visibleMore.map((item) => (
                <NavLink key={item.href} item={item} active={isActive(item.href)} collapsed={collapsed && !drawer} />
              ))}
            </>
          )}
        </nav>

        <div className="p-3 border-t border-[var(--border)] flex items-center justify-between gap-2">
          <div className="flex items-center gap-2.5 min-w-0">
            <div className="h-8 w-8 shrink-0 rounded-xl bg-[var(--primary-soft)] text-[var(--primary-dark)] flex items-center justify-center font-bold text-xs">
              {currentUser?.name ? currentUser.name[0].toUpperCase() : "A"}
            </div>
            {(!collapsed || drawer) && (
              <div className="overflow-hidden">
                <p className="font-bold text-xs text-[var(--text)] truncate">{currentUser?.name || "Super Admin"}</p>
                <p className="text-[10px] text-[var(--text-muted)] truncate">{currentUser?.email}</p>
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
          <button onClick={() => setSearchOpen(true)} className="hidden md:flex items-center gap-2 text-xs text-[var(--text-muted)] hover:text-[var(--text)]">
            <Search className="h-3.5 w-3.5" /> Search gyms, users, trainers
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
              <Search className="h-5 w-5 text-purple-600 dark:text-purple-400 shrink-0" />
              <input
                autoFocus
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search gyms, members, trainers, owners across all tenants..."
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

            <div className="max-h-96 overflow-y-auto p-2 divide-y divide-[var(--border)] text-xs">
              {searchLoading ? (
                <div className="p-8 text-center text-[var(--text-muted)]">Searching global platform database...</div>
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
                          <Building2 className="h-4 w-4 text-emerald-600 dark:text-emerald-400" />
                        ) : item.category === "trainer" ? (
                          <Dumbbell className="h-4 w-4 text-purple-600 dark:text-purple-400" />
                        ) : (
                          <Users className="h-4 w-4 text-blue-600 dark:text-blue-400" />
                        )}
                      </div>
                      <div>
                        <p className="font-bold text-[var(--text)] text-xs">{item.title}</p>
                        <p className="text-[11px] text-[var(--text-muted)]">{item.subtitle}</p>
                      </div>
                    </div>
                    <div className="flex items-center gap-2">
                      <span className="px-2 py-0.5 rounded text-[10px] font-bold bg-[var(--surface-secondary)] text-[var(--text)] border border-[var(--border-strong)]">
                        {item.badge}
                      </span>
                      <ChevronRight className="h-4 w-4 text-[var(--text-disabled)] group-hover:text-[var(--text)] transition-colors" />
                    </div>
                  </div>
                ))
              ) : searchQuery.trim().length >= 2 ? (
                <div className="p-8 text-center text-[var(--text-muted)]">No matching records found across tenants.</div>
              ) : (
                <div className="p-8 text-center text-[var(--text-muted)]">
                  Type at least 2 characters to search across all gym tenants and global rosters.
                </div>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

function NavLink({ item, active, collapsed }: { item: NavItem; active: boolean; collapsed: boolean }) {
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
    </Link>
  );
}
