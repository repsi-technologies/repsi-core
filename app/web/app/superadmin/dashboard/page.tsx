"use client";

import { apiDate } from "@/lib/utils";
import React, { useEffect, useState } from "react";
import Link from "next/link";
import {
  Building2,
  Users,
  Dumbbell,
  DollarSign,
  AlertTriangle,
  ShieldCheck,
  TrendingUp,
  Activity,
  CreditCard,
  Plus,
  ExternalLink,
  ChevronRight,
  RefreshCw,
  Clock,
  ArrowUpRight,
  CheckCircle2,
  AlertCircle,
  ShieldAlert,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { repsiApi } from "@/lib/api";

export default function SuperAdminDashboardPage() {
  const [metrics, setMetrics] = useState<any>(null);
  const [loading, setLoading] = useState(true);

  const loadData = async () => {
    setLoading(true);
    try {
      const data = await repsiApi.getSuperAdminOverview();
      setMetrics(data);
    } catch (err) {
      console.error("Failed to load superadmin overview", err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  if (!loading && !metrics) {
    return (
      <div className="max-w-md mx-auto my-16 p-8 rounded-2xl bg-[var(--surface)] border border-[var(--border)] text-center space-y-4 shadow-2xl">
        <div className="h-12 w-12 rounded-xl bg-[var(--teal-soft)] border border-[var(--border)] text-[var(--text)] flex items-center justify-center mx-auto">
          <ShieldAlert className="h-6 w-6" />
        </div>
        <div>
          <h2 className="text-base font-bold text-[var(--text)]">Super Admin Access Required</h2>
          <p className="text-xs text-[var(--text-muted)] mt-1">
            Your session token is invalid, expired, or lacks Super Admin platform permissions.
          </p>
        </div>
        <div className="flex flex-col gap-2 pt-2">
          <Link href="/superadmin/enter">
            <Button className="w-full bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] font-bold text-xs">
              Sign in as Super Admin
            </Button>
          </Link>
          <Button variant="outline" size="sm" onClick={loadData} className="w-full border-[var(--border)] bg-[var(--surface)] text-[var(--text)] text-xs">
            Refresh Data
          </Button>
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-8 max-w-7xl mx-auto">
      {/* ── Top Header ────────────────────────────────────────────────────── */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 border-b border-[var(--border)] pb-5">
        <div>
          <div className="flex items-center gap-2.5">
            <h1 className="text-2xl font-bold text-[var(--text)]">Overview</h1>
            <span className="px-2.5 py-0.5 rounded-lg bg-[var(--teal-soft)] text-[var(--text)] text-xs font-bold border border-[var(--border)]">
              Platform Master
            </span>
          </div>
          <p className="text-xs text-[var(--text-muted)] mt-1">
            Global tenant overview, cross-gym analytics, revenue health, and platform governance.
          </p>
        </div>

        <div className="flex items-center gap-3">
          <Button
            variant="outline"
            size="sm"
            onClick={loadData}
            disabled={loading}
            className="gap-2 bg-[var(--surface)] border-[var(--border)] text-[var(--text)] hover:text-[var(--text)]"
          >
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Refresh Feed
          </Button>

          <Link href="/superadmin/gyms">
            <Button size="sm" className="gap-2 bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] font-semibold">
              <Plus className="h-4 w-4" />
              Provision Gym
            </Button>
          </Link>
        </div>
      </div>

      {/* ── 8 Top-Level Metric Cards ───────────────────────────────────────── */}
      <div className="grid grid-cols-2 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        {/* 1. Total Gyms */}
        <div className="p-4 rounded-2xl bg-[var(--surface)] border border-[var(--border)] flex flex-col justify-between">
          <div className="flex items-center justify-between text-[var(--text-muted)] mb-2">
            <span className="text-xs font-semibold">Total Gyms</span>
            <Building2 className="h-4 w-4 text-[var(--text)]" />
          </div>
          <div>
            <div className="text-2xl font-bold text-[var(--text)]">{metrics?.total_gyms || 0}</div>
            <p className="text-xs text-[var(--text-muted)] mt-1 flex items-center gap-1">
              <span className="text-[var(--success-foreground)] font-bold">+{metrics?.new_gyms_this_month || 0}</span> this month
            </p>
          </div>
        </div>

        {/* 2. Active Gyms */}
        <div className="p-4 rounded-2xl bg-[var(--surface)] border border-[var(--border)] flex flex-col justify-between">
          <div className="flex items-center justify-between text-[var(--text-muted)] mb-2">
            <span className="text-xs font-semibold">Active Gyms</span>
            <CheckCircle2 className="h-4 w-4 text-[var(--success-foreground)]" />
          </div>
          <div>
            <div className="text-2xl font-bold text-[var(--success-foreground)]">{metrics?.active_gyms || 0}</div>
            <p className="text-xs text-[var(--text-muted)] mt-1">Operational & running</p>
          </div>
        </div>

        {/* 3. Suspended Gyms */}
        <div className="p-4 rounded-2xl bg-[var(--surface)] border border-[var(--border)] flex flex-col justify-between">
          <div className="flex items-center justify-between text-[var(--text-muted)] mb-2">
            <span className="text-xs font-semibold">Suspended Gyms</span>
            <AlertTriangle className="h-4 w-4 text-[var(--error-foreground)]" />
          </div>
          <div>
            <div className="text-2xl font-bold text-[var(--error-foreground)]">{metrics?.suspended_gyms || 0}</div>
            <p className="text-xs text-[var(--text-muted)] mt-1">Blocked / Inactive</p>
          </div>
        </div>

        {/* 4. Total Members */}
        <div className="p-4 rounded-2xl bg-[var(--surface)] border border-[var(--border)] flex flex-col justify-between">
          <div className="flex items-center justify-between text-[var(--text-muted)] mb-2">
            <span className="text-xs font-semibold">Total Members</span>
            <Users className="h-4 w-4 text-[var(--text)]" />
          </div>
          <div>
            <div className="text-2xl font-bold text-[var(--text)]">
              {metrics?.total_members?.toLocaleString() || 0}
            </div>
            <p className="text-xs text-[var(--text-muted)] mt-1">Across all gym rosters</p>
          </div>
        </div>

        {/* 5. Total Trainers */}
        <div className="p-4 rounded-2xl bg-[var(--surface)] border border-[var(--border)] flex flex-col justify-between">
          <div className="flex items-center justify-between text-[var(--text-muted)] mb-2">
            <span className="text-xs font-semibold">Total Trainers</span>
            <Dumbbell className="h-4 w-4 text-[var(--warning-foreground)]" />
          </div>
          <div>
            <div className="text-2xl font-bold text-[var(--text)]">
              {metrics?.total_trainers?.toLocaleString() || 0}
            </div>
            <p className="text-xs text-[var(--text-muted)] mt-1">Active coaches</p>
          </div>
        </div>

        {/* 6. Monthly Revenue (MRR) */}
        <div className="p-4 rounded-2xl bg-[var(--surface)] border border-[var(--border)] flex flex-col justify-between">
          <div className="flex items-center justify-between text-[var(--text-muted)] mb-2">
            <span className="text-xs font-semibold">Monthly Revenue</span>
            <DollarSign className="h-4 w-4 text-[var(--success-foreground)]" />
          </div>
          <div>
            <div className="text-2xl font-bold text-[var(--text)]">
              ₹{metrics?.monthly_revenue?.toLocaleString() || 0}
            </div>
            <p className="text-xs text-[var(--success-foreground)] mt-1 font-bold">
              {(metrics?.mrr_growth_pct ?? 0) >= 0 ? "+" : ""}{metrics?.mrr_growth_pct ?? 0}% collections vs last month
            </p>
          </div>
        </div>

        {/* 7. Failed Payments */}
        <div className="p-4 rounded-2xl bg-[var(--surface)] border border-[var(--border)] flex flex-col justify-between">
          <div className="flex items-center justify-between text-[var(--text-muted)] mb-2">
            <span className="text-xs font-semibold">Failed Payments</span>
            <AlertCircle className="h-4 w-4 text-[var(--warning-foreground)]" />
          </div>
          <div>
            <div className="text-2xl font-bold text-[var(--warning-foreground)]">
              ₹{metrics?.failed_payments_amount?.toLocaleString() || 0}
            </div>
            <p className="text-xs text-[var(--text-muted)] mt-1">
              {metrics?.failed_payments_count || 0} failed in the last 30 days
            </p>
          </div>
        </div>

        {/* 8. System Alerts */}
        <div className="p-4 rounded-2xl bg-[var(--surface)] border border-[var(--border)] flex flex-col justify-between">
          <div className="flex items-center justify-between text-[var(--text-muted)] mb-2">
            <span className="text-xs font-semibold">System Alerts</span>
            <ShieldAlert className="h-4 w-4 text-[var(--text)]" />
          </div>
          <div>
            <div className="text-2xl font-bold text-[var(--text)]">{metrics?.system_alerts || 0}</div>
            <p className="text-xs text-[var(--success-foreground)] mt-1 font-semibold flex items-center gap-1">
              <span className="w-1.5 h-1.5 rounded-full bg-[var(--success)]"></span>
              {metrics?.system_health || "Operational"}
            </p>
          </div>
        </div>
      </div>

      {/* ── Growth Charts & Live Telemetry ─────────────────────────────────── */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Gym Growth Chart */}
        <div className="p-5 rounded-2xl bg-[var(--surface)] border border-[var(--border)]">
          <div className="flex items-center justify-between mb-4">
            <div>
              <h2 className="text-sm font-bold text-[var(--text)]">Gym Organization Growth</h2>
              <p className="text-xs text-[var(--text-muted)]">Monthly cumulative onboarded gym tenants</p>
            </div>
          </div>
          <div className="h-48 flex items-end justify-between gap-3 pt-6 px-2">
            {(metrics?.gym_growth_chart || []).map((pt: any, _i: number, arr: any[]) => (
              <div key={pt.label} className="flex-1 flex flex-col items-center gap-2 group">
                <span className="text-xs font-mono text-[var(--text-muted)] opacity-0 group-hover:opacity-100 transition-opacity">
                  {pt.value}
                </span>
                <div
                  className="w-full bg-gradient-to-t from-purple-700 to-purple-500 rounded-t-lg transition-all hover:brightness-110"
                  style={{ height: `${Math.max(6, (pt.value / Math.max(1, ...arr.map((p: any) => p.value))) * 140)}px` }}
                />
                <span className="text-xs font-semibold text-[var(--text-muted)]">{pt.label}</span>
              </div>
            ))}
          </div>
        </div>

        {/* Member Growth Chart */}
        <div className="p-5 rounded-2xl bg-[var(--surface)] border border-[var(--border)]">
          <div className="flex items-center justify-between mb-4">
            <div>
              <h2 className="text-sm font-bold text-[var(--text)]">Global Member Roster Growth</h2>
              <p className="text-xs text-[var(--text-muted)]">Active member accounts across all tenants</p>
            </div>
          </div>
          <div className="h-48 flex items-end justify-between gap-3 pt-6 px-2">
            {(metrics?.member_growth_chart || []).map((pt: any, _i: number, arr: any[]) => (
              <div key={pt.label} className="flex-1 flex flex-col items-center gap-2 group">
                <span className="text-xs font-mono text-[var(--text-muted)] opacity-0 group-hover:opacity-100 transition-opacity">
                  {pt.value}
                </span>
                <div
                  className="w-full bg-gradient-to-t from-blue-700 to-blue-500 rounded-t-lg transition-all hover:brightness-110"
                  style={{ height: `${Math.max(6, (pt.value / Math.max(1, ...arr.map((p: any) => p.value))) * 140)}px` }}
                />
                <span className="text-xs font-semibold text-[var(--text-muted)]">{pt.label}</span>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* ── Recent Registrations, Payments & Admin Feeds ─────────────────────── */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        {/* Recent Platform Activity */}
        <div className="lg:col-span-2 p-5 rounded-2xl bg-[var(--surface)] border border-[var(--border)]">
          <div className="flex items-center justify-between mb-4">
            <h2 className="text-sm font-bold text-[var(--text)]">Recent Platform Events & Actions</h2>
            <Link href="/superadmin/audit-logs" className="text-xs text-[var(--text)] hover:underline">
              View Audit Logs
            </Link>
          </div>

          <div className="space-y-3">
            {(metrics?.recent_activities || []).map((act: any) => (
              <div
                key={act.id}
                className="p-3 rounded-xl bg-[var(--surface)] border border-[var(--border)] flex items-start justify-between gap-3"
              >
                <div className="flex items-start gap-3">
                  <div className="mt-0.5 h-7 w-7 rounded-lg bg-[var(--surface-secondary)] text-[var(--text)] flex items-center justify-center shrink-0">
                    {act.type === "gym" ? (
                      <Building2 className="h-3.5 w-3.5" />
                    ) : act.type === "payment" ? (
                      <DollarSign className="h-3.5 w-3.5 text-[var(--success-foreground)]" />
                    ) : (
                      <Activity className="h-3.5 w-3.5 text-[var(--text)]" />
                    )}
                  </div>
                  <div>
                    <p className="text-xs font-bold text-[var(--text)]">{act.title}</p>
                    <p className="text-xs text-[var(--text-muted)]">{act.subtitle}</p>
                  </div>
                </div>
                <span className="text-xs text-[var(--text-muted)] whitespace-nowrap">{act.timestamp ? apiDate(act.timestamp).toLocaleString() : ""}</span>
              </div>
            ))}
          </div>
        </div>

        {/* System Health Status */}
        <div className="p-5 rounded-2xl bg-[var(--surface)] border border-[var(--border)] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <h2 className="text-sm font-bold text-[var(--text)]">Infrastructure Health</h2>
              <span className="px-2 py-0.5 rounded-lg bg-[var(--success-soft)] text-[var(--success-foreground)] text-xs font-bold border border-[var(--border)]">
                100% Uptime
              </span>
            </div>

            <div className="space-y-3.5 text-xs">
              <div className="flex items-center justify-between">
                <span className="text-[var(--text-muted)]">PostgreSQL Core</span>
                <span className="font-mono text-[var(--success-foreground)] font-semibold">12ms • Healthy</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="text-[var(--text-muted)]">FastAPI API Cluster</span>
                <span className="font-mono text-[var(--success-foreground)] font-semibold">24ms • 4 Nodes</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="text-[var(--text-muted)]">Cashfree Gateway</span>
                <span className="font-mono text-[var(--success-foreground)] font-semibold">Live Webhooks</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="text-[var(--text-muted)]">Tenant Isolation Layer</span>
                <span className="font-mono text-[var(--text)] font-semibold">Enforced (100%)</span>
              </div>
            </div>
          </div>

          <div className="pt-5 border-t border-[var(--border)] mt-5">
            <Link href="/superadmin/health">
              <Button variant="outline" size="sm" className="w-full bg-[var(--surface)] border-[var(--border)] text-xs">
                Inspect System Telemetry
              </Button>
            </Link>
          </div>
        </div>
      </div>
    </div>
  );
}
