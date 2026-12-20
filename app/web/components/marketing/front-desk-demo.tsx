"use client";

import { useEffect, useRef, useState } from "react";
import { AnimatePresence, motion, useInView, useReducedMotion } from "framer-motion";
import { Check, RotateCcw } from "lucide-react";

import { useTranslation } from "@/lib/i18n";

// Example people. The steps copy the real check-in tablet: type a mobile number, see the member and what they owe.
const ARRIVALS = [
  { phone: "98450 12277", name: "Kavya Nair", plan: "home.demo_quarterly", planFallback: "Quarterly", due: null, time: "6:42" },
  { phone: "99001 48830", name: "Arjun Shetty", plan: "home.demo_monthly", planFallback: "Monthly", due: "₹1,500", time: "6:44" },
  { phone: "97312 66051", name: "Meera Iyer", plan: "home.demo_annual", planFallback: "Annual", due: null, time: "6:47" },
] as const;

const TYPE_MS = 70;
const HOLD_MS = 1900;

const initials = (name: string) => name.split(" ").map((p) => p[0]).join("");

/** Three members check in, once, when the panel scrolls into view. Then it stops; "Play again" replays it. */
export function FrontDeskDemo() {
  const { t } = useTranslation();
  const still = useReducedMotion();
  const ref = useRef<HTMLDivElement>(null);
  const visible = useInView(ref, { once: true, amount: 0.4 });
  const [run, setRun] = useState(0);
  // `step` counts typed digits and the pause after them, across all arrivals.
  const [at, setAt] = useState({ person: 0, typed: 0 });
  const done = at.person >= ARRIVALS.length;

  useEffect(() => {
    if (still) setAt({ person: ARRIVALS.length, typed: 0 });
  }, [still]);

  useEffect(() => {
    if (!visible || still || done) return;
    const full = ARRIVALS[at.person].phone.length;
    const id = setTimeout(
      () => setAt((s) => (s.typed < full ? { ...s, typed: s.typed + 1 } : { person: s.person + 1, typed: 0 })),
      at.typed < full ? (at.typed === 0 ? 700 : TYPE_MS) : HOLD_MS,
    );
    return () => clearTimeout(id);
  }, [visible, still, done, at, run]);

  const current = done ? ARRIVALS[ARRIVALS.length - 1] : ARRIVALS[at.person];
  const typed = done ? current.phone : current.phone.slice(0, at.typed);
  const found = done || at.typed >= current.phone.length;
  const arrived = ARRIVALS.slice(0, done ? ARRIVALS.length : at.person + (found ? 1 : 0)).slice().reverse();

  return (
    <div ref={ref} className="relative">
      {/* The slash from the REPSI mark. */}
      <div aria-hidden className="absolute -inset-y-6 left-[18%] right-[-6%] bg-[#FF5A1F] [clip-path:polygon(26%_0,100%_0,74%_100%,0_100%)]" />
      <div className="relative border border-[#111111] bg-white p-5 text-[#111111] shadow-[0_24px_48px_-24px_rgba(17,17,17,0.45)] sm:p-6">
        <p className="sr-only">{t("home.demo_alt", "Example: three members check in with their mobile number, and the desk sees who has paid and who owes money.")}</p>
        <div aria-hidden>
          <div className="flex items-center justify-between text-sm">
            <span className="font-semibold">{t("home.demo_title", "Front desk")}</span>
            <span className="tabular-nums text-[#595959]">
              {t("home.demo_inside", "{count} here now", { count: 28 + arrived.length })}
            </span>
          </div>

          <div className="mt-4 flex h-14 items-center border-2 border-[#111111] px-4 text-2xl font-semibold tabular-nums tracking-wide">
            {typed || <span className="text-base font-normal tracking-normal text-[#6B6B6B]">{t("home.demo_enter", "Enter mobile number")}</span>}
            {!found && <span className="ml-0.5 h-7 w-0.5 bg-[#FF5A1F]" />}
          </div>

          <div className="mt-4 h-[104px]">
            <AnimatePresence mode="wait" initial={false}>
              {found && (
                <motion.div
                  key={current.name + run}
                  initial={still ? false : { opacity: 0, clipPath: "inset(0 100% 0 0)" }}
                  animate={{ opacity: 1, clipPath: "inset(0 0% 0 0)" }}
                  exit={{ opacity: 0 }}
                  transition={{ duration: 0.28, ease: [0.22, 1, 0.36, 1] }}
                  className="flex h-full items-center gap-4 bg-[#F5F5F5] p-4"
                >
                  <span className="grid size-[72px] shrink-0 place-items-center bg-[#111111] font-display text-3xl font-extrabold text-white">{initials(current.name)}</span>
                  <span className="min-w-0">
                    <span className="block truncate text-lg font-semibold">{current.name}</span>
                    <span className="block text-sm text-[#595959]">{t(current.plan, current.planFallback)}</span>
                    {current.due ? (
                      <span className="mt-1 inline-block bg-[#FFE9E0] px-2 py-0.5 text-sm font-semibold text-[#A03008]">{t("home.demo_due", "Due")} {current.due}</span>
                    ) : (
                      <span className="mt-1 inline-flex items-center gap-1 bg-[#E3F6EA] px-2 py-0.5 text-sm font-semibold text-[#116B35]">
                        <Check className="size-3.5" strokeWidth={3} /> {t("home.demo_paid", "Paid")}
                      </span>
                    )}
                  </span>
                </motion.div>
              )}
            </AnimatePresence>
          </div>

          <ul className="mt-4 h-[132px] overflow-hidden border-t border-[#E0E0E0]">
            <AnimatePresence initial={false}>
              {arrived.map((a) => (
                <motion.li
                  key={a.name + run}
                  layout={still ? false : "position"}
                  initial={still ? false : { opacity: 0 }}
                  animate={{ opacity: 1, transition: { delay: still ? 0 : 0.25 } }}
                  className="flex h-11 items-center justify-between gap-3 border-b border-[#E0E0E0] text-sm"
                >
                  <span className="truncate font-medium">{a.name}</span>
                  <span className={a.due ? "font-semibold text-[#A03008]" : "text-[#595959]"}>
                    {a.due ? `${t("home.demo_due", "Due")} ${a.due}` : t("home.demo_paid", "Paid")}
                  </span>
                  <span className="ml-auto tabular-nums text-[#595959]">{a.time} am</span>
                </motion.li>
              ))}
            </AnimatePresence>
          </ul>
        </div>
      </div>
      {done && !still && (
        <button
          type="button"
          onClick={() => { setAt({ person: 0, typed: 0 }); setRun((n) => n + 1); }}
          className="absolute -bottom-12 right-0 inline-flex h-10 items-center gap-2 px-2 text-sm font-semibold text-[#111111] hover:underline"
        >
          <RotateCcw className="size-4" aria-hidden /> {t("home.demo_replay", "Play again")}
        </button>
      )}
    </div>
  );
}
