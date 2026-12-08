"use client";

import Link from "next/link";
import { useState } from "react";
import { Building2, CircleDollarSign, Handshake, LifeBuoy, ShoppingBag, UserCheck, Users, Wallet } from "lucide-react";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, DateRange, EmptyBlock, ErrorBlock, PageHeader, SkeletonRows, StatCard, TrendChart, fmtMoney, fmtNum, isoDaysAgo, useAsync,
} from "@/components/superadmin/kit";

type Overview = {
  range: { start: string; end: string };
  users: Record<string, number>;
  gyms: Record<string, number>;
  subscriptions: { total: number; active: number; trialing: number; expired: number; cancelled: number };
  revenue: { total: number; in_range: number; mrr: number };
  affiliate: { clicks_total: number; clicks_in_range: number; conversions: number; commission_total: number };
  shop: { products_listed: number; products_total: number };
  support: { total: number; open: number };
  charts: { registrations: { date: string; value: number }[]; active_users: { date: string; value: number }[]; new_gyms: { date: string; value: number }[] };
};
type Tasks = { total: number; tasks: { key: string; label: string; count: number; href: string; severity: string; items: { id: string; title: string }[] }[] };

export default function OverviewPage() {
  const [range, setRange] = useState({ start: isoDaysAgo(29), end: isoDaysAgo(0) });
  const ov = useAsync(() => sa.get<Overview>("/superadmin/control/overview", range), [range.start, range.end]);
  const tasks = useAsync(() => sa.get<Tasks>("/superadmin/control/tasks"), []);
  const d = ov.data;

  return (
    <div>
      <PageHeader title="Platform overview" description="Live numbers from the platform database. Change the date range to compare periods." actions={<DateRange start={range.start} end={range.end} onChange={(start, end) => setRange({ start, end })} />} />

      {ov.error ? (
        <ErrorBlock message={ov.error} onRetry={ov.reload} />
      ) : (
        <>
          <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
            <StatCard loading={ov.loading && !d} label="Total users" value={fmtNum(d?.users.total)} hint={`${fmtNum(d?.users.new_in_range)} new in range`} icon={<Users className="h-4 w-4" />} />
            <StatCard loading={ov.loading && !d} label="Active (30 days)" value={fmtNum(d?.users.active_30d)} hint={`${fmtNum(d?.users.inactive_30d)} inactive`} icon={<UserCheck className="h-4 w-4" />} />
            <StatCard loading={ov.loading && !d} label="Gyms" value={fmtNum(d?.gyms.total)} hint={`${fmtNum(d?.gyms.active)} active · ${fmtNum(d?.gyms.suspended)} suspended`} icon={<Building2 className="h-4 w-4" />} />
            <StatCard loading={ov.loading && !d} label="Gym owners" value={fmtNum(d?.users.gym_owners)} hint={`${fmtNum(d?.users.individual)} independent users`} icon={<Users className="h-4 w-4" />} />
            <StatCard loading={ov.loading && !d} label="Active subscriptions" value={fmtNum(d?.subscriptions.active)} hint={`${fmtNum(d?.subscriptions.trialing)} trialing · ${fmtNum(d?.subscriptions.expired)} expired`} icon={<Wallet className="h-4 w-4" />} />
            <StatCard loading={ov.loading && !d} label="Revenue in range" value={fmtMoney(d?.revenue.in_range)} hint={`${fmtMoney(d?.revenue.total)} all time`} icon={<CircleDollarSign className="h-4 w-4" />} />
            <StatCard loading={ov.loading && !d} label="MRR" value={fmtMoney(d?.revenue.mrr)} hint={`${fmtNum(d?.subscriptions.cancelled)} cancelled`} icon={<CircleDollarSign className="h-4 w-4" />} />
            <StatCard loading={ov.loading && !d} label="Open tickets" value={fmtNum(d?.support.open)} hint={`${fmtNum(d?.support.total)} total`} icon={<LifeBuoy className="h-4 w-4" />} />
          </div>

          <div className="mt-3 grid grid-cols-2 gap-3 lg:grid-cols-4">
            <StatCard loading={ov.loading && !d} label="New today" value={fmtNum(d?.users.new_today)} hint={`${fmtNum(d?.users.new_this_week)} this week`} />
            <StatCard loading={ov.loading && !d} label="New this month" value={fmtNum(d?.users.new_this_month)} hint={`${fmtNum(d?.users.deleted)} deleted accounts`} />
            <StatCard loading={ov.loading && !d} label="Shop products live" value={fmtNum(d?.shop.products_listed)} hint={`${fmtNum(d?.shop.products_total)} total`} icon={<ShoppingBag className="h-4 w-4" />} />
            <StatCard loading={ov.loading && !d} label="Affiliate clicks" value={fmtNum(d?.affiliate.clicks_in_range)} hint={`${fmtNum(d?.affiliate.conversions)} conversions · ${fmtMoney(d?.affiliate.commission_total)}`} icon={<Handshake className="h-4 w-4" />} />
          </div>

          <div className="mt-6 grid gap-4 lg:grid-cols-2">
            <Card title="New registrations">{ov.loading && !d ? <SkeletonRows rows={4} /> : <TrendChart data={d?.charts.registrations ?? []} />}</Card>
            <Card title="Active users per day">{ov.loading && !d ? <SkeletonRows rows={4} /> : <TrendChart data={d?.charts.active_users ?? []} color="var(--success)" />}</Card>
            <Card title="New gyms">{ov.loading && !d ? <SkeletonRows rows={4} /> : <TrendChart data={d?.charts.new_gyms ?? []} color="var(--info)" />}</Card>

            <Card title="Task center" actions={tasks.data ? <Badge tone={tasks.data.total ? "warning" : "success"}>{tasks.data.total} waiting</Badge> : undefined}>
              {tasks.error ? (
                <ErrorBlock message={tasks.error} onRetry={tasks.reload} />
              ) : tasks.loading && !tasks.data ? (
                <SkeletonRows rows={4} />
              ) : !tasks.data?.tasks.length ? (
                <EmptyBlock title="Nothing needs your attention" />
              ) : (
                <ul className="divide-y divide-[var(--border)]">
                  {tasks.data.tasks.map((t) => (
                    <li key={t.key}>
                      <Link href={t.href} className="flex items-center justify-between gap-3 py-2.5 hover:text-[var(--primary-dark)]">
                        <span className="text-sm">{t.label}</span>
                        <Badge tone={t.count === 0 ? "success" : t.severity === "high" ? "error" : "warning"}>{t.count}</Badge>
                      </Link>
                      {t.items.length > 0 && <p className="pb-2 text-xs text-[var(--text-muted)] truncate">{t.items.map((i) => i.title).join(" · ")}</p>}
                    </li>
                  ))}
                </ul>
              )}
            </Card>
          </div>
        </>
      )}
    </div>
  );
}
