import Image from "next/image";
import { Check, Search, Star } from "lucide-react";

import { cn } from "@/lib/utils";

/**
 * A small example screen for each extra, so people see what "CRM" or "Broadcast" means before choosing it.
 * Decorative: the extra's name and description next to it say the same in text. Names are samples.
 */
export function FeaturePicture({ code, className }: { code: string; className?: string }) {
  const Picture = PICTURES[code];
  if (!Picture) return null;
  return (
    <div
      aria-hidden
      data-picture={code}
      className={cn("h-44 select-none overflow-hidden bg-[var(--surface-secondary)] p-4 text-[11px] leading-tight text-[var(--text)]", className)}
    >
      <Picture />
    </div>
  );
}

const CARD = "border border-[var(--border)] bg-[var(--surface)]";
const QUIET = "text-[var(--text-secondary)]";

function Crm() {
  const columns = [
    { title: "New", leads: [["Asha", "Instagram ad"], ["Imran", "Walk-in"]] },
    { title: "Free trial", leads: [["Meena", "Today, 6 pm"]] },
    { title: "Joined", leads: [["John", "Yearly plan"]] },
  ];
  return (
    <div className="grid h-full grid-cols-3 gap-2">
      {columns.map((c, i) => (
        <div key={c.title} className="min-w-0">
          <p className="mb-2 flex justify-between gap-1 font-semibold"><span>{c.title}</span><span className={QUIET}>{c.leads.length}</span></p>
          {c.leads.map(([name, note]) => (
            <div key={name} className={cn(CARD, "mb-2 border-l-2 p-2", i === 2 ? "border-l-[var(--success)]" : "border-l-[var(--accent)]")}>
              <p className="truncate font-semibold">{name}</p>
              <p className={cn("mt-0.5 truncate text-[10px]", QUIET)}>{note}</p>
            </div>
          ))}
        </div>
      ))}
    </div>
  );
}

function Website() {
  return (
    <div className={cn(CARD, "flex h-[calc(100%+1rem)] flex-col")}>
      <div className="flex items-center gap-1 border-b border-[var(--border)] px-2 py-1.5">
        <span className="size-1.5 rounded-full bg-[var(--border-strong)]" /><span className="size-1.5 rounded-full bg-[var(--border-strong)]" />
        <span className={cn("ml-1 truncate bg-[var(--surface-secondary)] px-2 py-0.5 text-[10px]", QUIET)}>your-gym.com</span>
      </div>
      <div className="relative min-h-0 flex-1">
        <Image src="/images/gym/kettlebells.webp" alt="" fill sizes="360px" className="object-cover" />
        <div className="absolute inset-0 bg-black/55" />
        <div className="absolute bottom-6 left-3 text-white">
          <p className="font-display text-xl font-bold leading-none">Iron House Gym</p>
          <p className="mt-1">Plans, photos and timings</p>
          <span className="mt-2 inline-block bg-white px-2 py-1 font-semibold text-black">Book a free trial</span>
        </div>
      </div>
    </div>
  );
}

function Diet() {
  const meals = [["8:00", "Idli, sambar", "320"], ["13:00", "Rice, dal, curd", "610"], ["20:00", "Chapati, paneer", "480"]];
  return (
    <div className={cn(CARD, "p-3")}>
      <p className="flex justify-between font-semibold"><span>Weight loss, week 1</span><span className="tabular-nums">1,410 kcal</span></p>
      <div className="mt-2 flex h-1.5"><span className="w-[25%] bg-[var(--accent)]" /><span className="w-[50%] bg-[var(--text)]" /><span className="w-[25%] bg-[var(--border-strong)]" /></div>
      <p className={cn("mt-1 text-[10px]", QUIET)}>Protein, carbs and fat</p>
      {meals.map(([time, food, kcal]) => (
        <p key={time} className="mt-1.5 flex gap-2 border-t border-[var(--border)] pt-1.5">
          <span className={cn("w-8 tabular-nums", QUIET)}>{time}</span><span className="flex-1 truncate">{food}</span><span className="tabular-nums">{kcal}</span>
        </p>
      ))}
    </div>
  );
}

function Classes() {
  const rows = [["6:00", "Yoga", 12, 15], ["7:30", "Zumba", 20, 20], ["18:00", "HIIT", 8, 15]] as const;
  return (
    <div className="space-y-2">
      <div className="grid grid-cols-6 text-center font-semibold">
        {["M", "T", "W", "T", "F", "S"].map((d, i) => <span key={i} className={cn("py-1", i === 2 && "bg-[var(--text)] text-[var(--surface)]")}>{d}</span>)}
      </div>
      {rows.map(([time, name, booked, seats]) => (
        <div key={time} className={cn(CARD, "flex items-center gap-2 px-2 py-1.5")}>
          <span className={cn("w-8 tabular-nums", QUIET)}>{time}</span>
          <span className="flex-1 font-semibold">{name}</span>
          <span className={booked === seats ? "font-semibold text-[var(--link)]" : QUIET}>{booked === seats ? "Full, 3 waiting" : `${booked} of ${seats}`}</span>
        </div>
      ))}
    </div>
  );
}

