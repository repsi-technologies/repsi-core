"use client";

import { useState } from "react";
import { Download } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import {
  BarsChart, Card, DateRange, ErrorBlock, PageHeader, SkeletonRows, StatCard, TrendChart, fmtMoney, fmtNum, isoDaysAgo, useAdmin, useAsync, useToast,
} from "@/components/superadmin/kit";

type Analytics = {
  active_users: { dau: number; wau: number; mau: number; stickiness_pct: number; series: { date: string; value: number }[] };
  registrations: { total: number; series: { date: string; value: number }[] };
  engagement: { active_in_range: number; total_users: number; engagement_rate_pct: number; workouts_in_range: number; workouts_series: { date: string; value: number }[] };
  retention: { cohort: string; users: number; d1: number; d7: number; d30: number }[];
  gym_growth: { new_in_range: number; total: number; series: { date: string; value: number }[] };
  subscription_conversion: { trials_started: number; converted: number; conversion_pct: number; paid_now: number };
  revenue_trend: { month: string; collected: number; payments: number; failed_payments: number }[];
  affiliate: { clicks: number; conversions: number; commission_total: number; series: { date: string; value: number }[]; top_products: { title: string; merchant: string; clicks: number }[] };
  features: { feature: string; users: number; events: number }[];
  churn: { ended_in_range: number; paid_now: number; churn_rate_pct: number };
  inactive: Record<string, number>;
};

export default function AnalyticsPage() {
  const [range, setRange] = useState({ start: isoDaysAgo(29), end: isoDaysAgo(0) });
  const { can } = useAdmin();
  const toast = useToast();
  const [busy, setBusy] = useState<string | null>(null);
  const q = useAsync(() => sa.get<Analytics>("/superadmin/control/analytics", range), [range.start, range.end]);
  const d = q.data;

  const exportAs = async (format: "csv" | "xlsx") => {
    setBusy(format);
    try {
      await sa.download("/superadmin/control/analytics/export", { ...range, format }, `repsi-analytics.${format}`);
      toast.success(`Analytics exported as ${format.toUpperCase()}`);
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Export failed");
    } finally {
      setBusy(null);
    }
  };

  return (
    <div>
      <PageHeader
        title="Analytics"
        description="Engagement, retention, growth and revenue, calculated from sign-in, workout and payment records."
        actions={
          <>
            <DateRange start={range.start} end={range.end} onChange={(start, end) => setRange({ start, end })} />
            {can("analytics.export") && (
              <>
                <Button size="sm" variant="secondary" loading={busy === "csv"} onClick={() => exportAs("csv")}><Download /> CSV</Button>
                <Button size="sm" variant="secondary" loading={busy === "xlsx"} onClick={() => exportAs("xlsx")}><Download /> Excel</Button>
              </>
            )}
          </>
        }
      />
      {q.error ? (
        <ErrorBlock message={q.error} onRetry={q.reload} />
      ) : (
        <>
          <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
            <StatCard loading={q.loading && !d} label="DAU / WAU / MAU" value={d ? `${fmtNum(d.active_users.dau)} / ${fmtNum(d.active_users.wau)} / ${fmtNum(d.active_users.mau)}` : ""} hint={`Stickiness ${d?.active_users.stickiness_pct ?? 0}%`} />
            <StatCard loading={q.loading && !d} label="Engagement rate" value={`${d?.engagement.engagement_rate_pct ?? 0}%`} hint={`${fmtNum(d?.engagement.active_in_range)} of ${fmtNum(d?.engagement.total_users)} users active`} />
            <StatCard loading={q.loading && !d} label="Trial conversion" value={`${d?.subscription_conversion.conversion_pct ?? 0}%`} hint={`${fmtNum(d?.subscription_conversion.converted)} of ${fmtNum(d?.subscription_conversion.trials_started)} trials`} />
            <StatCard loading={q.loading && !d} label="Churn" value={`${d?.churn.churn_rate_pct ?? 0}%`} hint={`${fmtNum(d?.churn.ended_in_range)} ended · ${fmtNum(d?.churn.paid_now)} paying`} />
          </div>

          <div className="mt-6 grid gap-4 lg:grid-cols-2">
            <Card title="Daily active users">{q.loading && !d ? <SkeletonRows rows={4} /> : <TrendChart data={d?.active_users.series ?? []} />}</Card>
            <Card title={`Registrations (${fmtNum(d?.registrations.total)})`}>{q.loading && !d ? <SkeletonRows rows={4} /> : <TrendChart data={d?.registrations.series ?? []} color="var(--success)" />}</Card>
            <Card title={`Workouts logged (${fmtNum(d?.engagement.workouts_in_range)})`}>{q.loading && !d ? <SkeletonRows rows={4} /> : <TrendChart data={d?.engagement.workouts_series ?? []} color="var(--info)" />}</Card>
            <Card title={`Gym growth (${fmtNum(d?.gym_growth.new_in_range)} new)`}>{q.loading && !d ? <SkeletonRows rows={4} /> : <TrendChart data={d?.gym_growth.series ?? []} color="var(--warning)" />}</Card>
            <Card title="Revenue by month">{q.loading && !d ? <SkeletonRows rows={4} /> : <BarsChart data={d?.revenue_trend ?? []} x="month" y="collected" format={(v) => fmtMoney(v)} />}</Card>
            <Card title="Feature usage (events)">{q.loading && !d ? <SkeletonRows rows={4} /> : <BarsChart data={d?.features ?? []} x="feature" y="events" />}</Card>
          </div>

          <div className="mt-4 grid gap-4 lg:grid-cols-2">
            <Card title="Retention by sign-up week">
              {!d?.retention.length ? <p className="text-sm text-[var(--text-muted)]">No cohorts in this range.</p> : (
                <div className="overflow-x-auto">
                  <table className="w-full text-[13px]">
                    <thead className="text-xs text-[var(--text-secondary)]"><tr><th className="py-1 text-left">Cohort</th><th>Users</th><th>Day 1</th><th>Day 7</th><th>Day 30</th></tr></thead>
                    <tbody>
                      {d.retention.map((c) => (
                        <tr key={c.cohort} className="border-t border-[var(--border)] text-center tabular-nums">
                          <td className="py-1.5 text-left">{c.cohort}</td><td>{fmtNum(c.users)}</td><td>{c.d1}%</td><td>{c.d7}%</td><td>{c.d30}%</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </Card>
            <Card title="Affiliate performance">
              <p className="mb-2 text-sm text-[var(--text-secondary)]">{fmtNum(d?.affiliate.clicks)} clicks · {fmtNum(d?.affiliate.conversions)} conversions · {fmtMoney(d?.affiliate.commission_total)} commission</p>
              <ul className="divide-y divide-[var(--border)] text-sm">
                {(d?.affiliate.top_products ?? []).map((p) => (
                  <li key={p.title} className="flex justify-between py-1.5"><span>{p.title} <span className="text-[var(--text-muted)]">· {p.merchant}</span></span><span className="tabular-nums">{fmtNum(p.clicks)}</span></li>
                ))}
                {!d?.affiliate.top_products.length && <li className="py-2 text-[var(--text-muted)]">No clicks in this range.</li>}
              </ul>
            </Card>
          </div>
          <p className="mt-4 text-xs text-[var(--text-muted)]">
            Inactive users: {fmtNum(d?.inactive.inactive_7)} (7d+) · {fmtNum(d?.inactive.inactive_30)} (30d+) · {fmtNum(d?.inactive.inactive_90)} (90d+).
          </p>
        </>
      )}
    </div>
  );
}
