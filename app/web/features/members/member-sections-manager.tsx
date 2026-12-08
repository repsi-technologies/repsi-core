"use client";

/**
 * Gym settings → Member sections: the same sections the owner creates in the app (e.g. "Day scholar
 * 18-21", "Morning batch"), with a monthly fee per section that is applied when a join request is
 * approved. Built-ins can't be renamed or archived, but their fee can be set.
 */
import { useState } from "react";
import { Archive, ArchiveRestore, Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { repsiApi, type MemberSection } from "@/lib/api";
import { useMemberSections } from "@/features/members/use-member-sections";
import { Field, LoadingRow, Notice, inputClass } from "@/features/fitness/shared";
import { formatMoney } from "@/lib/operations-api";

function parseFee(raw: string): number | null | "invalid" {
  const text = raw.trim();
  if (!text) return null;
  const value = Number(text);
  return Number.isFinite(value) && value >= 0 && value <= 1_000_000 ? value : "invalid";
}

function SectionRow({ section, onSaved, onError }: { section: MemberSection; onSaved: (msg: string) => void; onError: (msg: string) => void }) {
  const [label, setLabel] = useState(section.label);
  const [fee, setFee] = useState(section.fee_amount != null ? String(section.fee_amount) : "");
  const [saving, setSaving] = useState(false);
  const feeValue = parseFee(fee);
  const changed = label.trim() !== section.label || (feeValue !== "invalid" && feeValue !== (section.fee_amount ?? null));

  const save = async (data: Parameters<typeof repsiApi.updateMemberSection>[1], message: string) => {
    setSaving(true);
    try {
      await repsiApi.updateMemberSection(section.key, data);
      onSaved(message);
    } catch (e) {
      onError((e as Error).message);
    } finally {
      setSaving(false);
    }
  };

  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    if (feeValue === "invalid") return onError("Enter the monthly fee as a number, or leave it empty to use the plan price.");
    const data: { label?: string; fee_amount?: number | null } = { fee_amount: feeValue };
    if (!section.builtin && label.trim() !== section.label) data.label = label.trim();
    void save(data, `${label.trim() || section.label} saved.`);
  };

  return (
    <li className={`px-4 py-3 ${section.is_active ? "" : "opacity-60"}`}>
      <form onSubmit={submit} className="flex flex-wrap items-end gap-3">
        <div className="min-w-[10rem] flex-1">
          <label htmlFor={`sec-label-${section.key}`} className="sr-only">Section name</label>
          {section.builtin ? (
            <p id={`sec-label-${section.key}`} className="text-sm font-medium text-[var(--text)]">{section.label}</p>
          ) : (
            <input id={`sec-label-${section.key}`} className={inputClass} value={label} minLength={2} maxLength={60}
              onChange={(e) => setLabel(e.target.value)} disabled={!section.is_active} />
          )}
          <div className="mt-1 flex flex-wrap gap-1.5">
            {section.builtin && <Badge variant="default">Built-in</Badge>}
            {section.fee_exempt && <Badge variant="active">No fee</Badge>}
            {!section.is_active && <Badge variant="expired">Archived</Badge>}
          </div>
        </div>
        {!section.fee_exempt && (
          <div className="w-40">
            <label htmlFor={`sec-fee-${section.key}`} className="block text-xs font-semibold text-[var(--text-secondary)]">Monthly fee (₹)</label>
            <input id={`sec-fee-${section.key}`} inputMode="decimal" placeholder="Plan price" className={inputClass}
              value={fee} onChange={(e) => setFee(e.target.value)} disabled={!section.is_active} />
          </div>
        )}
        <div className="flex gap-2">
          {section.is_active && !section.fee_exempt && (
            <Button type="submit" size="sm" variant="outline" loading={saving} disabled={!changed}>Save</Button>
          )}
          {section.is_active && section.fee_exempt && !section.builtin && label.trim() !== section.label && (
            <Button type="submit" size="sm" variant="outline" loading={saving}>Save</Button>
          )}
          {!section.builtin && (
            <Button type="button" size="sm" variant="ghost" disabled={saving}
              aria-label={section.is_active ? `Archive ${section.label}` : `Restore ${section.label}`}
              onClick={() => save({ is_active: !section.is_active }, section.is_active ? `${section.label} archived.` : `${section.label} restored.`)}>
              {section.is_active ? <Archive aria-hidden className="h-4 w-4" /> : <ArchiveRestore aria-hidden className="h-4 w-4" />}
              {section.is_active ? "Archive" : "Restore"}
            </Button>
          )}
        </div>
      </form>
    </li>
  );
}

