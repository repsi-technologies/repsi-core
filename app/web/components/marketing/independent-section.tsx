"use client";

import Link from "next/link";
import { motion, useReducedMotion } from "framer-motion";
import { ArrowRight, Dumbbell, Droplets, LineChart, Salad, Sparkles, Trophy } from "lucide-react";

const EASE = [0.22, 1, 0.36, 1] as const;

const FEATURES = [
  { icon: Dumbbell, title: "Plans and workout logging", body: "Build your own plans, log sets and reps, and see what you lifted last time." },
  { icon: Salad, title: "Meals and macros", body: "Daily calorie and protein targets, food logs and saved meals." },
  { icon: Droplets, title: "Water tracking", body: "One tap per glass, with your daily total right on the home screen." },
  { icon: LineChart, title: "Measurements and progress", body: "Weight and body measurements with trends you can actually read." },
  { icon: Trophy, title: "Streaks and achievements", body: "Milestones that reward showing up, not just lifting heavy." },
  { icon: Sparkles, title: "AI coach", body: "Suggestions based on your own history, never your private details." },
];

/** Homepage pitch for independent (no-gym) mode. */
export function IndependentSection() {
  const reduce = useReducedMotion();
  return (
    <section
      id="personal"
      className="w-full bg-white dark:bg-[#191919] py-16 sm:py-24 lg:py-28 border-b border-[#E0E0E0] dark:border-[#2E2E2E]"
    >
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10 grid grid-cols-1 lg:grid-cols-12 gap-10 lg:gap-14 items-start">
        <motion.div
          initial={reduce ? false : { opacity: 0, y: 16 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.6, ease: EASE }}
          className="lg:col-span-5 lg:sticky lg:top-28"
        >
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-lg text-[11px] font-mono font-bold tracking-[0.14em] uppercase text-[var(--brand-text)] bg-[#EDEDED] dark:bg-[#FF5A1F]/15 border border-[#E0E0E0] dark:border-[#FF5A1F]/30 mb-4">
            Personal Mode
          </span>
          <h2 className="font-heading font-extrabold text-3xl sm:text-4xl lg:text-[42px] text-[#111111] dark:text-[#F5F5F5] tracking-tight leading-[1.1]">
            Training on your own? <span className="text-[var(--brand-text)]">REPSI works without a gym.</span>
          </h2>
          <p className="mt-4 text-sm sm:text-base lg:text-lg text-[#595959] dark:text-[#B0B0B0] leading-relaxed">
            Personal mode gives you the same workout, nutrition and progress tools gym members get. Join a gym later and
            your history comes with you.
          </p>
          <div className="mt-7 flex flex-wrap gap-3">
            <Link
              href="/signup?mode=independent"
              className="group inline-flex items-center gap-2 h-11 px-6 rounded-lg bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] text-sm font-semibold shadow-sm transition-all duration-200 hover:shadow-md"
            >
              <span>Start personal fitness</span>
              <ArrowRight className="w-4 h-4 transition-transform duration-200 group-hover:translate-x-1" aria-hidden />
            </Link>
            <Link
              href="#download"
              className="inline-flex items-center h-11 px-6 rounded-lg border border-[#E0E0E0] dark:border-[#2E2E2E] bg-[#F5F5F5] dark:bg-[#111111] hover:bg-[#EDEDED] dark:hover:bg-[#262626] text-[#111111] dark:text-[#F5F5F5] text-sm font-semibold transition-colors"
            >
              Get the app
            </Link>
          </div>
        </motion.div>

        <div className="lg:col-span-7 grid grid-cols-1 sm:grid-cols-2 gap-4">
          {FEATURES.map((f, i) => {
            const Icon = f.icon;
            return (
              <motion.div
                key={f.title}
                initial={reduce ? false : { opacity: 0, y: 18 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: "-40px" }}
                transition={{ duration: 0.5, delay: (i % 2) * 0.06, ease: EASE }}
                className="group rounded-3xl bg-[#F5F5F5] dark:bg-[#111111] border border-[#E0E0E0] dark:border-[#2E2E2E] p-6 transition-all duration-200 hover:bg-white dark:hover:bg-[#262626] hover:shadow-lg hover:-translate-y-0.5"
              >
                <span className="w-11 h-11 rounded-xl bg-white dark:bg-[#191919] border border-[#E0E0E0] dark:border-[#2E2E2E] text-[var(--brand-text)] flex items-center justify-center transition-colors duration-200 group-hover:bg-[#FF5A1F] group-hover:text-white group-hover:border-[#FF5A1F]">
                  <Icon className="w-5 h-5" aria-hidden />
                </span>
                <h3 className="mt-4 font-heading font-bold text-base text-[#111111] dark:text-[#F5F5F5]">
                  {f.title}
                </h3>
                <p className="mt-1.5 text-sm text-[#595959] dark:text-[#B0B0B0] leading-relaxed">
                  {f.body}
                </p>
              </motion.div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
