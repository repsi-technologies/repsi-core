"use client";

import { useState } from "react";
import Image from "next/image";
import Link from "next/link";
import { AnimatePresence, motion, useReducedMotion } from "framer-motion";

import { useTranslation } from "@/lib/i18n";
import { cn } from "@/lib/utils";

// Real screens from a demo gym. Retake them when those pages change (1200×750 at 1.5x).
const SCREENS = [
  { id: "checkin", title: "Check-in", text: "Members scan a QR code or type their mobile number on a tablet at the door. You see who is inside right now." },
  { id: "payments", title: "Payments and dues", text: "Record cash, UPI or card, give a numbered receipt, and see what each member still owes." },
  { id: "members", title: "Members and renewals", text: "Photos, plans, notes and history in one list. Filter the ones whose plan ends this week and remind them on WhatsApp." },
  { id: "reports", title: "Reports", text: "Income, dues, visits and expenses for any period. Download them as Excel or PDF for your accountant." },
] as const;

export function ProductTour() {
  const { t } = useTranslation();
  const still = useReducedMotion();
  const [active, setActive] = useState(0);
  const screen = SCREENS[active];

  function onKey(e: React.KeyboardEvent<HTMLDivElement>) {
    const step = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[e.key];
    if (!step) return;
    e.preventDefault();
    const next = (active + step + SCREENS.length) % SCREENS.length;
    setActive(next);
    document.getElementById(`tour-${SCREENS[next].id}`)?.focus();
  }

  return (
    <section id="why-repsi" className="scroll-mt-20 bg-[#F5F5F5] py-20 sm:py-28">
      <div className="mx-auto max-w-[1240px] px-5 sm:px-8">
        <h2 className="max-w-3xl text-[clamp(2.25rem,4.2vw,3.25rem)] text-[#111111]">{t("home.tour_title", "The whole gym on one screen")}</h2>
        <div className="mt-10 grid items-start gap-8 lg:grid-cols-[320px_minmax(0,1fr)] lg:gap-12">
          <div role="tablist" aria-label={t("home.tour_title", "The whole gym on one screen")} aria-orientation="vertical" onKeyDown={onKey}>
            {SCREENS.map((s, i) => {
              const on = i === active;
              return (
                <div key={s.id} className={cn("border-l-4 transition-colors", on ? "border-[#FF5A1F]" : "border-[#D6D6D6] hover:border-[#8A8A8A]")}>
                  <button
                    type="button"
                    role="tab"
                    id={`tour-${s.id}`}
                    aria-selected={on}
                    aria-controls="tour-panel"
                    tabIndex={on ? 0 : -1}
                    onClick={() => setActive(i)}
                    className={cn(
                      "block min-h-12 w-full px-5 py-3 text-left text-lg font-semibold focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F]",
                      on ? "text-[#111111]" : "text-[#595959] hover:text-[#111111]",
                    )}
                  >
                    {t(`home.tour_${s.id}`, s.title)}
                  </button>
                  <AnimatePresence initial={false}>
                    {on && (
                      <motion.p
                        initial={still ? false : { height: 0, opacity: 0 }}
                        animate={{ height: "auto", opacity: 1 }}
                        exit={still ? undefined : { height: 0, opacity: 0 }}
                        transition={{ duration: 0.25, ease: [0.22, 1, 0.36, 1] }}
                        className="overflow-hidden px-5 text-[#444444]"
                      >
                        <span className="block pb-4">{t(`home.tour_${s.id}_text`, s.text)}</span>
                      </motion.p>
                    )}
                  </AnimatePresence>
                </div>
              );
            })}
            <Link href="/features" className="mt-6 inline-block px-5 font-semibold text-[var(--brand-text)] underline underline-offset-4">
              {t("home.tour_all", "See every feature")}
            </Link>
          </div>

          <div id="tour-panel" role="tabpanel" aria-labelledby={`tour-${screen.id}`} className="relative aspect-[4/3] overflow-hidden border border-[#D6D6D6] bg-white shadow-[0_20px_40px_-24px_rgba(17,17,17,0.35)] sm:aspect-[8/5]">
            <AnimatePresence initial={false}>
              <motion.div
                key={screen.id}
                initial={still ? false : { opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
                transition={{ duration: 0.22 }}
                className="absolute inset-0"
              >
                <Image
                  src={`/images/product/${screen.id}.webp`}
                  alt={t("home.tour_alt", "REPSI screen: {name}", { name: t(`home.tour_${screen.id}`, screen.title) })}
                  fill
                  sizes="(min-width: 1024px) 820px, 100vw"
                  className="origin-top-left scale-[1.7] object-cover object-left-top sm:scale-100"
                />
              </motion.div>
            </AnimatePresence>
          </div>
        </div>
      </div>
    </section>
  );
}
