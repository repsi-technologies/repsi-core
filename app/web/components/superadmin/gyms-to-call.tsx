"use client";

import Link from "next/link";
import { Mail, MessageCircle, Phone } from "lucide-react";
import { Badge, type Tone } from "@/components/superadmin/kit";

export type GymToCall = {
  id: string; name: string; city: string | null; members: number; last_check_in: string | null; owner_name: string | null;
  email: string | null; phone: string | null; reasons: { key: string; text: string }[];
};
export type GymsToCall = { total: number; items: GymToCall[] };

const TONE: Record<string, Tone> = { plan_ended: "error", trial_ending: "warning", quiet: "warning", no_members: "neutral", no_checkins: "neutral" };
const ICON = "inline-flex h-10 w-10 items-center justify-center rounded-lg border border-[var(--border)] text-[var(--text-secondary)] hover:bg-[var(--surface-secondary)] hover:text-[var(--text)]";

/** One gym per row: why to call, and the phone, WhatsApp and email buttons to do it. */
export function GymsToCallList({ items }: { items: GymToCall[] }) {
  return (
    <ul className="divide-y divide-[var(--border)]">
      {items.map((g) => {
        const digits = (g.phone ?? "").replace(/\D/g, "");
        const person = g.owner_name || g.name;
        return (
          <li key={g.id} className="flex flex-wrap items-center gap-x-4 gap-y-2 py-3">
            <div className="min-w-0 flex-1 basis-56">
              <Link href={`/superadmin/gyms/${g.id}`} className="font-medium hover:underline">{g.name}</Link>
              <p className="truncate text-xs text-[var(--text-muted)]">{[g.owner_name, g.city, `${g.members} member${g.members === 1 ? "" : "s"}`].filter(Boolean).join(" · ")}</p>
              <div className="mt-1.5 flex flex-wrap gap-1.5">{g.reasons.map((r) => <Badge key={r.key} tone={TONE[r.key] ?? "neutral"}>{r.text}</Badge>)}</div>
            </div>
            <div className="flex gap-2">
              {digits.length >= 8 && <a href={`tel:+${digits}`} aria-label={`Call ${person}`} title={g.phone ?? ""} className={ICON}><Phone className="h-4 w-4" /></a>}
              {digits.length >= 11 && <a href={`https://wa.me/${digits}`} target="_blank" rel="noopener noreferrer" aria-label={`WhatsApp ${person}`} title="WhatsApp" className={ICON}><MessageCircle className="h-4 w-4" /></a>}
              {g.email && <a href={`mailto:${g.email}`} aria-label={`Email ${person}`} title={g.email} className={ICON}><Mail className="h-4 w-4" /></a>}
            </div>
          </li>
        );
      })}
    </ul>
  );
}
