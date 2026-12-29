"use client";

import { useState } from "react";
import { Button } from "@/components/ui/button";
import { Badge, Card, Field, Select, TextInput, fmtDateTime, useAdmin, useAsync, useToast } from "@/components/superadmin/kit";
import { sa } from "@/lib/superadmin-api";

type Report = {
  id: string;
  feature: string;
  reason: string;
  details: string | null;
  answer: string;
  status: "open" | "reviewed";
  note: string | null;
  workspace_name: string | null;
  created_at: string;
};

const FEATURES: Record<string, string> = {
  coach: "AI coach",
  workout: "Workout plan",
  diet: "Meal plan",
  meal_photo: "Meal photo",
  insights: "Business insights",
  report_summary: "Report summary",
};
const REASONS: Record<string, string> = { wrong: "Wrong", unsafe: "Could hurt someone", offensive: "Offensive", other: "Something else" };

/** AI answers people flagged in the app. Only the Repsi team sees these; who sent one is not shown. */
export function AiAnswerReports() {
  const [status, setStatus] = useState<"open" | "reviewed">("open");
  const q = useAsync(() => sa.get<{ open: number; items: Report[] }>(`/ai/admin/answer-reports?status=${status}`), [status]);
  return (
    <Card title={`Reported AI answers${q.data?.open ? ` (${q.data.open} to review)` : ""}`} className="mb-5">
      <div className="mb-3 max-w-44">
        <Field label="Show">
          <Select value={status} onChange={(e) => setStatus(e.target.value as "open" | "reviewed")}>
            <option value="open">To review</option>
            <option value="reviewed">Reviewed</option>
          </Select>
        </Field>
      </div>
      {q.error ? (
        <p role="alert" className="text-sm text-[var(--error)]">{q.error}</p>
      ) : !q.data ? (
        <p className="text-sm text-[var(--text-muted)]">Loading…</p>
      ) : q.data.items.length === 0 ? (
        <p className="text-sm text-[var(--text-muted)]">{status === "open" ? "Nothing to review." : "No reviewed reports yet."}</p>
      ) : (
        <ul className="divide-y divide-[var(--border)]">
          {q.data.items.map((r) => <ReportRow key={r.id} report={r} onChanged={q.reload} />)}
        </ul>
      )}
    </Card>
  );
}

function ReportRow({ report: r, onChanged }: { report: Report; onChanged: () => void }) {
  const { can } = useAdmin();
  const toast = useToast();
  const [note, setNote] = useState("");
  const [busy, setBusy] = useState(false);
  const update = async (status: Report["status"]) => {
    setBusy(true);
    try {
      await sa.patch(`/ai/admin/answer-reports/${r.id}`, { status, note: note.trim() || undefined });
      toast.success(status === "reviewed" ? "Marked as reviewed" : "Opened again");
      onChanged();
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Could not update the report");
      setBusy(false);
    }
  };
  return (
    <li className="space-y-2 py-4 text-sm first:pt-0 last:pb-0">
      <div className="flex flex-wrap items-center gap-x-2 gap-y-1">
        <span className="font-medium text-[var(--text)]">{REASONS[r.reason] ?? r.reason}</span>
        <Badge>{FEATURES[r.feature] ?? r.feature}</Badge>
        <span className="text-xs text-[var(--text-muted)]">{r.workspace_name ?? "Personal account"}, {fmtDateTime(r.created_at)}</span>
      </div>
      {r.details && <p className="whitespace-pre-wrap break-words text-[var(--text)]">{r.details}</p>}
      <div tabIndex={0} role="group" aria-label="The AI answer" className="max-h-48 overflow-y-auto whitespace-pre-wrap break-words rounded-md bg-[var(--surface-secondary)] p-3 text-[var(--text-secondary)]">{r.answer}</div>
      {r.note && <p className="text-xs text-[var(--text-muted)]">Note: {r.note}</p>}
      {can("support.write") && (
        r.status === "open" ? (
          <div className="flex flex-wrap items-end gap-2">
            <div className="min-w-0 flex-1 basis-56"><Field label="Note (optional)"><TextInput value={note} maxLength={1000} onChange={(e) => setNote(e.target.value)} /></Field></div>
            <Button size="sm" disabled={busy} onClick={() => update("reviewed")}>Mark as reviewed</Button>
          </div>
        ) : (
          <Button size="sm" variant="outline" disabled={busy} onClick={() => update("open")}>Open again</Button>
        )
      )}
    </li>
  );
}
