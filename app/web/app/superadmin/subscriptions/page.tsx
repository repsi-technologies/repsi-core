"use client";

import { apiDate } from "@/lib/utils";
import React, { useState, useEffect } from "react";
import {
  CreditCard,
  TrendingUp,
  CheckCircle2,
  AlertTriangle,
  Search,
  RefreshCw,
  Plus,
  Clock,
  Sparkles,
  ShieldCheck,
  Building2,
  Calendar,
  Lock,
  Unlock,
  Sliders,
  Gift,
  History,
  X,
  ChevronRight,
  ExternalLink,
  Edit2,
  User,
  Users
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { repsiApi } from "@/lib/api";
import { MAIN_PLAN, PLANS, money, planByCode, type PlanCycle } from "@/lib/plans-data";
import { motion, AnimatePresence } from "framer-motion";
import { SpotlightCard } from "@/components/ui/spotlight-card";
import { ShinyText } from "@/components/ui/shiny-text";
import { AnimatedNumber } from "@/components/ui/animated-number";

const size = (n: number, what: string) => (n < 0 ? `unlimited ${what}` : `${n} ${what}`);
const day = (value: string | Date) => (typeof value === "string" ? apiDate(value) : value)
  .toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric" });

/** The same day `months` later, or that month's last day: how the server counts a paid month or year. */
function addMonths(from: Date, months: number) {
  const d = new Date(from);
  d.setMonth(d.getMonth() + months);
  if (d.getDate() !== from.getDate()) d.setDate(0);
  return d;
}

export default function SuperAdminSubscriptionsPage() {
  const [currentTime, setCurrentTime] = useState(0);
  const [activeTab, setActiveTab] = useState<"gyms" | "plans">("gyms");
  const [loading, setLoading] = useState(true);

  // Gyms state
  const [gyms, setGyms] = useState<any[]>([]);
  const [searchQuery, setSearchQuery] = useState("");
  const [statusFilter, setStatusFilter] = useState("all");
  const [planFilter, setPlanFilter] = useState("all");
  const [filterType, setFilterType] = useState("all");
  const [trialAnalytics, setTrialAnalytics] = useState<any | null>(null);
  const [reconciling, setReconciling] = useState(false);

  // Plans catalog state
  const [plans, setPlans] = useState<any[]>([]);

  // Modals state
  const [selectedGym, setSelectedGym] = useState<any | null>(null);
  const [actionLoading, setActionLoading] = useState(false);
  const [modalType, setModalType] = useState<
    "extend_trial" | "change_plan" | "complimentary" | "override" | "status" | "history" | "edit_plan" | null
  >(null);

  // Extend trial form
  const [trialDays, setTrialDays] = useState(14);
  const [actionReason, setActionReason] = useState("");

  // Change plan form
  const [targetPlanCode, setTargetPlanCode] = useState(MAIN_PLAN);
  const [targetBillingCycle, setTargetBillingCycle] = useState<PlanCycle>("monthly");
  const [addPeriod, setAddPeriod] = useState(false);
  const [planError, setPlanError] = useState("");
  const targetPlan = planByCode(targetPlanCode);
  // Days already paid for stay. Without any, the new plan starts today with a month or a year.
  const paidUntil = selectedGym?.status === "active" && !selectedGym.is_complimentary && selectedGym.expires_at
    && apiDate(selectedGym.expires_at).getTime() > currentTime ? apiDate(selectedGym.expires_at) : null;
  const newEnd = paidUntil && !addPeriod ? paidUntil
    : addMonths(paidUntil ?? new Date(currentTime), targetBillingCycle === "annual" ? 12 : 1);

  // Complimentary form
  const [compDays, setCompDays] = useState(30);
  const [compPermanent, setCompPermanent] = useState(false);

  // Overrides form
  const [customMemberLimit, setCustomMemberLimit] = useState<number | string>("");
  const [customTrainerLimit, setCustomTrainerLimit] = useState<number | string>("");
  const [customStaffLimit, setCustomStaffLimit] = useState<number | string>("");

  // Plan editor form
  const [editingPlan, setEditingPlan] = useState<any | null>(null);

  // Status toggle form
  const [statusAction, setStatusAction] = useState<"suspended" | "active">("suspended");

  // Detailed Gym data for History/Detail modal
  const [detailedGymSub, setDetailedGymSub] = useState<any | null>(null);

  const loadData = async () => {
    setLoading(true);
    try {
      const [gymsData, plansData, analyticsData] = await Promise.all([
        repsiApi.getSuperAdminGymSubscriptions({
          q: searchQuery,
          status: statusFilter,
          plan: planFilter,
          filter_type: filterType,
        }),
        repsiApi.getSuperAdminSubscriptionPlans(),
        repsiApi.getSuperAdminTrialAnalytics().catch(() => null),
      ]);
      setGyms(gymsData || []);
      setPlans(plansData || []);
      setTrialAnalytics(analyticsData);
    } catch (err) {
      console.error("Failed to load subscription data", err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    setCurrentTime(Date.now());
    loadData();
  }, [statusFilter, planFilter, filterType]);

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    loadData();
  };

  const handleReconcileTrials = async () => {
    setReconciling(true);
    try {
      const res = await repsiApi.reconcileTrials();
      const expCount = res?.reconciliation?.expired_count ?? 0;
      const remCount = res?.reminders?.reminders_sent ?? 0;
      alert(`Lifecycle sync complete:\n• ${expCount} expired trials updated\n• ${remCount} milestone reminders delivered`);
      await loadData();
    } catch (err: any) {
      alert(err.message || "Failed to reconcile trials");
    } finally {
      setReconciling(false);
    }
  };

  const openExtendTrial = (gym: any) => {
    setSelectedGym(gym);
    setTrialDays(14);
    setActionReason("Owner requested onboarding extension");
    setModalType("extend_trial");
  };

  const handleExtendTrialSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedGym) return;
    setActionLoading(true);
    try {
      await repsiApi.extendSuperAdminGymTrial(selectedGym.workspace_id, trialDays, actionReason);
      alert(`Extended trial by ${trialDays} days for ${selectedGym.workspace_name}.`);
      setModalType(null);
      await loadData();
    } catch (err: any) {
      alert(err.message || "Failed to extend trial");
    } finally {
      setActionLoading(false);
    }
  };

  const openChangePlan = (gym: any) => {
    setSelectedGym(gym);
    setTargetPlanCode(planByCode(gym.plan_code) ? gym.plan_code : MAIN_PLAN);
    setTargetBillingCycle(gym.billing_cycle === "annual" ? "annual" : "monthly");
    setAddPeriod(false);
    setPlanError("");
    setActionReason("");
    setModalType("change_plan");
  };

  const handleChangePlanSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedGym) return;
    setActionLoading(true);
    setPlanError("");
    try {
      const done = await repsiApi.changeSuperAdminGymPlan(selectedGym.workspace_id, {
        plan_code: targetPlanCode,
        billing_cycle: targetBillingCycle,
        add_period: addPeriod,
        reason: actionReason,
      });
      setModalType(null);
      await loadData();
      alert(`${selectedGym.workspace_name} is on ${done.plan_name} until ${day(done.paid_until)}.`);
    } catch (err: any) {
      setPlanError(err.message || "The plan wasn't changed. Try again.");
    } finally {
      setActionLoading(false);
    }
  };

  const openComplimentary = (gym: any) => {
    setSelectedGym(gym);
    setCompDays(30);
    setCompPermanent(false);
    setActionReason("Promotional partner grant");
    setModalType("complimentary");
  };

  const handleComplimentarySubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedGym) return;
    setActionLoading(true);
    try {
      await repsiApi.grantSuperAdminComplimentary(selectedGym.workspace_id, {
        days: compPermanent ? undefined : compDays,
        is_indefinite: compPermanent,
        reason: actionReason,
      });
      alert(`Complimentary access granted for ${selectedGym.workspace_name}.`);
      setModalType(null);
      await loadData();
    } catch (err: any) {
      alert(err.message || "Failed to grant complimentary access");
    } finally {
      setActionLoading(false);
    }
  };

  const openOverrides = (gym: any) => {
    setSelectedGym(gym);
    setCustomMemberLimit(gym.member_limit === -1 ? "" : gym.member_limit);
    setCustomTrainerLimit(gym.trainer_limit === -1 ? "" : gym.trainer_limit);
    setCustomStaffLimit("");
    setActionReason("Custom gym capacity upgrade");
    setModalType("override");
  };

  const handleOverridesSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedGym) return;
    setActionLoading(true);
    try {
      await repsiApi.setSuperAdminGymOverride(selectedGym.workspace_id, {
        custom_member_limit: customMemberLimit === "" ? null : Number(customMemberLimit),
        custom_trainer_limit: customTrainerLimit === "" ? null : Number(customTrainerLimit),
        custom_staff_limit: customStaffLimit === "" ? null : Number(customStaffLimit),
        reason: actionReason,
      });
      alert(`Overrides saved for ${selectedGym.workspace_name}.`);
      setModalType(null);
      await loadData();
    } catch (err: any) {
      alert(err.message || "Failed to save overrides");
    } finally {
      setActionLoading(false);
    }
  };

  const openStatusToggle = (gym: any, target: "suspended" | "active") => {
    setSelectedGym(gym);
    setStatusAction(target);
    setActionReason(target === "suspended" ? "Terms of service audit / Non-payment" : "Account reinstated");
    setModalType("status");
  };

  const handleStatusSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedGym) return;
    setActionLoading(true);
    try {
      await repsiApi.updateSuperAdminGymSubscriptionStatus(selectedGym.workspace_id, {
        status: statusAction,
        reason: actionReason,
      });
      alert(`Subscription marked as ${statusAction.toUpperCase()} for ${selectedGym.workspace_name}.`);
      setModalType(null);
      await loadData();
    } catch (err: any) {
      alert(err.message || "Failed to update status");
    } finally {
      setActionLoading(false);
    }
  };

  const openHistory = async (gym: any) => {
    setSelectedGym(gym);
    setDetailedGymSub(null);
    setModalType("history");
    try {
      const details = await repsiApi.getSuperAdminGymSubscription(gym.workspace_id);
      setDetailedGymSub(details);
    } catch (err) {
      console.error(err);
    }
  };

  const openEditPlan = (plan: any) => {
    setEditingPlan({ ...plan });
    setModalType("edit_plan");
  };

  const handleEditPlanSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editingPlan) return;
    setActionLoading(true);
    try {
      await repsiApi.updateSuperAdminSubscriptionPlan(editingPlan.id, {
        name: editingPlan.name,
        member_limit: Number(editingPlan.member_limit),
        trainer_limit: Number(editingPlan.trainer_limit),
        staff_limit: Number(editingPlan.staff_limit),
        is_active: editingPlan.is_active,
      });
      alert(`Plan ${editingPlan.name} updated successfully.`);
      setModalType(null);
      await loadData();
    } catch (err: any) {
      alert(err.message || "Failed to update plan");
    } finally {
      setActionLoading(false);
    }
  };

  return (
    <div className="space-y-6">
      {/* Top Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold text-[var(--text)] flex items-center gap-2.5">
            <CreditCard className="w-6 h-6 text-[var(--success-foreground)]" />
            Gym subscriptions
          </h1>
          <p className="text-xs text-[var(--text-muted)] mt-1">
            See which plan every gym is on, extend trials and give free access. Every change is written to the history.
          </p>
        </div>

        <div className="flex items-center gap-2">
          <Button
            size="sm"
            variant="outline"
            onClick={loadData}
            disabled={loading}
            className="border-[var(--border)] bg-[var(--surface)] text-[var(--text)] hover:text-[var(--text)] text-xs gap-1.5"
          >
            <RefreshCw className={`w-3.5 h-3.5 ${loading ? "animate-spin" : ""}`} />
            Refresh
          </Button>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex border-b border-[var(--border)] gap-4">
        <button
          onClick={() => setActiveTab("gyms")}
          className={`pb-3 text-sm font-semibold transition-colors flex items-center gap-2 relative ${
            activeTab === "gyms" ? "text-[var(--success-foreground)]" : "text-[var(--text-muted)] hover:text-[var(--text)]"
          }`}
        >
          <Building2 className="w-4 h-4" />
          Gyms ({gyms.length})
          {activeTab === "gyms" && (
            <motion.div
              layoutId="superAdminSubTabIndicator"
              className="absolute bottom-0 left-0 right-0 h-0.5 bg-[var(--success)] shadow-sm shadow-emerald-500/50"
              transition={{ type: "spring", stiffness: 400, damping: 30 }}
            />
          )}
        </button>

        <button
          onClick={() => setActiveTab("plans")}
          className={`pb-3 text-sm font-semibold transition-colors flex items-center gap-2 relative ${
            activeTab === "plans" ? "text-[var(--success-foreground)]" : "text-[var(--text-muted)] hover:text-[var(--text)]"
          }`}
        >
          <Sliders className="w-4 h-4" />
          Plans ({plans.length})
          {activeTab === "plans" && (
            <motion.div
              layoutId="superAdminSubTabIndicator"
              className="absolute bottom-0 left-0 right-0 h-0.5 bg-[var(--success)] shadow-sm shadow-emerald-500/50"
              transition={{ type: "spring", stiffness: 400, damping: 30 }}
            />
          )}
        </button>
      </div>

      {/* TAB 1: GYMS SUBSCRIPTIONS */}
      {activeTab === "gyms" && (
        <div className="space-y-6">
          {/* Super Admin 14-Day Trial & Subscription Overview Grid */}
          <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-3">
            <div className="p-3.5 rounded-xl border border-[var(--border)] bg-[var(--surface)] flex flex-col justify-between">
              <span className="text-xs font-medium text-[var(--text-muted)]">Total Gyms</span>
              <div className="text-xl font-bold text-[var(--text)] mt-1">
                {trialAnalytics?.total_businesses ?? gyms.length}
              </div>
              <span className="text-xs text-[var(--text-muted)] mt-1">Registered businesses</span>
            </div>

            <div className="p-3.5 rounded-xl border border-[var(--border)] bg-[var(--success-soft)] flex flex-col justify-between">
              <span className="text-xs font-medium text-[var(--success-foreground)] flex items-center gap-1">
                <Clock className="w-3 h-3" /> Active Trials
              </span>
              <div className="text-xl font-bold text-[var(--success-foreground)] mt-1">
                {trialAnalytics?.active_trials ?? 0}
              </div>
              <span className="text-xs text-[var(--success-foreground)] mt-1">On the free trial</span>
            </div>

            <div className="p-3.5 rounded-xl border border-[var(--border)] bg-[var(--warning-soft)] flex flex-col justify-between">
              <span className="text-xs font-medium text-[var(--warning-foreground)] flex items-center gap-1">
                <AlertTriangle className="w-3 h-3" /> Ending in 3 days
              </span>
              <div className="text-xl font-bold text-[var(--warning-foreground)] mt-1">
                {trialAnalytics?.trials_expiring_3_days ?? 0}
              </div>
              <span className="text-xs text-[var(--warning-foreground)] mt-1">
                {trialAnalytics?.trials_expiring_today ?? 0} expiring today
              </span>
            </div>

            <div className="p-3.5 rounded-xl border border-[var(--border)] bg-[var(--error-soft)] flex flex-col justify-between">
              <span className="text-xs font-medium text-[var(--error-foreground)] flex items-center gap-1">
                <Lock className="w-3 h-3" /> Expired Trials
              </span>
              <div className="text-xl font-bold text-[var(--error-foreground)] mt-1">
                {trialAnalytics?.expired_trials ?? 0}
              </div>
              <span className="text-xs text-[var(--error-foreground)] mt-1">Requires upgrade</span>
            </div>

            <div className="p-3.5 rounded-xl border border-[var(--border)] bg-[var(--teal-soft)] flex flex-col justify-between">
              <span className="text-xs font-medium text-[var(--text)] flex items-center gap-1">
                <CheckCircle2 className="w-3 h-3" /> Active Paid
              </span>
              <div className="text-xl font-bold text-[var(--text)] mt-1">
                {trialAnalytics?.active_paid ?? 0}
              </div>
              <span className="text-xs text-[var(--text)] mt-1">Active subscriptions</span>
            </div>

            <div className="p-3.5 rounded-xl border border-[var(--border)] bg-[var(--teal-soft)] flex flex-col justify-between">
              <span className="text-xs font-medium text-[var(--text)] flex items-center gap-1">
                <TrendingUp className="w-3 h-3" /> Conversion Rate
              </span>
              <div className="text-xl font-bold text-[var(--text)] mt-1">
                {trialAnalytics?.conversion_rate_pct ?? 0}%
              </div>
              <span className="text-xs text-[var(--text)] mt-1">Trial to paid conversions</span>
            </div>
          </div>

          {/* Quick Filter Tabs & Action Bar */}
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div className="flex items-center gap-1.5 p-1 rounded-xl bg-[var(--surface)] border border-[var(--border)] text-xs">
              {[
                { id: "all", label: "All Businesses" },
                { id: "active_trial", label: "Active Trials" },
                { id: "expiring_soon", label: "Ending soon" },
                { id: "expired", label: "Expired Trials" },
                { id: "paid", label: "Active Paid" },
              ].map((tab) => (
                <button
                  key={tab.id}
                  onClick={() => setFilterType(tab.id)}
                  className={`px-3 py-1.5 rounded-lg font-medium transition-colors ${
                    filterType === tab.id
                      ? "bg-[var(--success-soft)] text-[var(--success-foreground)] font-bold border border-[var(--border)]"
                      : "text-[var(--text-muted)] hover:text-[var(--text)]"
                  }`}
                >
                  {tab.label}
                </button>
              ))}
            </div>

            <Button
              size="sm"
              variant="outline"
              onClick={handleReconcileTrials}
              disabled={reconciling}
              className="border-[var(--border)] bg-[var(--surface)] text-[var(--text)] hover:text-[var(--text)] text-xs gap-1.5 cursor-pointer"
            >
              <RefreshCw className={`w-3.5 h-3.5 ${reconciling ? "animate-spin" : ""}`} />
              {reconciling ? "Syncing..." : "Check trials now"}
            </Button>
          </div>

          {/* Search & Select Filter Bar */}
          <div className="flex flex-col sm:flex-row items-stretch sm:items-center justify-between gap-3 p-4 rounded-xl border border-[var(--border)] bg-[var(--surface)]">
            <form onSubmit={handleSearchSubmit} className="relative flex-1">
              <Search className="w-4 h-4 text-[var(--text-muted)] absolute left-3 top-1/2 -translate-y-1/2" />
              <Input
                placeholder="Search by gym name, workspace slug, or owner email..."
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                className="pl-9 bg-[var(--background)] border-[var(--border)] text-xs text-[var(--text)]"
              />
            </form>

            <div className="flex items-center gap-2">
              <select
                value={statusFilter}
                onChange={(e) => setStatusFilter(e.target.value)}
                className="bg-[var(--background)] border border-[var(--border)] text-[var(--text)] text-xs rounded-lg px-3 py-2 outline-none"
              >
                <option value="all">All Statuses</option>
                <option value="trialing">Free trial</option>
                <option value="active">Active (Paid)</option>
                <option value="grace_period">Grace Period</option>
                <option value="expired">Expired</option>
                <option value="suspended">Suspended</option>
                <option value="cancelled">Cancelled</option>
              </select>

              <select
                value={planFilter}
                onChange={(e) => setPlanFilter(e.target.value)}
                className="bg-[var(--background)] border border-[var(--border)] text-[var(--text)] text-xs rounded-lg px-3 py-2 outline-none"
              >
                <option value="all">All Plans</option>
                {PLANS.map((p) => <option key={p.code} value={p.code}>{p.name}</option>)}
                <option value="older">Older plans</option>
              </select>
            </div>
          </div>

          {/* Table */}
          <div className="rounded-xl border border-[var(--border)] bg-[var(--surface)] overflow-hidden">
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs text-[var(--text)]">
                <thead className="bg-[var(--surface)] text-xs font-semibold text-[var(--text-muted)] border-b border-[var(--border)]">
                  <tr>
                    <th className="py-3 px-4">Gym</th>
                    <th className="py-3 px-4">Owner</th>
                    <th className="py-3 px-4">Plan</th>
                    <th className="py-3 px-4">Status</th>
                    <th className="py-3 px-4">Used</th>
                    <th className="py-3 px-4">Ends</th>
                    <th className="py-3 px-4 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[var(--border)] font-medium">
                  {loading ? (
                    <tr>
                      <td colSpan={7} className="py-8 text-center text-[var(--text-muted)]">
                        <RefreshCw className="w-5 h-5 animate-spin mx-auto mb-2 text-[var(--success-foreground)]" />
                        Loading gym subscriptions...
                      </td>
                    </tr>
                  ) : gyms.length === 0 ? (
                    <tr>
                      <td colSpan={7} className="py-8 text-center text-[var(--text-muted)]">
                        No gym subscriptions found matching your filters.
                      </td>
                    </tr>
                  ) : (
                    gyms.map((gym) => {
                      const isUnlimited = gym.member_limit === -1;
                      const isSuspended = gym.status === "suspended";
                      const isTrial = gym.status === "trialing";
                      return (
                        <tr key={`${gym.subscription_id ?? "none"}-${gym.workspace_slug}`} className="hover:bg-[var(--surface-secondary)] transition-colors">
                          <td className="py-3 px-4">
                            <div className="font-bold text-[var(--text)] text-sm">{gym.workspace_name}</div>
                            <div className="text-xs text-[var(--text-muted)] font-mono">/{gym.workspace_slug}</div>
                          </td>

                          <td className="py-3 px-4">
                            <div className="text-[var(--text)]">{gym.owner_name || "—"}</div>
                            <div className="text-xs text-[var(--text-muted)]">{gym.owner_email || "—"}</div>
                          </td>

                          <td className="py-3 px-4">
                            <div className="flex items-center gap-1.5 font-bold text-[var(--success-foreground)] uppercase">
                              <Sparkles className="w-3.5 h-3.5" />
                              {gym.plan_name}
                            </div>
                            <div className="text-xs text-[var(--text-muted)]">
                              {gym.status === "trialing" ? "Free trial" : gym.is_complimentary ? "Not charged"
                                : gym.billing_cycle === "annual" ? "Paid yearly" : gym.billing_cycle === "monthly" ? "Paid monthly"
                                : gym.billing_cycle ? "Older billing" : "Never paid"}
                            </div>
                          </td>

                          <td className="py-3 px-4">
                            <span
                              className={`px-2 py-0.5 rounded text-[10px] font-bold uppercase tracking-wider ${
                                gym.status === "active"
                                  ? "bg-[var(--success-soft)] text-[var(--success-foreground)] border border-[var(--border)]"
                                  : gym.status === "trialing"
                                  ? "bg-[var(--warning-soft)] text-[var(--warning-foreground)] border border-[var(--border)]"
                                  : gym.status === "suspended"
                                  ? "bg-[var(--error-soft)] text-[var(--error-foreground)] border border-[var(--border)]"
                                  : "bg-[var(--surface-secondary)] text-[var(--text-muted)] border border-[var(--border-strong)]"
                              }`}
                            >
                              {gym.status}
                            </span>
                            {gym.is_complimentary && (
                              <span className="block mt-1 text-xs text-[var(--text)] font-bold">
                                Free access
                              </span>
                            )}
                          </td>

                          <td className="py-3 px-4">
                            <div className="text-[var(--text)]">
                              Members: <strong className="text-[var(--text)]">{gym.active_members_count}</strong> /{" "}
                              {isUnlimited ? "Unlimited" : gym.member_limit}
                            </div>
                            <div className="text-xs text-[var(--text-muted)]">
                              Trainers: {gym.active_trainers_count} / {gym.trainer_limit === -1 ? "Unlimited" : gym.trainer_limit}
                            </div>
                          </td>

                          <td className="py-3 px-4 font-mono text-xs">
                            {gym.expires_at ? apiDate(gym.expires_at).toLocaleDateString() : "No end date"}
                            {isTrial && gym.expires_at && (
                              <span className="block text-xs text-[var(--warning-foreground)]">
                                {currentTime ? `${Math.max(0, Math.ceil((apiDate(gym.expires_at).getTime() - currentTime) / (1000 * 3600 * 24)))} days left` : ""}
                              </span>
                            )}
                          </td>

                          <td className="py-3 px-4 text-right">
                            <div className="flex items-center justify-end gap-1.5 flex-wrap">
                              {/* Extend Trial */}
                              <Button
                                size="sm"
                                variant="outline"
                                onClick={() => openExtendTrial(gym)}
                                className="h-7 text-xs bg-[var(--surface)] border-[var(--border-strong)] text-[var(--warning-foreground)] hover:bg-[var(--warning-soft)]"
                                title="Extend Trial"
                              >
                                <Clock className="w-3 h-3 mr-1" />
                                +Trial
                              </Button>

                              {/* Change Plan */}
                              <Button
                                size="sm"
                                variant="outline"
                                onClick={() => openChangePlan(gym)}
                                className="h-7 text-xs bg-[var(--surface)] border-[var(--border-strong)] text-[var(--text)] hover:text-[var(--text)]"
                                title="Change Plan"
                              >
                                <Edit2 className="w-3 h-3 mr-1" />
                                Plan
                              </Button>

                              {/* Overrides */}
                              <Button
                                size="sm"
                                variant="outline"
                                onClick={() => openOverrides(gym)}
                                className="h-7 text-xs bg-[var(--surface)] border-[var(--border-strong)] text-[var(--text)] hover:text-[var(--text)]"
                                title="Change limits for this gym"
                              >
                                <Sliders className="w-3 h-3" />
                              </Button>

                              {/* Complimentary */}
                              <Button
                                size="sm"
                                variant="outline"
                                onClick={() => openComplimentary(gym)}
                                className="h-7 text-xs bg-[var(--surface)] border-[var(--border-strong)] text-[var(--text)] hover:bg-[var(--teal-soft)]"
                                title="Grant Complimentary Access"
                              >
                                <Gift className="w-3 h-3" />
                              </Button>

                              {/* Suspend or Reactivate */}
                              {isSuspended ? (
                                <Button
                                  size="sm"
                                  onClick={() => openStatusToggle(gym, "active")}
                                  className="h-7 text-xs bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)]"
                                  title="Reactivate subscription"
                                >
                                  <Unlock className="w-3 h-3" />
                                </Button>
                              ) : (
                                <Button
                                  size="sm"
                                  variant="destructive"
                                  onClick={() => openStatusToggle(gym, "suspended")}
                                  className="h-7 text-xs bg-[#B00020] hover:bg-[#8F001A] text-[var(--primary-foreground)]"
                                  title="Suspend subscription"
                                >
                                  <Lock className="w-3 h-3" />
                                </Button>
                              )}

                              {/* History / Audit */}
                              <Button
                                size="sm"
                                variant="outline"
                                onClick={() => openHistory(gym)}
                                className="h-7 text-xs bg-[var(--surface)] border-[var(--border-strong)] text-[var(--text-muted)] hover:text-[var(--text)]"
                                title="Audit history"
                              >
                                <History className="w-3 h-3" />
                              </Button>
                            </div>
                          </td>
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* TAB 2: PLANS & ENTITLEMENTS CATALOG */}
      {activeTab === "plans" && (
        <div className="space-y-6">
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            {plans.map((p) => (
              <SpotlightCard
                key={p.id}
                spotlightColor="rgba(16, 185, 129, 0.12)"
                className="p-5 rounded-2xl border border-[var(--border)] bg-[var(--surface)] flex flex-col justify-between space-y-4"
              >
                <div>
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-bold text-[var(--success-foreground)]">
                      {p.code}
                    </span>
                    <span
                      className={`text-[10px] px-2 py-0.5 rounded font-semibold ${
                        p.is_active ? "bg-[var(--success-soft)] text-[var(--success-foreground)]" : "bg-[var(--surface-secondary)] text-[var(--text-muted)]"
                      }`}
                    >
                      {p.is_active ? "ACTIVE CATALOG" : "INACTIVE"}
                    </span>
                  </div>

                  <h3 className="text-xl font-bold text-[var(--text)] mt-1">{p.name}</h3>

                  <div className="flex items-baseline gap-2 mt-2">
                    <span className="text-2xl font-bold text-[var(--text)]">
                      {p.monthly_price_inr ? `₹${p.monthly_price_inr}` : "Custom"}
                    </span>
                    <span className="text-xs text-[var(--text-muted)]">/ mo</span>
                    <span className="text-xs text-[var(--text-muted)] font-mono">
                      (1 year: ₹{p.annual_price_inr || 0})
                    </span>
                  </div>

                  <div className="mt-4 pt-3 border-t border-[var(--border)] text-xs space-y-1.5 text-[var(--text)]">
                    <div>
                      • Member Limit:{" "}
                      <strong className="text-[var(--text)]">
                        {p.member_limit === -1 ? "Unlimited" : p.member_limit}
                      </strong>
                    </div>
                    <div>
                      • Trainer Limit:{" "}
                      <strong className="text-[var(--text)]">
                        {p.trainer_limit === -1 ? "Unlimited" : p.trainer_limit}
                      </strong>
                    </div>
                    <div>
                      • Staff Limit:{" "}
                      <strong className="text-[var(--text)]">
                        {p.staff_limit === -1 ? "Unlimited" : p.staff_limit}
                      </strong>
                    </div>
                  </div>

                  <div className="mt-4 pt-3 border-t border-[var(--border)] text-xs text-[var(--text-muted)] space-y-1">
                    <div className="text-xs font-semibold text-[var(--text)]">Features Unlocked:</div>
                    <div className="flex flex-wrap gap-1 mt-1">
                      {Object.keys(p.features || {}).map((f) => (
                        <span key={f} className="px-1.5 py-0.5 rounded bg-[var(--surface-secondary)] font-mono text-xs text-[var(--text)]">
                          {f}
                        </span>
                      ))}
                    </div>
                  </div>
                </div>

                <Button
                  size="sm"
                  variant="outline"
                  onClick={() => openEditPlan(p)}
                  className="w-full bg-[var(--background)] border-[var(--border-strong)] text-[var(--text)] hover:text-[var(--text)] text-xs gap-1.5"
                >
                  <Edit2 className="w-3.5 h-3.5" />
                  Edit Plan Details & Limits
                </Button>
              </SpotlightCard>
            ))}
          </div>
        </div>
      )}

      {/* ======================================================== */}
      {/* ACTION MODALS */}
      {/* ======================================================== */}

      {/* EXTEND TRIAL MODAL */}
      {modalType === "extend_trial" && selectedGym && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/60 backdrop-blur-xs">
          <div className="bg-[var(--background)] border border-[var(--border)] rounded-2xl p-6 max-w-md w-full shadow-2xl space-y-4 text-[var(--text)]">
            <div className="flex items-center justify-between border-b border-[var(--border)] pb-3">
              <h3 className="font-bold text-base flex items-center gap-2 text-[var(--warning-foreground)]">
                <Clock className="w-5 h-5" />
                Give more trial days
              </h3>
              <button onClick={() => setModalType(null)} className="text-[var(--text-muted)] hover:text-[var(--text)]">
                <X className="w-4 h-4" />
              </button>
            </div>

            <p className="text-xs text-[var(--text)]">
              Adds days to the free trial and unlocks an inactive account: <strong className="text-[var(--text)]">{selectedGym.workspace_name}</strong>.
            </p>

            <form onSubmit={handleExtendTrialSubmit} className="space-y-4 text-xs">
              <div>
                <label className="block text-[var(--text-muted)] mb-1">Additional Days</label>
                <div className="grid grid-cols-4 gap-2">
                  {[7, 14, 30, 60].map((d) => (
                    <button
                      key={d}
                      type="button"
                      onClick={() => setTrialDays(d)}
                      className={`py-2 rounded-lg font-bold border transition ${
                        trialDays === d
                          ? "bg-[var(--warning-soft)] border-[var(--border)] text-[var(--warning-foreground)]"
                          : "bg-[var(--surface)] border-[var(--border)] text-[var(--text-muted)]"
                      }`}
                    >
                      +{d} Days
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <label className="block text-[var(--text-muted)] mb-1">Reason for Extension</label>
                <Input
                  value={actionReason}
                  onChange={(e) => setActionReason(e.target.value)}
                  placeholder="e.g. Granted by CEO for pilot onboarding"
                  className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  required
                />
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <Button type="button" variant="outline" onClick={() => setModalType(null)} className="text-xs">
                  Cancel
                </Button>
                <Button type="submit" disabled={actionLoading} className="bg-[var(--warning)] hover:bg-[var(--warning)] text-white text-xs">
                  {actionLoading ? "Applying..." : "Confirm Extension"}
                </Button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* CHANGE PLAN MODAL */}
      {modalType === "change_plan" && selectedGym && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/60 backdrop-blur-xs">
          <div role="dialog" aria-modal="true" aria-labelledby="change-plan-title"
            className="bg-[var(--background)] border border-[var(--border)] rounded-2xl p-6 max-w-md w-full max-h-full overflow-y-auto shadow-2xl space-y-4 text-[var(--text)]">
            <div className="flex items-center justify-between border-b border-[var(--border)] pb-3">
              <h3 id="change-plan-title" className="font-bold text-base">Change plan</h3>
              <button type="button" aria-label="Close" onClick={() => setModalType(null)} className="text-[var(--text-muted)] hover:text-[var(--text)]">
                <X className="w-4 h-4" />
              </button>
            </div>

            <p className="text-sm text-[var(--text)]">
              <strong>{selectedGym.workspace_name}</strong> is on{" "}
              {selectedGym.status === "trialing" ? "the free trial" : selectedGym.plan_name}
              {paidUntil ? `, paid until ${day(paidUntil)}` : selectedGym.status === "expired" ? ", which has ended" : ""}.
            </p>

            <form onSubmit={handleChangePlanSubmit} className="space-y-4 text-sm">
              <fieldset className="space-y-2">
                <legend className="mb-1 text-[var(--text-muted)]">New plan</legend>
                {PLANS.map((p) => (
                  <label key={p.code} className={`flex cursor-pointer items-start gap-3 rounded-lg border p-3 ${
                    targetPlanCode === p.code ? "border-[var(--primary)] bg-[var(--surface-secondary)]" : "border-[var(--border)] bg-[var(--surface)]"}`}>
                    <input type="radio" name="plan" value={p.code} checked={targetPlanCode === p.code}
                      onChange={() => setTargetPlanCode(p.code)} className="mt-1 accent-[var(--primary)]" />
                    <span className="min-w-0">
                      <span className="block font-semibold">{p.name}, {money(p.prices.INR[targetBillingCycle], "INR")} a {targetBillingCycle === "annual" ? "year" : "month"}</span>
                      <span className="block text-xs text-[var(--text-muted)]">
                        {size(p.limits.members, "members")}, {size(p.limits.trainers, "trainers")}, {size(p.limits.staff, "staff")}
                      </span>
                    </span>
                  </label>
                ))}
              </fieldset>

              <div>
                <label htmlFor="change-plan-cycle" className="block text-[var(--text-muted)] mb-1">Paid for</label>
                <select id="change-plan-cycle" value={targetBillingCycle} disabled={!!paidUntil && !addPeriod}
                  onChange={(e) => setTargetBillingCycle(e.target.value as PlanCycle)}
                  className="w-full bg-[var(--surface)] border border-[var(--border)] rounded-lg p-2.5 text-sm text-[var(--text)] disabled:opacity-60">
                  <option value="monthly">One month</option>
                  <option value="annual">One year</option>
                </select>
              </div>

              {paidUntil && (
                <label className="flex cursor-pointer items-start gap-2">
                  <input type="checkbox" checked={addPeriod} onChange={(e) => setAddPeriod(e.target.checked)} className="mt-1 accent-[var(--primary)]" />
                  <span>Add more paid time after {day(paidUntil)}</span>
                </label>
              )}

              <div>
                <label htmlFor="change-plan-reason" className="block text-[var(--text-muted)] mb-1">Reason</label>
                <Input id="change-plan-reason" value={actionReason} onChange={(e) => setActionReason(e.target.value)}
                  placeholder="For example: paid by bank transfer" minLength={3} maxLength={500} required
                  className="bg-[var(--surface)] border-[var(--border)] text-sm text-[var(--text)]" />
              </div>

              <p className="rounded-lg bg-[var(--surface-secondary)] p-3">
                {targetPlan?.name} starts now and runs until <strong>{day(newEnd)}</strong>. This takes no payment and makes no invoice.
              </p>
              {planError && <p role="alert" className="text-[var(--error-foreground)]">{planError}</p>}

              <div className="flex justify-end gap-2 pt-2">
                <Button type="button" variant="outline" onClick={() => setModalType(null)}>Cancel</Button>
                <Button type="submit" disabled={actionLoading} className="bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)]">
                  {actionLoading ? "Changing..." : "Change plan"}
                </Button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* COMPLIMENTARY ACCESS MODAL */}
      {modalType === "complimentary" && selectedGym && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/60 backdrop-blur-xs">
          <div className="bg-[var(--background)] border border-[var(--border)] rounded-2xl p-6 max-w-md w-full shadow-2xl space-y-4 text-[var(--text)]">
            <div className="flex items-center justify-between border-b border-[var(--border)] pb-3">
              <h3 className="font-bold text-base flex items-center gap-2 text-[var(--text)]">
                <Gift className="w-5 h-5" />
                Grant Complimentary Access
              </h3>
              <button onClick={() => setModalType(null)} className="text-[var(--text-muted)] hover:text-[var(--text)]">
                <X className="w-4 h-4" />
              </button>
            </div>

            <p className="text-xs text-[var(--text)]">
              Grant free complimentary access to <strong className="text-[var(--text)]">{selectedGym.workspace_name}</strong> without tampering billing ledger history.
            </p>

            <form onSubmit={handleComplimentarySubmit} className="space-y-4 text-xs">
              <div className="flex items-center gap-2 p-3 bg-[var(--surface)] rounded-xl border border-[var(--border)]">
                <input
                  type="checkbox"
                  id="compPerm"
                  checked={compPermanent}
                  onChange={(e) => setCompPermanent(e.target.checked)}
                  className="rounded border-[var(--border-strong)]"
                />
                <label htmlFor="compPerm" className="text-xs font-semibold text-[var(--text)]">
                  Grant Permanent Complimentary Access (until manually revoked)
                </label>
              </div>

              {!compPermanent && (
                <div>
                  <label className="block text-[var(--text-muted)] mb-1">Duration (Days)</label>
                  <Input
                    type="number"
                    value={compDays}
                    onChange={(e) => setCompDays(Number(e.target.value))}
                    min={1}
                    className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  />
                </div>
              )}

              <div>
                <label className="block text-[var(--text-muted)] mb-1">Reason</label>
                <Input
                  value={actionReason}
                  onChange={(e) => setActionReason(e.target.value)}
                  placeholder="e.g. VIP Partner sponsorship"
                  className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  required
                />
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <Button type="button" variant="outline" onClick={() => setModalType(null)} className="text-xs">
                  Cancel
                </Button>
                <Button type="submit" disabled={actionLoading} className="bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] text-xs">
                  {actionLoading ? "Granting..." : "Grant Access"}
                </Button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* OVERRIDES MODAL */}
      {modalType === "override" && selectedGym && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/60 backdrop-blur-xs">
          <div className="bg-[var(--background)] border border-[var(--border)] rounded-2xl p-6 max-w-md w-full shadow-2xl space-y-4 text-[var(--text)]">
            <div className="flex items-center justify-between border-b border-[var(--border)] pb-3">
              <h3 className="font-bold text-base flex items-center gap-2 text-[var(--text)]">
                <Sliders className="w-5 h-5" />
                Configure Tenant Resource Overrides
              </h3>
              <button onClick={() => setModalType(null)} className="text-[var(--text-muted)] hover:text-[var(--text)]">
                <X className="w-4 h-4" />
              </button>
            </div>

            <p className="text-xs text-[var(--text)]">
              Apply per-gym custom limits to <strong className="text-[var(--text)]">{selectedGym.workspace_name}</strong>. Leave empty to use plan defaults.
            </p>

            <form onSubmit={handleOverridesSubmit} className="space-y-4 text-xs">
              <div className="grid grid-cols-3 gap-3">
                <div>
                  <label className="block text-[var(--text-muted)] mb-1">Member Limit</label>
                  <Input
                    type="number"
                    value={customMemberLimit}
                    onChange={(e) => setCustomMemberLimit(e.target.value)}
                    placeholder="Plan default"
                    className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  />
                </div>
                <div>
                  <label className="block text-[var(--text-muted)] mb-1">Trainer Limit</label>
                  <Input
                    type="number"
                    value={customTrainerLimit}
                    onChange={(e) => setCustomTrainerLimit(e.target.value)}
                    placeholder="Plan default"
                    className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  />
                </div>
                <div>
                  <label className="block text-[var(--text-muted)] mb-1">Staff Limit</label>
                  <Input
                    type="number"
                    value={customStaffLimit}
                    onChange={(e) => setCustomStaffLimit(e.target.value)}
                    placeholder="Plan default"
                    className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  />
                </div>
              </div>

              <div>
                <label className="block text-[var(--text-muted)] mb-1">Reason</label>
                <Input
                  value={actionReason}
                  onChange={(e) => setActionReason(e.target.value)}
                  placeholder="e.g. Custom agreement addendum"
                  className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  required
                />
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <Button type="button" variant="outline" onClick={() => setModalType(null)} className="text-xs">
                  Cancel
                </Button>
                <Button type="submit" disabled={actionLoading} className="bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] text-xs">
                  {actionLoading ? "Saving..." : "Save Overrides"}
                </Button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* STATUS TOGGLE MODAL */}
      {modalType === "status" && selectedGym && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/60 backdrop-blur-xs">
          <div className="bg-[var(--background)] border border-[var(--border)] rounded-2xl p-6 max-w-md w-full shadow-2xl space-y-4 text-[var(--text)]">
            <div className="flex items-center justify-between border-b border-[var(--border)] pb-3">
              <h3 className="font-bold text-base flex items-center gap-2 text-[var(--error-foreground)]">
                <AlertTriangle className="w-5 h-5" />
                {statusAction === "suspended" ? "Suspend Subscription" : "Reactivate Subscription"}
              </h3>
              <button onClick={() => setModalType(null)} className="text-[var(--text-muted)] hover:text-[var(--text)]">
                <X className="w-4 h-4" />
              </button>
            </div>

            <p className="text-xs text-[var(--text)]">
              {statusAction === "suspended"
                ? `Suspending will block all feature and capacity operations for ${selectedGym.workspace_name}.`
                : `Reactivating will restore plan entitlements for ${selectedGym.workspace_name}.`}
            </p>

            <form onSubmit={handleStatusSubmit} className="space-y-4 text-xs">
              <div>
                <label className="block text-[var(--text-muted)] mb-1">Reason for Status Change</label>
                <Input
                  value={actionReason}
                  onChange={(e) => setActionReason(e.target.value)}
                  placeholder="Required administrative reason"
                  className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  required
                />
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <Button type="button" variant="outline" onClick={() => setModalType(null)} className="text-xs">
                  Cancel
                </Button>
                <Button
                  type="submit"
                  disabled={actionLoading}
                  className={`${
                    statusAction === "suspended" ? "bg-[#B00020] hover:bg-[#8F001A]" : "bg-[var(--primary)] hover:bg-[var(--primary-hover)]"
                  } text-[var(--text)] text-xs`}
                >
                  {actionLoading ? "Updating..." : `Confirm ${statusAction.toUpperCase()}`}
                </Button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* HISTORY / AUDIT MODAL */}
      {modalType === "history" && selectedGym && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/60 backdrop-blur-xs">
          <div className="bg-[var(--background)] border border-[var(--border)] rounded-2xl p-6 max-w-2xl w-full shadow-2xl space-y-4 text-[var(--text)] max-h-[85vh] flex flex-col">
            <div className="flex items-center justify-between border-b border-[var(--border)] pb-3">
              <h3 className="font-bold text-base flex items-center gap-2 text-[var(--text)]">
                <History className="w-5 h-5 text-[var(--success-foreground)]" />
                Subscription History & Audit Log — {selectedGym.workspace_name}
              </h3>
              <button onClick={() => setModalType(null)} className="text-[var(--text-muted)] hover:text-[var(--text)]">
                <X className="w-4 h-4" />
              </button>
            </div>

            <div className="flex-1 overflow-y-auto space-y-3 pr-2 text-xs">
              {detailedGymSub?.history?.length === 0 ? (
                <div className="py-8 text-center text-[var(--text-muted)]">No administrative changes recorded for this workspace.</div>
              ) : (
                detailedGymSub?.history?.map((log: any) => (
                  <div key={log.id} className="p-3 bg-[var(--surface)] rounded-xl border border-[var(--border)] space-y-1">
                    <div className="flex items-center justify-between font-mono text-xs text-[var(--text-muted)]">
                      <span className="font-bold text-[var(--success-foreground)] uppercase">{log.action}</span>
                      <span>{apiDate(log.created_at).toLocaleString()}</span>
                    </div>
                    <div className="text-[var(--text)] text-xs">{log.reason || "No reason specified"}</div>
                    <div className="text-xs text-[var(--text-muted)] font-mono">
                      {log.old_value && <span>Old: {log.old_value} </span>}
                      {log.new_value && <span className="text-[var(--text)]">New: {log.new_value}</span>}
                    </div>
                  </div>
                ))
              )}
            </div>

            <div className="flex justify-end pt-2 border-t border-[var(--border)]">
              <Button type="button" variant="outline" onClick={() => setModalType(null)} className="text-xs">
                Close
              </Button>
            </div>
          </div>
        </div>
      )}

      {/* EDIT PLAN MODAL */}
      {modalType === "edit_plan" && editingPlan && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/60 backdrop-blur-xs">
          <div className="bg-[var(--background)] border border-[var(--border)] rounded-2xl p-6 max-w-md w-full shadow-2xl space-y-4 text-[var(--text)]">
            <div className="flex items-center justify-between border-b border-[var(--border)] pb-3">
              <h3 className="font-bold text-base flex items-center gap-2 text-[var(--success-foreground)]">
                <Edit2 className="w-5 h-5" />
                Edit Plan: {editingPlan.name}
              </h3>
              <button onClick={() => setModalType(null)} className="text-[var(--text-muted)] hover:text-[var(--text)]">
                <X className="w-4 h-4" />
              </button>
            </div>

            <form onSubmit={handleEditPlanSubmit} className="space-y-3 text-xs">
              <div>
                <label className="block text-[var(--text-muted)] mb-1">Display Name</label>
                <Input
                  value={editingPlan.name}
                  onChange={(e) => setEditingPlan({ ...editingPlan, name: e.target.value })}
                  className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  required
                />
              </div>

              <p className="text-[var(--text-secondary)]">
                Prices are fixed here: ₹{editingPlan.monthly_price_inr} a month, ₹{editingPlan.annual_price_inr} a year. To give a gym a lower price, make a coupon.
              </p>

              <div className="grid grid-cols-3 gap-2">
                <div>
                  <label className="block text-[var(--text-muted)] mb-1">Member Limit</label>
                  <Input
                    type="number"
                    value={editingPlan.member_limit}
                    onChange={(e) => setEditingPlan({ ...editingPlan, member_limit: e.target.value })}
                    className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  />
                </div>
                <div>
                  <label className="block text-[var(--text-muted)] mb-1">Trainer Limit</label>
                  <Input
                    type="number"
                    value={editingPlan.trainer_limit}
                    onChange={(e) => setEditingPlan({ ...editingPlan, trainer_limit: e.target.value })}
                    className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  />
                </div>
                <div>
                  <label className="block text-[var(--text-muted)] mb-1">Staff Limit</label>
                  <Input
                    type="number"
                    value={editingPlan.staff_limit}
                    onChange={(e) => setEditingPlan({ ...editingPlan, staff_limit: e.target.value })}
                    className="bg-[var(--surface)] border-[var(--border)] text-xs text-[var(--text)]"
                  />
                </div>
              </div>

              <div className="flex items-center gap-2 pt-2">
                <input
                  type="checkbox"
                  id="planActive"
                  checked={editingPlan.is_active}
                  onChange={(e) => setEditingPlan({ ...editingPlan, is_active: e.target.checked })}
                  className="rounded border-[var(--border-strong)]"
                />
                <label htmlFor="planActive" className="text-[var(--text)]">
                  Active for new purchases
                </label>
              </div>

              <div className="flex justify-end gap-2 pt-3 border-t border-[var(--border)]">
                <Button type="button" variant="outline" onClick={() => setModalType(null)} className="text-xs">
                  Cancel
                </Button>
                <Button type="submit" disabled={actionLoading} className="bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] text-xs">
                  {actionLoading ? "Saving..." : "Save Plan Changes"}
                </Button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
