"use client";

import React from "react";
import Link from "next/link";
import { motion, useReducedMotion } from "framer-motion";
import { ArrowRight, CheckCircle2, Clock, MessageSquare } from "lucide-react";
import { useTranslation } from "@/lib/i18n";

export function FinalCtaSection() {
  const { t } = useTranslation();
  const shouldReduceMotion = useReducedMotion();

  return (
    <section className="relative w-full bg-[#FAF9F6] dark:bg-[#17191C] text-white py-16 sm:py-20 lg:py-24 overflow-hidden font-sans">
      <div className="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10">
        <div className="relative rounded-[28px] sm:rounded-[36px] bg-[#E25822] text-white p-8 sm:p-12 lg:p-16 shadow-xl shadow-[#E25822]/20 overflow-hidden">
          {/* Subtle Architectural Grid & Glow Accents */}
          <div
            aria-hidden
            className="pointer-events-none absolute inset-0 opacity-[0.14]"
            style={{
              backgroundImage:
                "linear-gradient(to right, rgba(255,255,255,0.25) 1px, transparent 1px), linear-gradient(to bottom, rgba(255,255,255,0.25) 1px, transparent 1px)",
              backgroundSize: "48px 48px",
              maskImage: "radial-gradient(ellipse 75% 75% at 50% 50%, #000 10%, transparent 100%)",
              WebkitMaskImage:
                "radial-gradient(ellipse 75% 75% at 50% 50%, #000 10%, transparent 100%)",
            }}
          />
          <div className="absolute -right-16 -top-16 w-80 h-80 bg-white/15 rounded-full blur-3xl pointer-events-none" />
          <div className="absolute -left-16 -bottom-16 w-80 h-80 bg-black/15 rounded-full blur-3xl pointer-events-none" />

          <div className="relative z-10 max-w-2xl mx-auto text-center space-y-5">
            <motion.h2
              initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 12 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ duration: 0.45 }}
              className="font-heading font-extrabold text-3xl sm:text-4xl lg:text-[44px] text-white tracking-tight leading-[1.12]"
            >
              {t("final_cta.headline", "Ready to simplify your daily operations?")}
            </motion.h2>

            <motion.p
              initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 10 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ duration: 0.45, delay: 0.08 }}
              className="text-sm sm:text-base lg:text-lg text-white/90 max-w-xl mx-auto leading-relaxed font-normal"
            >
              {t("final_cta.desc", "Bring your members, attendance, memberships and payments together with REPSI.")}
            </motion.p>

            <motion.div
              initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 10 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ duration: 0.45, delay: 0.16 }}
              className="flex flex-wrap items-center justify-center gap-3.5 pt-2"
            >
              <Link
                href="/signup"
                className="group inline-flex items-center justify-center gap-2 h-12 px-7 rounded-full bg-white hover:bg-[#FAF9F6] text-[#E25822] text-sm font-bold shadow-md shadow-black/10 transition-all duration-200 active:scale-95"
              >
                <span>{t("final_cta.get_started", "Get Started Free")}</span>
                <ArrowRight className="w-4 h-4 transition-transform duration-200 group-hover:translate-x-1" />
              </Link>

              <a
                href="#pricing"
                className="inline-flex items-center justify-center h-12 px-6 rounded-full bg-white/10 hover:bg-white/20 border border-white/30 text-white text-sm font-semibold backdrop-blur-sm transition-all duration-200 active:scale-95"
              >
                <span>{t("final_cta.explore_pricing", "Explore Pricing")}</span>
              </a>
            </motion.div>

            <div className="pt-6 border-t border-white/20 flex flex-wrap items-center justify-center gap-6 sm:gap-8 text-xs text-white/90">
              <div className="flex items-center gap-1.5">
                <CheckCircle2 className="w-4 h-4 text-white shrink-0" />
                <span>{t("final_cta.trial_badge", "14-day free trial")}</span>
              </div>
              <div className="flex items-center gap-1.5">
                <Clock className="w-4 h-4 text-white shrink-0" />
                <span>{t("final_cta.no_card", "No credit card required")}</span>
              </div>
              <div className="flex items-center gap-1.5">
                <MessageSquare className="w-4 h-4 text-white shrink-0" />
                <span>{t("final_cta.instant_setup", "Instant setup in 2 minutes")}</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
