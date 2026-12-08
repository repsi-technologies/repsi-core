"use client";

import Link from "next/link";
import { useState } from "react";
import { ArrowLeft } from "lucide-react";
import { Button } from "@/components/ui/button";
import { sa } from "@/lib/superadmin-api";
import { ConfirmDialog, DataTable, PageHeader, StatusBadge, Tabs, fmtDate, useAdmin, useAsync, useToast } from "@/components/superadmin/kit";

type Row = { id: string; name: string; slug: string; city?: string; created_at: string; approval_status: string; reason?: string; owner_name?: string; owner_email?: string };

export default function GymApprovalsPage() {
  const { can } = useAdmin();
  const toast = useToast();
  const [status, setStatus] = useState<"pending" | "approved" | "rejected">("pending");
  const [reject, setReject] = useState<Row | null>(null);
  const q = useAsync(() => sa.get<Row[]>("/superadmin/gym-ops/approvals", { status }), [status]);

  const decide = async (r: Row, decision: string, reason?: string) => {
    await sa.post(`/superadmin/gym-ops/${r.id}/approval`, { decision, reason });
    toast.success(`${r.name}: ${decision === "approve" ? "approved" : "rejected"}`);
    q.reload();
  };

  return (
    <div>
      <Link href="/superadmin/gyms" className="mb-3 inline-flex items-center gap-1 text-xs text-[var(--text-secondary)] hover:text-[var(--text)]"><ArrowLeft className="h-3.5 w-3.5" /> All gyms</Link>
      <PageHeader title="Gym approvals" description="Registrations that an administrator has put on hold or decided. Rejecting a gym suspends it; approving reactivates it." />
      <Tabs value={status} onChange={setStatus} tabs={[{ id: "pending", label: "Pending" }, { id: "approved", label: "Approved" }, { id: "rejected", label: "Rejected" }]} />
      <DataTable rows={q.data} loading={q.loading} error={q.error} onRetry={q.reload} empty={{ title: `No ${status} gyms` }} columns={[
        { key: "name", header: "Gym", render: (r) => <Link className="font-medium hover:underline" href={`/superadmin/gyms/${r.id}`}>{r.name}</Link> },
        { key: "owner", header: "Owner", hideBelow: "sm", render: (r) => <div><div>{r.owner_name ?? "–"}</div><div className="text-xs text-[var(--text-muted)]">{r.owner_email}</div></div> },
        { key: "city", header: "City", hideBelow: "md", render: (r) => r.city ?? "–" },
        { key: "created", header: "Registered", hideBelow: "md", render: (r) => fmtDate(r.created_at) },
        { key: "status", header: "Status", render: (r) => <StatusBadge status={r.approval_status} /> },
        {
          key: "actions", header: "", render: (r) => can("gyms.write") ? (
            <div className="flex justify-end gap-1.5">
              {r.approval_status !== "approved" && <Button size="sm" onClick={() => decide(r, "approve").catch((e) => toast.error(e.message))}>Approve</Button>}
              {r.approval_status !== "rejected" && <Button size="sm" variant="destructive" onClick={() => setReject(r)}>Reject</Button>}
            </div>
          ) : null,
        },
      ]} />
      <ConfirmDialog open={!!reject} onClose={() => setReject(null)} destructive askReason reasonRequired title={`Reject ${reject?.name}?`}
        description="The gym is suspended immediately. You can approve it again later." confirmLabel="Reject gym"
        onConfirm={(v) => decide(reject!, "reject", v.reason)} />
    </div>
  );
}
