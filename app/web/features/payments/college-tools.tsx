"use client";

/**
 * Tools for institution (college) gyms on the finance page: the daily collection report with who
 * verified each payment (CSV for the accounts office) and a one-step vacation pause for students.
 */
import { useEffect, useState } from "react";
import { Download, PauseCircle } from "lucide-react";
import { Button } from "@/components/ui/button";
import { repsiApi, sectionLabel, type CollectionsReport, type MemberCategory } from "@/lib/api";
import { useMemberSections } from "@/features/members/use-member-sections";
import { EmptyBlock, Field, LoadingRow, Notice, inputClass, isoDate } from "@/features/fitness/shared";
import { formatMoney } from "@/lib/operations-api";

function Totals({ title, values, label }: { title: string; values: Record<string, number>; label?: (k: string) => string }) {
  const entries = Object.entries(values);
  if (entries.length === 0) return null;
  return (
    <div className="rounded-lg border border-[var(--border)] p-3">
      <h3 className="text-xs font-medium text-[var(--text-muted)]">{title}</h3>
      <dl className="mt-1.5 space-y-1 text-sm">
        {entries.map(([k, v]) => (
          <div key={k} className="flex justify-between gap-3">
            <dt className="truncate text-[var(--text-secondary)]">{label ? label(k) : k}</dt>
            <dd className="tabular-nums font-medium text-[var(--text)]">{formatMoney(v)}</dd>
          </div>
        ))}
      </dl>
    </div>
  );
}

