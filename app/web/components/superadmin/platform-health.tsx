"use client";

import { useState } from "react";
import { RefreshCw } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import { Badge, Card, ErrorBlock, SkeletonRows, StatCard, StatusBadge, fmtDateTime, fmtNum, useAsync } from "@/components/superadmin/kit";

type Health = {
  checked_at: string;
  api: { uptime_seconds: number; requests_since_start: number; error_rate_pct: number; avg_latency_ms: number | null; slow_requests: number; note: string };
  database: { status: string; latency_ms: number | null; error: string | null };
  jobs: { name: string; last_run?: string; runs_24h: number; failed_24h: number }[];
  email: { configured: boolean; last_24h: Record<string, number>; delivery_rate_pct: number | null };
  push: { configured: boolean };
  host: { python: string; cpus?: number; load_average: number[] | null; disk_total_gb: number; disk_free_gb: number };
};

const dur = (s: number) => (s < 3600 ? `${Math.floor(s / 60)} min` : s < 86400 ? `${(s / 3600).toFixed(1)} h` : `${(s / 86400).toFixed(1)} d`);

type Payments = { configured: boolean; environment: string | null; working: boolean | null; last_tried_at: string | null; reason: string | null; message?: string };

/** Whether gyms can pay for Repsi online, from the last time a payment page was opened. */
export function OnlinePayments() {
  const q = useAsync(() => sa.get<Payments>("/superadmin/system/payments"), []);
  const [checked, setChecked] = useState<Payments | null>(null);
  const [busy, setBusy] = useState(false);
  const [problem, setProblem] = useState("");
  const p = checked ?? q.data;
  const check = async () => {
    setBusy(true);
    setProblem("");
    try {
      setChecked(await sa.post<Payments>("/superadmin/system/payments/check"));
    } catch (e) {
      setProblem(e instanceof Error ? e.message : "The check could not run.");
    } finally {
      setBusy(false);
    }
  };
  if (q.error) return <ErrorBlock message={q.error} onRetry={q.reload} />;
  if (!p) return <SkeletonRows rows={2} />;
  const tone = p.working ? "success" : p.working === null ? "neutral" : "error";
  const accountOff = !!p.reason?.includes("transactions are not enabled");
  return (
    <Card title="Online payments (Cashfree)">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div className="min-w-0 max-w-2xl text-sm" role="status">
          <p className="flex flex-wrap items-center gap-2">
            <Badge tone={tone}>{!p.configured ? "No keys" : p.working ? "Working" : p.working === null ? "Not tried yet" : "Not working"}</Badge>
            {p.last_tried_at && <span className="text-xs text-[var(--text-muted)]">last tried {fmtDateTime(p.last_tried_at)}</span>}
          </p>
          {accountOff && <p className="mt-2">Cashfree has payments switched off for this account. Finish what is pending there, such as the video KYC, or raise a ticket in the Cashfree dashboard. Payments start here by themselves once it is on.</p>}
          {p.reason && <p className="mt-2 break-words text-xs text-[var(--text-muted)]">{p.reason}</p>}
          {p.working && p.message && <p className="mt-2 text-xs text-[var(--text-muted)]">{p.message}</p>}
          {problem && <p role="alert" className="mt-2 text-[var(--error)]">{problem}</p>}
        </div>
        <Button size="sm" variant="outline" loading={busy} onClick={check}>Check now</Button>
      </div>
      <p className="mt-3 text-xs text-[var(--text-muted)]">The check opens a one-rupee payment page and leaves it unpaid. Nobody is charged.</p>
    </Card>
  );
}

/** Live API, database, jobs, email and host numbers from /superadmin/system/health. */
export function PlatformHealth() {
  const q = useAsync(() => sa.get<Health>("/superadmin/system/health"), []);
  const h = q.data;
  return (
    <section className="mb-8">
      <div className="mb-3 flex items-center justify-between">
        <h2 className="text-sm font-semibold">Live platform status {h && <span className="font-normal text-[var(--text-muted)]">· checked {fmtDateTime(h.checked_at)}</span>}</h2>
        <Button size="sm" variant="outline" onClick={q.reload} loading={q.loading}><RefreshCw /> Refresh</Button>
      </div>
      {q.error ? <ErrorBlock message={q.error} onRetry={q.reload} /> : !h ? <SkeletonRows rows={3} /> : (
        <>
          <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
            <StatCard label="API uptime" value={dur(h.api.uptime_seconds)} hint={`${fmtNum(h.api.requests_since_start)} requests since start`} />
            <StatCard label="Error rate" value={`${h.api.error_rate_pct}%`} hint={`${h.api.avg_latency_ms ?? "–"} ms average · ${h.api.slow_requests} slow`} />
            <StatCard label="Database" value={<StatusBadge status={h.database.status} />} hint={h.database.latency_ms != null ? `${h.database.latency_ms} ms` : h.database.error ?? ""} />
            <StatCard label="Email delivery" value={h.email.delivery_rate_pct != null ? `${h.email.delivery_rate_pct}%` : "–"} hint={h.email.configured ? "SMTP configured" : "SMTP not configured"} />
          </div>
          <div className="mt-3 grid gap-3 lg:grid-cols-2">
            <Card title="Background jobs (24 h)">
              {h.jobs.length ? h.jobs.map((j) => (
                <div key={j.name} className="flex items-center justify-between border-t border-[var(--border)] py-1.5 text-sm first:border-0">
                  <span>{j.name}</span><span className="flex items-center gap-2 text-xs text-[var(--text-muted)]">{j.runs_24h} runs{j.failed_24h > 0 && <Badge tone="error">{j.failed_24h} failed</Badge>} · {fmtDateTime(j.last_run)}</span>
                </div>
              )) : <p className="text-sm text-[var(--text-muted)]">No job runs recorded in the last 24 hours.</p>}
            </Card>
            <Card title="Host">
              <dl className="grid grid-cols-2 gap-y-1.5 text-sm">
                <dt className="text-[var(--text-muted)]">Python</dt><dd>{h.host.python}</dd>
                <dt className="text-[var(--text-muted)]">CPUs</dt><dd>{h.host.cpus ?? "–"}</dd>
                <dt className="text-[var(--text-muted)]">Load average</dt><dd>{h.host.load_average?.join(" / ") ?? "n/a"}</dd>
                <dt className="text-[var(--text-muted)]">Disk free</dt><dd>{h.host.disk_free_gb} of {h.host.disk_total_gb} GB</dd>
                <dt className="text-[var(--text-muted)]">Push</dt><dd>{h.push.configured ? "configured" : "not configured"}</dd>
              </dl>
              <p className="mt-2 text-xs text-[var(--text-muted)]">{h.api.note}</p>
            </Card>
          </div>
        </>
      )}
    </section>
  );
}