export function MemberSectionsManager() {
  const { sections, loading, reload } = useMemberSections(true);
  const [label, setLabel] = useState("");
  const [fee, setFee] = useState("");
  const [noFee, setNoFee] = useState(false);
  const [adding, setAdding] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const saved = (msg: string) => {
    setNotice(msg);
    setError(null);
    void reload();
  };

  const add = async (e: React.FormEvent) => {
    e.preventDefault();
    const feeValue = noFee ? null : parseFee(fee);
    if (feeValue === "invalid") return setError("Enter the monthly fee as a number, or leave it empty to use the plan price.");
    setAdding(true);
    try {
      const s = await repsiApi.createMemberSection(label.trim(), noFee, feeValue);
      setLabel("");
      setFee("");
      setNoFee(false);
      saved(`${s.label} added.${s.fee_amount != null ? ` New members in it are billed ${formatMoney(s.fee_amount)} a month.` : ""}`);
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setAdding(false);
    }
  };

  return (
    <section aria-labelledby="sections-heading" className="space-y-4 rounded-2xl border border-[var(--border)] bg-[var(--surface)] p-5">
      <div>
        <h2 id="sections-heading" className="text-base font-semibold text-[var(--text)]">Member sections</h2>
        <p className="mt-1 text-sm text-[var(--text-muted)]">
          Group members (day scholars, hostellers, morning batch, age groups). Sections you add here or in the
          app show up everywhere. A monthly fee replaces the plan price when you approve someone into that section
          (₹500 a month on a 3-month plan bills ₹1,500). No-fee sections are never billed or reminded.
        </p>
      </div>
      {error && <Notice kind="error" onDismiss={() => setError(null)}>{error}</Notice>}
      {notice && <Notice kind="success" onDismiss={() => setNotice(null)}>{notice}</Notice>}

      {loading ? <LoadingRow /> : (
        <ul className="divide-y divide-[var(--border)] rounded-xl border border-[var(--border)]">
          {sections.map((s) => (
            <SectionRow key={`${s.key}:${s.label}:${s.fee_amount ?? ""}:${s.is_active}`} section={s} onSaved={saved} onError={setError} />
          ))}
        </ul>
      )}

      <form onSubmit={add} className="grid gap-3 rounded-xl border border-dashed border-[var(--border)] p-4 sm:grid-cols-[minmax(0,1fr)_auto_auto] sm:items-end">
        <div className="sm:col-span-3">
        <Field label="New section" htmlFor="new-section-label">
          <input id="new-section-label" required minLength={2} maxLength={60} className={inputClass}
            placeholder="e.g. Day scholar 18-21" value={label} onChange={(e) => setLabel(e.target.value)} />
        </Field>
        </div>
        <Field label="Monthly fee (₹)" htmlFor="new-section-fee">
          <input id="new-section-fee" inputMode="decimal" className={inputClass} placeholder="Plan price"
            value={noFee ? "" : fee} disabled={noFee} onChange={(e) => setFee(e.target.value)} />
        </Field>
        <label className="flex h-10 items-center gap-2 text-sm text-[var(--text-secondary)]">
          <input type="checkbox" checked={noFee} onChange={(e) => setNoFee(e.target.checked)} /> No fee
        </label>
        <Button type="submit" size="sm" loading={adding}><Plus aria-hidden className="h-4 w-4" /> Add section</Button>
      </form>
    </section>
  );
}