export function CollectionsReportCard() {
  const { sections } = useMemberSections();
  const categoryLabel = (k: string) => sectionLabel(k, sections);
  const [start, setStart] = useState(isoDate());
  const [end, setEnd] = useState(isoDate());
  const [report, setReport] = useState<CollectionsReport | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [downloading, setDownloading] = useState(false);

  useEffect(() => {
    setReport(null);
    setError(null);
    repsiApi.getCollectionsReport(start, end).then(setReport).catch((e) => setError(e.message));
  }, [start, end]);

  const download = async () => {
    setDownloading(true);
    try {
      await repsiApi.downloadCollectionsCsv(start, end);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setDownloading(false);
    }
  };

  return (
    <section aria-labelledby="collections-heading" className="space-y-3 rounded-xl border border-[var(--border)] bg-[var(--surface)] p-4">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h2 id="collections-heading" className="text-base font-semibold text-[var(--text)]">Collection report</h2>
          <p className="text-xs text-[var(--text-muted)]">Every payment received, with who verified it. Download it for the accounts office.</p>
        </div>
        <div className="flex flex-wrap items-end gap-2">
          <Field label="From" htmlFor="coll-start">
            <input id="coll-start" type="date" max={end} className={`${inputClass} w-40`} value={start} onChange={(e) => setStart(e.target.value)} />
          </Field>
          <Field label="To" htmlFor="coll-end">
            <input id="coll-end" type="date" min={start} max={isoDate()} className={`${inputClass} w-40`} value={end} onChange={(e) => setEnd(e.target.value)} />
          </Field>
          <Button size="sm" variant="outline" loading={downloading} onClick={download} disabled={!report || report.count === 0}>
            <Download aria-hidden className="h-4 w-4" /> CSV
          </Button>
        </div>
      </div>
      {error && <Notice kind="error" onDismiss={() => setError(null)}>{error}</Notice>}
      {report === null && !error ? <LoadingRow /> : report && report.count === 0 ? (
        <EmptyBlock title="No payments in this period" />
      ) : report && (
        <>
          <p className="text-sm text-[var(--text)]">
            <span className="text-xl font-semibold tabular-nums">{formatMoney(report.total)}</span>
            <span className="text-[var(--text-muted)]"> from {report.count} payment{report.count === 1 ? "" : "s"}</span>
          </p>
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <Totals title="By method" values={report.by_method} label={(k) => k.toUpperCase()} />
            <Totals title="By verifier" values={report.by_approver} />
            <Totals title="By section" values={report.by_category} label={categoryLabel} />
            {Object.keys(report.by_day).length > 1 && <Totals title="By day" values={report.by_day} />}
          </div>
          <div className="overflow-x-auto rounded-lg border border-[var(--border)]">
            <table className="w-full text-sm">
              <thead className="bg-[var(--surface-secondary)] text-xs text-[var(--text-secondary)]">
                <tr>
                  <th scope="col" className="px-3 py-2 text-left font-medium">Member</th>
                  <th scope="col" className="px-3 py-2 text-left font-medium">Method / reference</th>
                  <th scope="col" className="px-3 py-2 text-left font-medium">Verified by</th>
                  <th scope="col" className="px-3 py-2 text-right font-medium">Net</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[var(--border)]">
                {report.items.map((i) => (
                  <tr key={i.payment_id}>
                    <td className="px-3 py-2">
                      {i.member_name}
                      <span className="block text-xs text-[var(--text-muted)]">
                        {[i.roll_number, i.member_category !== "general" ? categoryLabel(i.member_category) : null, i.receipt_number].filter(Boolean).join(" · ")}
                      </span>
                    </td>
                    <td className="px-3 py-2">
                      {i.method.toUpperCase()}
                      {i.reference && <span className="block font-mono text-xs text-[var(--text-muted)]">{i.reference}</span>}
                    </td>
                    <td className="px-3 py-2">{i.verified_by}</td>
                    <td className="px-3 py-2 text-right tabular-nums">{formatMoney(i.net)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </>
      )}
    </section>
  );
}

export function VacationFreezeCard({ onDone }: { onDone?: (message: string) => void }) {
  const [start, setStart] = useState(() => new Date(Date.now() + 86400000).toISOString().split("T")[0]);
  const [end, setEnd] = useState("");
  const { sections } = useMemberSections();
  const [category, setCategory] = useState<MemberCategory | "all">("day_scholar");
  const [reason, setReason] = useState("Semester vacation");
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [failures, setFailures] = useState<string[]>([]);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const who = category === "all" ? "all members" : `everyone in ${sectionLabel(category, sections)}`;
    if (!window.confirm(`Pause active memberships of ${who} from ${start} to ${end}? Their end dates move forward by the paused days.`)) return;
    setSaving(true);
    setError(null);
    setFailures([]);
    try {
      const res = await repsiApi.bulkFreezeMemberships({ startDate: start, endDate: end, reason, category });
      setFailures(res.failed.map((f) => f.error));
      onDone?.(`${res.frozen} membership${res.frozen === 1 ? "" : "s"} paused${res.failed.length ? `, ${res.failed.length} skipped` : ""}.`);
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setSaving(false);
    }
  };

  return (
    <form onSubmit={submit} aria-labelledby="vacation-heading" className="space-y-3 rounded-xl border border-[var(--border)] bg-[var(--surface)] p-4">
      <div>
        <h2 id="vacation-heading" className="text-base font-semibold text-[var(--text)]">
          <PauseCircle aria-hidden className="mr-1 inline h-4 w-4 text-[var(--text-muted)]" /> Pause memberships for a vacation
        </h2>
        <p className="text-xs text-[var(--text-muted)]">Students don't lose paid days while the college is closed. Each membership's end date moves forward.</p>
      </div>
      {error && <Notice kind="error" onDismiss={() => setError(null)}>{error}</Notice>}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <Field label="Who" htmlFor="vac-category">
          <select id="vac-category" className={inputClass} value={category} onChange={(e) => setCategory(e.target.value as MemberCategory | "all")}>
            <option value="all">All members</option>
            {sections.map((s) => <option key={s.key} value={s.key}>{s.label}</option>)}
          </select>
        </Field>
        <Field label="From" htmlFor="vac-start">
          <input id="vac-start" type="date" required min={isoDate()} className={inputClass} value={start} onChange={(e) => setStart(e.target.value)} />
        </Field>
        <Field label="Until" htmlFor="vac-end">
          <input id="vac-end" type="date" required min={start} className={inputClass} value={end} onChange={(e) => setEnd(e.target.value)} />
        </Field>
        <Field label="Reason" htmlFor="vac-reason">
          <input id="vac-reason" required minLength={3} maxLength={255} className={inputClass} value={reason} onChange={(e) => setReason(e.target.value)} />
        </Field>
      </div>
      <Button type="submit" size="sm" loading={saving} disabled={!end}>Pause memberships</Button>
      {failures.length > 0 && (
        <details className="text-xs text-[var(--text-muted)]">
          <summary>{failures.length} not paused</summary>
          <ul className="mt-1 list-disc pl-5">{[...new Set(failures)].map((f) => <li key={f}>{f}</li>)}</ul>
        </details>
      )}
    </form>
  );
}
