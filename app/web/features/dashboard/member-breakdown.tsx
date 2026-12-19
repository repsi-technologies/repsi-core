import Link from "next/link";
import { Cake, MessageCircle } from "lucide-react";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { getInitials } from "@/lib/utils";

export interface MemberBreakdown {
  total: number; male: number; female: number; other: number; not_set: number; senior: number; personal_training: number;
  by_plan: Array<{ label: string; value: number }>;
}
export interface BirthdayPerson { member_id: string; name: string; phone?: string | null; avatar_url?: string | null }

function wish(p: BirthdayPerson): string | null {
  let digits = (p.phone || "").replace(/\D/g, "");
  if (!digits) return null;
  if (digits.length === 10) digits = `91${digits}`;
  return `https://wa.me/${digits}?text=${encodeURIComponent(`Happy birthday, ${p.name.split(" ")[0]}!`)}`;
}

/** Who the gym's active members are, and whose birthday it is today. */
export function MemberBreakdownSection({ workspace, data, birthdays = [] }: {
  workspace: string; data?: MemberBreakdown | null; birthdays?: BirthdayPerson[];
}) {
  if (!data || data.total === 0) return null;
  const counts: Array<[string, number]> = [
    ["Men", data.male], ["Women", data.female],
    ...(data.other ? [["Other", data.other] as [string, number]] : []),
    ...(data.not_set ? [["Gender not set", data.not_set] as [string, number]] : []),
    ["60 and over", data.senior], ["Personal training", data.personal_training],
  ];
  const most = Math.max(1, ...data.by_plan.map((p) => p.value));

  return (
    <section aria-labelledby="your-members" className={`grid gap-4 ${birthdays.length ? "lg:grid-cols-3" : ""}`}>
      <div className={`border border-[var(--border)] bg-[var(--surface)] p-5 sm:p-6 ${birthdays.length ? "lg:col-span-2" : ""}`}>
        <h2 id="your-members" className="text-base font-semibold text-[var(--text)]">Your active members</h2>
        <dl className="mt-4 grid grid-cols-2 gap-x-6 gap-y-4 sm:grid-cols-3 xl:grid-cols-4">
          {counts.map(([label, value]) => (
            <div key={label} className="flex flex-col-reverse">
              <dt className="text-xs text-[var(--text-muted)]">{label}</dt>
              <dd className="font-display text-4xl tabular-nums leading-none">{value}</dd>
            </div>
          ))}
        </dl>
        {data.by_plan.length > 0 && (
          <ul className="mt-6 space-y-3 border-t border-[var(--border)] pt-5" aria-label="Active members by plan">
            {data.by_plan.map((p) => (
              <li key={p.label} className="text-sm">
                <span className="flex justify-between gap-3"><span className="truncate">{p.label}</span><span className="font-semibold tabular-nums">{p.value}</span></span>
                <span className="mt-1.5 block h-1.5 bg-[var(--surface-secondary)]"><span className="block h-full bg-[var(--text)]" style={{ width: `${(p.value * 100) / most}%` }} /></span>
              </li>
            ))}
          </ul>
        )}
      </div>
      {birthdays.length > 0 && (
        <div className="border border-[var(--border)] bg-[var(--surface)] p-5 sm:p-6">
          <h2 className="flex items-center gap-2 text-base font-semibold"><Cake className="h-4 w-4 text-[var(--primary-dark)]" aria-hidden /> Birthdays today</h2>
          <p className="mt-1 text-sm text-[var(--text-muted)]">REPSI wishes them in the app.</p>
          <ul className="mt-3 divide-y divide-[var(--border)]">
            {birthdays.map((p) => {
              const link = wish(p);
              return (
                <li key={p.member_id} className="flex items-center gap-3 py-3">
                  <Avatar className="h-12 w-12">{p.avatar_url && <AvatarImage src={p.avatar_url} alt="" />}<AvatarFallback>{getInitials(p.name)}</AvatarFallback></Avatar>
                  <Link href={`/${workspace}/members/${p.member_id}`} className="min-w-0 flex-1 truncate font-medium hover:underline">{p.name}</Link>
                  {link && <a href={link} target="_blank" rel="noopener noreferrer" aria-label={`Wish ${p.name} on WhatsApp`} className="flex h-11 w-11 items-center justify-center hover:bg-[var(--surface-hover)]"><MessageCircle className="h-4 w-4" /></a>}
                </li>
              );
            })}
          </ul>
        </div>
      )}
    </section>
  );
}
