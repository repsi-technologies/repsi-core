"use client";

import { useEffect, useState } from "react";
import { useParams } from "next/navigation";
import Link from "next/link";
import { ArrowLeft, Download, Search } from "lucide-react";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { PaymentBadge } from "@/features/members/payment-badge";
import { downloadAuthorized, repsiApi, type ApiPaymentLabel } from "@/lib/api";
import { apiDate, getInitials } from "@/lib/utils";

interface Visit {
  id: string;
  person_name?: string | null;
  avatar_url?: string | null;
  payment?: ApiPaymentLabel | null;
  check_in_time: string;
  check_out_time?: string | null;
  duration_formatted?: string | null;
  method?: string | null;
}

const PAGE_SIZE = 25;
const clock = (iso: string) => apiDate(iso).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" });

export default function AttendanceHistoryPage() {
  const { workspace } = useParams<{ workspace: string }>();
  const [filters, setFilters] = useState({ search: "", dateFrom: "", dateTo: "", page: 1 });
  const [data, setData] = useState<{ items: Visit[]; total: number } | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    let live = true;
    const timer = setTimeout(() => {
      repsiApi
        .getAttendanceHistoryPage({ ...filters, pageSize: PAGE_SIZE })
        .then((res) => { if (live) { setData(res); setError(""); } })
        .catch((e) => { if (live) setError(e instanceof Error ? e.message : "Could not load attendance."); });
    }, 250);
    return () => { live = false; clearTimeout(timer); };
  }, [filters]);

  const filter = (patch: Partial<typeof filters>) => setFilters((f) => ({ ...f, page: 1, ...patch }));
  const exportCsv = () => {
    const qs = new URLSearchParams();
    if (filters.dateFrom) qs.set("date_from", filters.dateFrom);
    if (filters.dateTo) qs.set("date_to", filters.dateTo);
    downloadAuthorized(`/attendance/export-csv?${qs}`, "attendance.csv", "Could not export attendance")
      .catch((e) => setError(e instanceof Error ? e.message : "Could not export attendance."));
  };
  const pages = Math.max(1, Math.ceil((data?.total ?? 0) / PAGE_SIZE));

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <Link href={`/${workspace}/attendance`} className="mb-3 inline-flex items-center gap-1.5 text-sm text-[var(--text-secondary)] hover:text-[var(--text)]">
            <ArrowLeft className="h-4 w-4" aria-hidden /> Attendance
          </Link>
          <h1>Attendance history</h1>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">Every visit, newest first.</p>
        </div>
        <Button variant="outline" onClick={exportCsv}><Download className="h-4 w-4" aria-hidden /> Export CSV</Button>
      </div>

      <div className="flex flex-wrap items-end gap-3">
        <div className="relative w-full sm:w-72">
          <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]" aria-hidden />
          <Input aria-label="Search by name or phone" placeholder="Name or phone" className="pl-9" value={filters.search} onChange={(e) => filter({ search: e.target.value })} />
        </div>
        <label className="text-xs text-[var(--text-secondary)]">From
          <Input type="date" max={filters.dateTo || undefined} value={filters.dateFrom} onChange={(e) => filter({ dateFrom: e.target.value })} />
        </label>
        <label className="text-xs text-[var(--text-secondary)]">To
          <Input type="date" min={filters.dateFrom || undefined} value={filters.dateTo} onChange={(e) => filter({ dateTo: e.target.value })} />
        </label>
      </div>

      {error && <p role="alert" className="border border-[var(--error)]/30 bg-[var(--error-soft)] p-3 text-sm text-[var(--error-foreground)]">{error}</p>}

      <div className="overflow-x-auto border border-[var(--border)] bg-[var(--surface)]">
        <table className="w-full min-w-[640px] text-left text-sm">
          <thead className="border-b border-[var(--border)] text-[var(--text-secondary)]">
            <tr>{["Member", "Date", "In", "Out", "Time inside", "How"].map((h) => <th key={h} className="px-4 py-3 font-semibold">{h}</th>)}</tr>
          </thead>
          <tbody className="divide-y divide-[var(--border)]">
            {data?.items.map((v) => {
              const name = v.person_name || "Member";
              return (
                <tr key={v.id}>
                  <td className="px-4 py-3">
                    <div className="flex items-center gap-3">
                      <Avatar className="h-10 w-10">
                        {v.avatar_url && <AvatarImage src={v.avatar_url} alt="" />}
                        <AvatarFallback>{getInitials(name)}</AvatarFallback>
                      </Avatar>
                      <span className="font-semibold text-[var(--text)]">{name}</span>
                      <PaymentBadge payment={v.payment} />
                    </div>
                  </td>
                  <td className="px-4 py-3">{apiDate(v.check_in_time).toLocaleDateString("en-IN", { day: "numeric", month: "short", year: "numeric" })}</td>
                  <td className="px-4 py-3">{clock(v.check_in_time)}</td>
                  <td className="px-4 py-3">{v.check_out_time ? clock(v.check_out_time) : "Still inside"}</td>
                  <td className="px-4 py-3">{v.duration_formatted || "—"}</td>
                  <td className="px-4 py-3 capitalize">{v.method || "—"}</td>
                </tr>
              );
            })}
            {data?.items.length === 0 && <tr><td colSpan={6} className="px-4 py-10 text-center text-[var(--text-secondary)]">No visits match. Try a different name or date.</td></tr>}
            {!data && !error && <tr><td colSpan={6} className="px-4 py-10 text-center text-[var(--text-secondary)]">Loading visits…</td></tr>}
          </tbody>
        </table>
      </div>

      {pages > 1 && (
        <div className="flex items-center justify-between text-sm text-[var(--text-secondary)]">
          <span>Page {filters.page} of {pages} · {data?.total} visits</span>
          <span className="flex gap-2">
            <Button variant="outline" size="sm" disabled={filters.page <= 1} onClick={() => setFilters((f) => ({ ...f, page: f.page - 1 }))}>Previous</Button>
            <Button variant="outline" size="sm" disabled={filters.page >= pages} onClick={() => setFilters((f) => ({ ...f, page: f.page + 1 }))}>Next</Button>
          </span>
        </div>
      )}
    </div>
  );
}
