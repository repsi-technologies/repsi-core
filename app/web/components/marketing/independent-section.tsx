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
    <section id="personal" className="w-full bg-white py-20 sm:py-28 border-b border-[#E7E4DE]">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10 grid grid-cols-1 lg:grid-cols-12 gap-12 lg:gap-16 items-start">
        <motion.div
          initial={reduce ? false : { opacity: 0, y: 16 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.7, ease: EASE }}
          className="lg:col-span-5 lg:sticky lg:top-28"
        >
          <h2 className="font-heading font-extrabold text-3xl sm:text-4xl md:text-5xl text-[#191919] tracking-tight leading-[1.1]">
            Training on your own? <span className="text-[#E25822]">REPSI works without a gym.</span>
          </h2>
          <p className="mt-4 text-base sm:text-lg text-[#62666D] leading-relaxed">
            Personal mode gives you the same workout, nutrition and progress tools gym members get. Join a gym later and
            your history comes with you.
          </p>
          <div className="mt-7 flex flex-wrap gap-3">
            <Link
              href="/signup?mode=independent"
              className="group inline-flex items-center gap-2 h-11 px-6 rounded-full bg-[#E25822] hover:bg-[#C94715] text-white text-sm font-semibold shadow-sm shadow-[#E25822]/30 transition-[background-color,box-shadow] duration-200 hover:shadow-md"
            >
              Start personal fitness
              <ArrowRight className="w-4 h-4 transition-transform duration-200 group-hover:translate-x-1" aria-hidden />
            </Link>
            <Link
              href="#download"
              className="inline-flex items-center h-11 px-6 rounded-full border border-[#E7E4DE] bg-[#FAF9F6] hover:bg-[#F5F2ED] text-[#191919] text-sm font-semibold transition-colors"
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
                initial={reduce ? false : { opacity: 0, y: 20 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: "-40px" }}
                transition={{ duration: 0.6, delay: (i % 2) * 0.08, ease: EASE }}
                className="group rounded-[24px] bg-[#FAF9F6] border border-[#E7E4DE] p-6 transition-[background-color,box-shadow,transform] duration-300 hover:bg-white hover:shadow-lg hover:-translate-y-1"
              >
                <span className="w-11 h-11 rounded-xl bg-white border border-[#E7E4DE] text-[#E25822] flex items-center justify-center transition-colors duration-300 group-hover:bg-[#E25822] group-hover:text-white group-hover:border-[#E25822]">
                  <Icon className="w-5 h-5" aria-hidden />
                </span>
                <h3 className="mt-4 font-heading font-bold text-base text-[#191919]">{f.title}</h3>
                <p className="mt-1.5 text-sm text-[#62666D] leading-relaxed">{f.body}</p>
              </motion.div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
