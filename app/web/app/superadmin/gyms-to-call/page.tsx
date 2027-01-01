"use client";

import { useMemo, useState } from "react";
import { GymsToCallList, type GymsToCall } from "@/components/superadmin/gyms-to-call";
import { EmptyBlock, ErrorBlock, PageHeader, SkeletonRows, Tabs, useAsync } from "@/components/superadmin/kit";
import { sa } from "@/lib/superadmin-api";

const KINDS = [
  { id: "all", label: "All", keys: null },
  { id: "plan", label: "Plan ended", keys: ["plan_ended"] },
  { id: "trial", label: "Trial ending", keys: ["trial_ending"] },
  { id: "quiet", label: "Gone quiet", keys: ["quiet"] },
  { id: "stuck", label: "Not started", keys: ["no_members", "no_checkins"] },
] as const;
type Kind = (typeof KINDS)[number]["id"];

export default function GymsToCallPage() {
  const q = useAsync(() => sa.get<GymsToCall>("/superadmin/control/gyms-to-call", { limit: 500 }), []);
  const [kind, setKind] = useState<Kind>("all");
  const pick = useMemo(() => (id: Kind) => {
    const keys = KINDS.find((k) => k.id === id)?.keys as readonly string[] | null;
    return (q.data?.items ?? []).filter((g) => !keys || g.reasons.some((r) => keys.includes(r.key)));
  }, [q.data]);
  const rows = pick(kind);

  return (
    <div>
      <PageHeader title="Gyms to call" description="Gyms that look stuck or about to leave, most urgent first. Worked out from their plan, members and check-ins." />
      <Tabs value={kind} onChange={setKind} tabs={KINDS.map((k) => ({ id: k.id, label: k.label, badge: q.data ? pick(k.id).length : undefined }))} />
      {q.error ? <ErrorBlock message={q.error} onRetry={q.reload} /> : !q.data ? <SkeletonRows rows={6} /> : rows.length ? (
        <div className="rounded-lg border border-[var(--border)] bg-[var(--surface)] px-4"><GymsToCallList items={rows} /></div>
      ) : <EmptyBlock title={kind === "all" ? "Every gym looks fine" : "No gyms here"} description={kind === "all" ? "Gyms show here when a plan ends, a trial is about to end, or check-ins stop." : undefined} />}
      {q.data && q.data.total > q.data.items.length && <p className="mt-3 text-xs text-[var(--text-muted)]">Showing the {q.data.items.length} most urgent of {q.data.total}.</p>}
    </div>
  );
}
