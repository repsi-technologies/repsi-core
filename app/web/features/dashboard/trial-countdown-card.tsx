"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import {
  Clock,
  AlertTriangle,
  CheckCircle2,
  AlertCircle,
  ArrowRight,
  ShieldCheck,
  CreditCard,
  Lock,
  Sparkles,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { repsiApi } from "@/lib/api";
import { useTranslation, richText } from "@/lib/i18n";

export interface TrialStatusData {
  workspace_id: string;
  status: string;
  is_trial: boolean;
  is_expired: boolean;
  is_paid: boolean;
  trial_started_at: string;
  trial_ends_at: string;
  trial_converted_at?: string | null;
  total_trial_days: number;
  days_remaining: number;
  hours_remaining: number;
  progress_pct: number;
  trial_state:
    | "active"
    | "reminder_7d"
    | "reminder_3d"
    | "warning_1d"
    | "hours_remaining"
    | "expired"
    | "paid"
    | "payment_pending"
    | "suspended";
  plan_code: string;
  plan_name: string;
  member_limit: number;
  is_complimentary: boolean;
  can_upgrade: boolean;
  server_time_utc: string;
}

export function TrialCountdownCard({
  workspace,
  initialData,
}: {
  workspace: string;
  initialData?: TrialStatusData | null;
}) {
  const { t } = useTranslation();
  const [data, setData] = useState<TrialStatusData | null>(initialData || null);
  const [loading, setLoading] = useState<boolean>(!initialData);
  const [currentTime, setCurrentTime] = useState<number>(0);

  useEffect(() => {
    let isMounted = true;
    async function loadStatus() {
      try {
        const res = await repsiApi.getTrialStatus(workspace);
        if (isMounted) {
          setData(res);
          setLoading(false);
        }
      } catch (err) {
        console.warn("Trial status load note:", err);
        if (isMounted) setLoading(false);
      }
    }

    setCurrentTime(Date.now());
    loadStatus();
    // Live polling every 60s for real-time status transitions
    const pollInterval = setInterval(loadStatus, 60_000);
    // 1-second ticker for smooth sub-hour countdown
    const ticker = setInterval(() => setCurrentTime(Date.now()), 1000);

    return () => {
      isMounted = false;
      clearInterval(pollInterval);
      clearInterval(ticker);
    };
  }, [workspace]);

  // Derived real-time countdown calculation
  const computedTiming = (() => {
    if (!data?.trial_ends_at) return { days: 0, hours: 0, minutes: 0, seconds: 0, isElapsed: false };

    const endMs = new Date(data.trial_ends_at).getTime();
    const diffMs = endMs - currentTime;

    if (diffMs <= 0) {
      return { days: 0, hours: 0, minutes: 0, seconds: 0, isElapsed: true };
    }

    const totalSeconds = Math.floor(diffMs / 1000);
    const days = Math.floor(totalSeconds / 86400);
    const hours = Math.floor((totalSeconds % 86400) / 3600);
    const minutes = Math.floor((totalSeconds % 3600) / 60);
    const seconds = totalSeconds % 60;

    return { days, hours, minutes, seconds, isElapsed: false };
  })();

  if (loading || !data) {
    return null;
  }

  // Active Paid Subscription View
  if (data.is_paid && !data.is_trial) {
    return (
      <div className="rounded-2xl border border-[var(--success)]/20 bg-gradient-to-r from-[var(--success-soft)]/40 via-[var(--surface)] to-[var(--success-soft)]/40 p-4 sm:p-5 shadow-xs">
        <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-emerald-500/15 text-emerald-600 dark:text-emerald-400 flex items-center justify-center font-bold">
              <CheckCircle2 className="w-5 h-5" />
            </div>
            <div>
              <div className="flex items-center gap-2">
                <span className="text-xs font-bold uppercase tracking-wider text-emerald-700 dark:text-emerald-400">
                  {t("dashboard.plan_nameplan_active", undefined, { plan_name: data.plan_name })}</span>
                <span className="text-[10px] bg-emerald-500/20 text-emerald-800 dark:text-emerald-300 font-semibold px-2 py-0.5 rounded-full">
                  {t("dashboard.subscription_live")}
                </span>
              </div>
              <p className="text-xs text-[var(--text-muted)] dark:text-[#94a3b8] mt-0.5">
                {t("dashboard.up_to")}{" "}{data.member_limit === -1 ? t("dashboard.unlimited") : data.member_limit} {t("dashboard.members_included")}
              </p>
            </div>
          </div>
          <Link href={`/${workspace}/settings/billing`}>
            <Button
              variant="outline"
              size="sm"
              className="border-[var(--success)]/30 text-[var(--success-foreground)] hover:bg-[var(--success-soft)] rounded-xl font-semibold text-xs"
            >
              {richText(t("dashboard.creditcardmanage_billing"), { creditcard: <CreditCard className="w-3.5 h-3.5 mr-1.5" /> })}</Button>
          </Link>
        </div>
      </div>
    );
  }

  // Expired Trial View
  if (data.is_expired || computedTiming.isElapsed) {
    return (
      <div className="rounded-2xl border-2 border-[var(--error)]/40 bg-gradient-to-r from-[var(--error-soft)] via-[var(--surface)] to-[var(--error-soft)] dark:from-[var(--background)] dark:via-[var(--surface)] dark:to-[var(--background)] p-5 sm:p-6 shadow-md">
        <div className="flex flex-col md:flex-row items-start md:items-center justify-between gap-5">
          <div className="flex items-start gap-4">
            <div className="w-12 h-12 rounded-2xl bg-[var(--error-soft)] text-[var(--error-foreground)] flex items-center justify-center shrink-0">
              <AlertCircle className="w-6 h-6 stroke-[2.5]" />
            </div>
            <div className="space-y-1">
              <div className="flex items-center gap-2">
                <span className="text-[11px] font-black uppercase tracking-wider text-[var(--error-foreground)] bg-[var(--error-soft)] px-2.5 py-0.5 rounded-md">
                  {t("dashboard.14_day_free_trial_ended")}
                </span>
                <span className="text-xs text-[var(--text-muted)]">
                  {t("dashboard.expired_on_tolocaledatestring", undefined, { toLocaleDateString: new Date(data.trial_ends_at).toLocaleDateString() })}</span>
              </div>
              <h3 className="text-lg font-black text-[var(--text)]">
                {t("dashboard.your_free_trial_has_ended_choose")}
              </h3>
              <p className="text-xs sm:text-sm text-[var(--text-secondary)] max-w-xl">
                {t("dashboard.your_gym_records_members_and_payment")}
              </p>
            </div>
          </div>

          <div className="flex flex-col sm:flex-row gap-2.5 w-full md:w-auto shrink-0">
            <Link href={`/${workspace}/settings/billing`}>
              <Button className="w-full sm:w-auto bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] font-bold text-xs h-12 px-5 rounded-xl shadow-sm gap-1.5 cursor-pointer">
                <span>{t("dashboard.view_plans_upgrade")}</span>
                <ArrowRight className="w-4 h-4" />
              </Button>
            </Link>
          </div>
        </div>
      </div>
    );
  }

  // Active Trial: Style configurations based on days/hours remaining
  const isLastDay = computedTiming.days === 0;
  const isThreeDaysOrLess = computedTiming.days <= 3;
  const isSevenDaysOrLess = computedTiming.days <= 7;

  // Theme configuration for the contextual trial banner
  const displayDays = data.trial_ends_at
    ? Math.max(computedTiming.days, Math.ceil((new Date(data.trial_ends_at).getTime() - currentTime) / 86400000))
    : data.days_remaining;
  let theme = {
    border: "border-[var(--success)]/30",
    bg: "bg-gradient-to-r from-[var(--success-soft)] via-[var(--surface)] to-[var(--success-soft)] dark:from-[var(--background)] dark:via-[var(--surface)] dark:to-[var(--background)]",
    badgeBg: "bg-[var(--success-soft)] text-[var(--success-foreground)] border border-[var(--success)]/25",
    accent: "text-[var(--success-foreground)]",
    progress: "bg-[var(--success)]",
    btn: "bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)]",
    icon: <Sparkles className="w-5 h-5 text-[var(--success-foreground)]" />,
    heading: `${displayDays} ${displayDays === 1 ? "day" : "days"} remaining in your 14-day free trial`,
    message: t("dashboard.explore_member_management_qr_attendance_trainer"),
  };

  if (isLastDay) {
    theme = {
      border: "border-[var(--warning)]/40",
      bg: "bg-gradient-to-r from-[var(--warning-soft)] via-[var(--surface)] to-[var(--warning-soft)] dark:from-[var(--background)] dark:via-[var(--surface)] dark:to-[var(--background)]",
      badgeBg: "bg-[var(--warning-soft)] text-[var(--warning-foreground)] border border-[var(--warning)]/30",
      accent: "text-[var(--warning-foreground)]",
      progress: "bg-[var(--warning)]",
      btn: "bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)]",
      icon: <Clock className="w-5 h-5 text-[var(--warning-foreground)] animate-spin" />,
      heading: t("dashboard.trial_expires_today_hoursh_minutesm_remaining", undefined, { hours: computedTiming.hours, minutes: computedTiming.minutes }),
      message: t("dashboard.your_free_trial_ends_in_less"),
    };
  } else if (isThreeDaysOrLess) {
    theme = {
      border: "border-[var(--warning)]/40",
      bg: "bg-gradient-to-r from-[var(--warning-soft)] via-[var(--surface)] to-[var(--warning-soft)] dark:from-[var(--background)] dark:via-[var(--surface)] dark:to-[var(--background)]",
      badgeBg: "bg-[var(--warning-soft)] text-[var(--warning-foreground)] border border-[var(--warning)]/30",
      accent: "text-[var(--warning-foreground)]",
      progress: "bg-[var(--warning)]",
      btn: "bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)]",
      icon: <AlertTriangle className="w-5 h-5 text-[var(--warning-foreground)]" />,
      heading: t("dashboard.days_days_remaining_time_to_choose", undefined, { days: computedTiming.days }),
      message: t("dashboard.lock_in_your_plan_to_keep"),
    };
  } else if (isSevenDaysOrLess) {
    theme = {
      border: "border-[var(--warning)]/30",
      bg: "bg-gradient-to-r from-[var(--warning-soft)] via-[var(--surface)] to-[var(--warning-soft)] dark:from-[var(--background)] dark:via-[var(--surface)] dark:to-[var(--background)]",
      badgeBg: "bg-[var(--warning-soft)] text-[var(--warning-foreground)] border border-[var(--warning)]/25",
      accent: "text-[var(--warning-foreground)]",
      progress: "bg-[var(--warning)]",
      btn: "bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)]",
      icon: <Clock className="w-5 h-5 text-[var(--warning-foreground)]" />,
      heading: t("dashboard.you_are_halfway_through_your_14", undefined, { days: computedTiming.days }),
      message: t("dashboard.test_out_trainer_assignments_public_website"),
    };
  }

  const formattedExpiry = new Date(data.trial_ends_at).toLocaleString("en-IN", {
    dateStyle: "medium",
    timeStyle: "short",
  });

  return (
    <div className={`rounded-2xl border-2 ${theme.border} ${theme.bg} p-4 sm:p-6 shadow-sm transition-all`}>
      <div className="flex flex-col lg:flex-row items-start lg:items-center justify-between gap-5">
        <div className="space-y-2.5 max-w-2xl">
          <div className="flex flex-wrap items-center gap-2">
            <span className={`text-[11px] font-bold uppercase tracking-wider px-2.5 py-0.5 rounded-md ${theme.badgeBg}`}>
              {t("dashboard.14_day_free_trial_plan_nametier", undefined, { plan_name: data.plan_name })}</span>
            <span className="text-[11px] font-medium text-[var(--text-muted)] dark:text-[#94a3b8] flex items-center gap-1">
              {richText(t("dashboard.clockexpires_formattedexpiry"), { clock: <Clock className="w-3 h-3" />, formattedExpiry })}</span>
          </div>

          <div className="space-y-1">
            <h3 className="text-xl sm:text-2xl font-black text-[var(--text)] dark:text-white tracking-tight flex items-center gap-2">
              {theme.heading}
            </h3>
            <p className="text-xs sm:text-sm text-[var(--text-secondary)] font-medium">
              {theme.message}
            </p>
          </div>

          {/* Trial Progress Bar */}
          <div className="space-y-1.5 pt-1">
            <div className="flex items-center justify-between text-[11px] font-semibold text-[var(--text-muted)] dark:text-[#94a3b8]">
              <span>{t("dashboard.trial_consumption")}</span>
              <span>{t("dashboard.math_completed", undefined, { Math: Math.round(data.progress_pct) })}</span>
            </div>
            <div className="w-full h-2.5 rounded-full bg-[var(--surface-secondary)] overflow-hidden">
              <div
                className={`h-full ${theme.progress} rounded-full transition-all duration-700`}
                style={{ width: `${Math.min(100, Math.max(0, data.progress_pct))}%` }}
              />
            </div>
          </div>
        </div>

        {/* CTA Actions */}
        <div className="flex flex-col sm:flex-row lg:flex-col gap-2.5 w-full lg:w-auto shrink-0 pt-2 lg:pt-0">
          <Link href={`/${workspace}/settings/billing`}>
            <Button className={`w-full ${theme.btn} font-bold text-xs h-10 px-5 rounded-xl shadow-sm cursor-pointer gap-1.5`}>
              <CreditCard className="w-3.5 h-3.5" />
              <span>{t("dashboard.view_plans_upgrade")}</span>
              <ArrowRight className="w-3.5 h-3.5" />
            </Button>
          </Link>
          <div className="flex items-center justify-center gap-1 text-[11px] text-[var(--text-muted)] dark:text-[#94a3b8] font-medium">
            <ShieldCheck className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400" />
            <span>{t("dashboard.no_credit_card_required_for_trial")}</span>
          </div>
        </div>
      </div>
    </div>
  );
}
