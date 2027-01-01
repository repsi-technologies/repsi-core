"use client";

import Link from "next/link";
import { useState } from "react";
import { ArrowRight, Bell, BrainCircuit, Building2, CircleCheck, CircleDollarSign, Handshake, LifeBuoy, MousePointerClick, Newspaper, Plus, Send, ShoppingBag, UserCheck, Users, Wallet } from "lucide-react";
import { Button } from "@/components/ui/button";
import { GymsToCallList, type GymsToCall } from "@/components/superadmin/gyms-to-call";
import { sa } from "@/lib/superadmin-api";
import {
  Badge, Card, DateRange, EmptyBlock, ErrorBlock, PageHeader, SkeletonRows, StatCard, TrendChart, fmtMoney, fmtNum, fmtPaise, isoDaysAgo, timeAgo, useAdmin, useAsync,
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

type CostsSummary = {
  gemini: { month_inr: number; month_budget_inr: number };
  wallet: { configured: boolean; balance_inr: number | null; checked_at: string | null; low: boolean };
  messages: { sent: number; failed: number };
  site: { visits: number; visitors: number };
};

const QUICK = [
  { label: "Write a blog post", href: "/superadmin/blog/new", icon: Newspaper, perm: "content.write" },
  { label: "Send a notification", href: "/superadmin/notifications", icon: Bell, perm: "comms.send" },
  { label: "Add shop products", href: "/superadmin/shop", icon: Plus, perm: "shop.write" },
];

export default function OverviewPage() {
  const { can } = useAdmin();
  const seesGyms = can("gyms.read");
  const [range, setRange] = useState({ start: isoDaysAgo(29), end: isoDaysAgo(0) });
  const ov = useAsync(() => sa.get<Overview>("/superadmin/control/overview", range), [range.start, range.end]);
  const tasks = useAsync(() => sa.get<Tasks>("/superadmin/control/tasks"), []);
  const calls = useAsync(async () => (seesGyms ? sa.get<GymsToCall>("/superadmin/control/gyms-to-call", { limit: 5 }) : null), [seesGyms]);
  const seesCosts = can("analytics.read");
  const costs = useAsync(async () => (seesCosts ? sa.get<CostsSummary>("/superadmin/control/costs/summary", range) : null), [seesCosts, range.start, range.end]);
  const c = costs.data;
  const d = ov.data;
  const waiting = (tasks.data?.tasks ?? []).filter((t) => t.count > 0).sort((a, b) => Number(b.severity === "high") - Number(a.severity === "high") || b.count - a.count);

  return (
    <div>
      <PageHeader title="Home" description="What needs you today, then how Repsi is doing." actions={<>{QUICK.filter((x) => can(x.perm)).map((x) => <Button key={x.href} size="sm" variant="outline" asChild><Link href={x.href}><x.icon /> {x.label}</Link></Button>)}</>} />

      <div className={`mb-8 grid gap-4 ${seesGyms ? "lg:grid-cols-2" : ""}`}>
        <Card title="Needs you" actions={waiting.length ? <Badge tone="warning">{fmtNum(tasks.data?.total)} waiting</Badge> : undefined}>
          {tasks.error ? <ErrorBlock message={tasks.error} onRetry={tasks.reload} /> : !tasks.data ? <SkeletonRows rows={4} /> : !waiting.length ? (
            <p className="flex items-center gap-2 py-4 text-sm text-[var(--text-secondary)]"><CircleCheck className="h-5 w-5 text-[var(--success)]" /> Nothing is waiting for you.</p>
          ) : (
            <ul className="divide-y divide-[var(--border)]">
              {waiting.map((t) => (
                <li key={t.key}>
                  <Link href={t.href} className="group flex items-center gap-3 py-3">
                    <span className={`min-w-9 rounded-md px-2 py-1 text-center text-sm font-bold tabular-nums ${t.severity === "high" ? "bg-[var(--error-soft)] text-[var(--error)]" : "bg-[var(--primary-soft)] text-[var(--primary-dark)]"}`}>{t.count}</span>
                    <span className="min-w-0 flex-1"><span className="block text-sm font-medium group-hover:underline">{t.label}</span>{t.items.length > 0 && <span className="block truncate text-xs text-[var(--text-muted)]">{t.items.map((i) => i.title).join(" · ")}</span>}</span>
                    <ArrowRight className="h-4 w-4 shrink-0 text-[var(--text-muted)]" />
                  </Link>
                </li>
              ))}
            </ul>
          )}
        </Card>
        {seesGyms && (
          <Card title="Gyms to call" actions={calls.data && calls.data.total > 0 ? <Link href="/superadmin/gyms-to-call" className="text-xs font-medium text-[var(--primary-dark)] hover:underline">See all {calls.data.total}</Link> : undefined}>
            {calls.error ? <ErrorBlock message={calls.error} onRetry={calls.reload} /> : !calls.data ? <SkeletonRows rows={4} /> : calls.data.items.length ? <GymsToCallList items={calls.data.items} /> : <EmptyBlock title="Every gym looks fine" />}
          </Card>
        )}
      </div>

      <div className="mb-3 flex flex-wrap items-center justify-between gap-3">
        <h2 className="text-lg font-semibold">How Repsi is doing</h2>
        <DateRange start={range.start} end={range.end} onChange={(start, end) => setRange({ start, end })} />
      </div>
      {seesCosts && (
        <div className="mb-3">
          {costs.error ? <ErrorBlock message={costs.error} onRetry={costs.reload} /> : (
            <Link href="/superadmin/costs" aria-label="Costs and traffic" className="grid grid-cols-2 gap-3 rounded-lg lg:grid-cols-4">
              <StatCard loading={!c} label="Gemini this month" value={fmtPaise(c?.gemini.month_inr)} hint={`of your ${fmtPaise(c?.gemini.month_budget_inr)} limit`} icon={<BrainCircuit className="h-4 w-4" />} />
              <StatCard loading={!c} label="Fast2SMS wallet" value={fmtPaise(c?.wallet.balance_inr)} hint={!c?.wallet.configured ? "Not connected" : !c.wallet.checked_at ? "Not checked yet" : c.wallet.low ? "Low, top it up" : `Checked ${timeAgo(c.wallet.checked_at).toLowerCase()}`} icon={<Wallet className="h-4 w-4" />} />
              <StatCard loading={!c} label="Messages sent" value={fmtNum(c?.messages.sent)} hint={`${fmtNum(c?.messages.failed)} failed`} icon={<Send className="h-4 w-4" />} />
              <StatCard loading={!c} label="Visitors on repsi.app" value={fmtNum(c?.site.visitors)} hint={`${fmtNum(c?.site.visits)} pages opened`} icon={<MousePointerClick className="h-4 w-4" />} />
            </Link>
          )}
        </div>
      )}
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
            <StatCard loading={ov.loading && !d} label="Monthly recurring revenue" value={fmtMoney(d?.revenue.mrr)} hint={`${fmtNum(d?.subscriptions.cancelled)} cancelled`} icon={<CircleDollarSign className="h-4 w-4" />} />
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
          </div>
        </>
      )}
    </div>
  );
}