function Broadcasts() {
  return (
    <div className="flex h-full flex-col justify-between">
      <div className="ml-auto max-w-[85%] bg-[var(--success-soft)] p-2.5 text-[12px] leading-snug text-[var(--text)]">
        The gym is closed on Monday for Pongal. We open again on Tuesday at 5 am.
      </div>
      <div className={cn(CARD, "flex items-center justify-between p-2.5")}>
        <span><span className="font-semibold">To:</span> active members</span>
        <span className="flex items-center gap-1 font-semibold text-[var(--success)]"><Check className="size-3.5" strokeWidth={3} /> Sent to 128</span>
      </div>
    </div>
  );
}

function Insights() {
  const visits = [62, 70, 58, 44, 36];
  return (
    <div className="flex h-full gap-3">
      <div className="flex w-2/5 items-end gap-1.5">
        {visits.map((v, i) => <span key={i} className={cn("flex-1", i > 2 ? "bg-[var(--accent)]" : "bg-[var(--border-strong)]")} style={{ height: `${v}%` }} />)}
      </div>
      <div className={cn(CARD, "flex-1 p-3")}>
        <p className="font-semibold">This week</p>
        <p className="mt-1.5 text-[12px] leading-snug">Fewer people came on Thursday and Friday evenings. 9 members haven&apos;t visited for two weeks.</p>
      </div>
    </div>
  );
}

function Expenses() {
  const rows = [["Member payments", "₹2,40,000", 100, "bg-[var(--text)]"], ["Rent and salaries", "₹1,35,000", 56, "bg-[var(--border-strong)]"], ["Power and repairs", "₹22,000", 12, "bg-[var(--border-strong)]"]] as const;
  return (
    <div className={cn(CARD, "p-3")}>
      {rows.map(([name, amount, width, colour]) => (
        <div key={name} className="mb-2">
          <p className="flex justify-between gap-2"><span className="truncate">{name}</span><span className="tabular-nums">{amount}</span></p>
          <span className={cn("mt-1 block h-1.5", colour)} style={{ width: `${width}%` }} />
        </div>
      ))}
      <p className="flex justify-between border-t border-[var(--border)] pt-2 text-[13px] font-bold"><span>Profit</span><span className="tabular-nums text-[var(--success)]">₹83,000</span></p>
    </div>
  );
}

/** One square per member. */
function Squares({ count, orangeFrom }: { count: number; orangeFrom: number }) {
  return (
    <div className="grid grid-cols-[repeat(20,minmax(0,1fr))] gap-1">
      {Array.from({ length: count }, (_, i) => <span key={i} className={cn("aspect-square", i < orangeFrom ? "bg-[var(--text)]" : "bg-[var(--accent)]")} />)}
    </div>
  );
}

function MorePeople() {
  return (
    <div className="flex h-full flex-col justify-center gap-2">
      <p className="flex justify-between font-semibold"><span>50 in Basic</span><span>+ 50 more</span></p>
      <Squares count={100} orangeFrom={50} />
    </div>
  );
}

function NoLimit() {
  return (
    <div className={cn(CARD, "h-[calc(100%+1rem)] p-3")}>
      <p className="flex items-center gap-1.5 border border-[var(--border)] px-2 py-1.5"><Search className={cn("size-3", QUIET)} /><span className="font-semibold">1,284 members</span></p>
      {[["Asha Rao", "Yearly"], ["Imran Khan", "Monthly"], ["John Mathew", "3 months"], ["Meena S", "Yearly"], ["Ravi Kumar", "Monthly"]].map(([name, plan]) => (
        <p key={name} className="flex items-center gap-2 border-b border-[var(--border)] py-1.5"><span className="size-3.5 bg-[var(--border-strong)]" /><span className="flex-1">{name}</span><span className={QUIET}>{plan}</span></p>
      ))}
    </div>
  );
}

function Team() {
  return (
    <div className="grid h-full grid-cols-2 gap-3">
      {[["Trainers", ["Kavya", "Arun", "Divya", "Joel", "Nisha"]], ["Front desk", ["Priya", "Sam", "Farah", "Vikram", "Leela"]]].map(([title, names]) => (
        <div key={title as string} className={cn(CARD, "p-2.5")}>
          <p className="font-semibold">{title}</p>
          {(names as string[]).map((n, i) => (
            <p key={n} className="mt-1.5 flex items-center gap-1.5"><span className={cn("size-3.5", i % 2 ? "bg-[var(--text)]" : "bg-[var(--accent)]")} />{n}</p>
          ))}
        </div>
      ))}
    </div>
  );
}

function Branch() {
  return (
    <div className="flex h-full flex-col justify-center gap-2">
      <p className="font-semibold">Iron House Gym</p>
      {[["Anna Nagar", "42 inside now", "₹18,400 today"], ["Velachery", "27 inside now", "₹9,200 today"]].map(([place, inside, money], i) => (
        <div key={place} className={cn(CARD, "flex items-center justify-between border-l-4 p-2.5", i ? "border-l-[var(--accent)]" : "border-l-[var(--text)]")}>
          <span><span className="block text-[12px] font-semibold">{place}</span><span className={QUIET}>{inside}</span></span>
          <span className="tabular-nums">{money}</span>
        </div>
      ))}
    </div>
  );
}

const PICTURES: Record<string, () => React.ReactNode> = {
  crm: Crm, website: Website, diet: Diet, classes: Classes, broadcasts: Broadcasts, ai_insights: Insights, expenses: Expenses,
  members_50: MorePeople, members_unlimited: NoLimit, team_5: Team, branch: Branch,
};
