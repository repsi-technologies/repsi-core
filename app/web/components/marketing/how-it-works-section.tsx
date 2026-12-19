"use client";

import React from "react";
import Link from "next/link";
import { motion, useReducedMotion } from "framer-motion";
import {
  Building2,
  Users,
  CalendarCheck,
  TrendingUp,
  ArrowRight,
  CheckCircle2,
} from "lucide-react";

interface Step {
  number: string;
  title: string;
  tagline: string;
  description: string;
  icon: React.ComponentType<{ className?: string }>;
  details: string[];
}

export function HowItWorksSection() {
  const shouldReduceMotion = useReducedMotion();

  const steps: Step[] = [
    {
      number: "01",
      title: "Create your REPSI workspace",
      tagline: "2-minute setup for your facility",
      description:
        "Sign up and configure your fitness business profile. Set up the workspace for your gym, studio, or sports academy.",
      icon: Building2,
      details: [
        "Add facility name, logo & branch locations",
        "Set daily opening & peak training hours",
        "Invite front-desk & administrative staff",
        "Instant cloud activation with zero local server",
      ],
    },
    {
      number: "02",
      title: "Set up your plans and members",
      tagline: "Import existing roster or start fresh",
      description:
        "Configure available membership plans and add member details. Import existing member records via CSV instead of entering them individually.",
      icon: Users,
      details: [
        "Custom packages (Monthly, Quarterly, Annual, PT)",
        "One-click CSV / Excel member roster import",
        "Auto-generate digital passes with unique QR codes",
        "Send welcome message with digital pass to members",
      ],
    },
    {
      number: "03",
      title: "Manage daily operations",
      tagline: "Automate front desk, check-ins & collections",
      description:
        "Use REPSI to record attendance, monitor membership status and manage payment records according to your workflow.",
      icon: CalendarCheck,
      details: [
        "0.3s QR code turnstile & front-desk check-in",
        "Real-time turnstile sync to block expired accounts",
        "Collect via Cashfree UPI auto-debit or manual cash",
        "Automatic WhatsApp fee receipts delivered instantly",
      ],
    },
    {
      number: "04",
      title: "Review and improve",
      tagline: "Live insights & proactive renewals",
      description:
        "Use available reports and dashboard insights to understand activity and identify the tasks that need attention.",
      icon: TrendingUp,
      details: [
        "Daily check-ins, peak hours & capacity trends",
        "Upcoming expiries & 1-click renewal links",
        "Gross revenue, outstanding dues & settlements",
        "Export monthly financial reports for audits",
      ],
    },
  ];

  return (
    <section
      id="how-it-works"
      className="relative w-full bg-[#F5F5F5] dark:bg-[#111111] text-[#111111] dark:text-[#F5F5F5] py-16 sm:py-24 lg:py-28 border-b border-[#E0E0E0] dark:border-[#2E2E2E] overflow-hidden"
    >
      <div className="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto mb-12 sm:mb-16">
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-lg text-[11px] font-mono font-bold tracking-[0.14em] uppercase text-[var(--brand-text)] bg-[#EDEDED] dark:bg-[#FF5A1F]/15 border border-[#E0E0E0] dark:border-[#FF5A1F]/30 mb-4">
            How REPSI Works
          </span>

          <motion.h2
            initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 14 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.45 }}
            className="font-heading font-extrabold text-3xl sm:text-4xl lg:text-[44px] text-[#111111] dark:text-[#F5F5F5] tracking-tight leading-[1.12] mb-4"
          >
            From setup to smoother <span className="text-[var(--brand-text)]">daily operations.</span>
          </motion.h2>

          <motion.p
            initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 12 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.45, delay: 0.08 }}
            className="text-sm sm:text-base lg:text-lg text-[#595959] dark:text-[#B0B0B0] max-w-2xl mx-auto leading-relaxed font-normal"
          >
            Set up your workspace, organize your members and start managing your business in one place.
          </motion.p>
        </div>

        {/* Four Workflow Cards */}
        <div className="grid grid-cols-1 md:grid-cols-2 gap-6 sm:gap-7 mb-12 sm:mb-14">
          {steps.map((step, index) => {
            const Icon = step.icon;

            return (
              <motion.div
                key={step.number}
                initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 18 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: "-50px" }}
                transition={{ duration: 0.4, delay: index * 0.06 }}
                className="bg-white dark:bg-[#191919] rounded-3xl border border-[#E0E0E0] dark:border-[#2E2E2E] p-6 sm:p-7 shadow-xs hover:shadow-lg transition-all flex flex-col justify-between group"
              >
                <div>
                  <div className="flex items-center justify-between mb-4">
                    <span className="font-mono text-xs font-bold text-[var(--brand-text)] bg-[#EDEDED] dark:bg-[#FF5A1F]/15 border border-[#E0E0E0] dark:border-[#FF5A1F]/30 px-3 py-1 rounded-lg">
                      STEP {step.number}
                    </span>
                    <div className="w-10 h-10 rounded-xl bg-[#F5F5F5] dark:bg-[#111111] text-[#595959] dark:text-[#B0B0B0] group-hover:bg-[#EDEDED] dark:group-hover:bg-[#FF5A1F]/15 group-hover:text-[var(--brand-text)] border border-[#E0E0E0] dark:border-[#2E2E2E] group-hover:border-[#E0E0E0] flex items-center justify-center transition-colors">
                      <Icon className="w-5 h-5" />
                    </div>
                  </div>

                  <h3 className="font-heading font-bold text-lg sm:text-xl text-[#111111] dark:text-[#F5F5F5] leading-snug mb-1">
                    {step.title}
                  </h3>
                  <div className="text-xs font-semibold text-[var(--brand-text)] mb-2.5">
                    {step.tagline}
                  </div>
                  <p className="text-xs sm:text-sm text-[#595959] dark:text-[#B0B0B0] leading-relaxed mb-5">
                    {step.description}
                  </p>

                  {/* Mini UI Preview inside each step */}
                  {index === 0 && (
                    <div className="bg-[#F5F5F5] dark:bg-[#111111] rounded-2xl border border-[#E0E0E0] dark:border-[#2E2E2E] p-3.5 mb-5 space-y-2 text-xs">
                      <div className="flex items-center justify-between pb-1.5 border-b border-[#E0E0E0] dark:border-[#2E2E2E]">
                        <span className="font-bold">Facility Profile</span>
                        <span className="font-mono text-emerald-700 dark:text-emerald-400 text-[10px] font-bold">2-Min Setup</span>
                      </div>
                      <div className="grid grid-cols-2 gap-2 text-[11px]">
                        <div className="bg-white dark:bg-[#191919] p-2.5 rounded-xl border border-[#E0E0E0] dark:border-[#2E2E2E]">
                          <div className="text-[9px] text-[#595959] dark:text-[#B0B0B0]">Facility Name</div>
                          <div className="font-semibold mt-0.5">Iron Forge Fitness</div>
                        </div>
                        <div className="bg-white dark:bg-[#191919] p-2.5 rounded-xl border border-[#E0E0E0] dark:border-[#2E2E2E]">
                          <div className="text-[9px] text-[#595959] dark:text-[#B0B0B0]">Branch</div>
                          <div className="font-semibold mt-0.5">Indiranagar, BLR</div>
                        </div>
                      </div>
                    </div>
                  )}

                  {index === 1 && (
                    <div className="bg-[#F5F5F5] dark:bg-[#111111] rounded-2xl border border-[#E0E0E0] dark:border-[#2E2E2E] p-3.5 mb-5 space-y-2 text-xs">
                      <div className="flex items-center justify-between pb-1.5 border-b border-[#E0E0E0] dark:border-[#2E2E2E]">
                        <span className="font-bold">Membership Catalog</span>
                        <span className="font-mono text-[var(--brand-text)] text-[10px] font-bold">CSV Import Ready</span>
                      </div>
                      <div className="space-y-1.5 text-[11px]">
                        <div className="bg-white dark:bg-[#191919] p-2.5 rounded-xl border border-[#E0E0E0] dark:border-[#2E2E2E] flex items-center justify-between">
                          <span className="font-semibold">Annual VIP All-Access</span>
                          <span className="font-mono font-bold text-emerald-700 dark:text-emerald-400 tabular-nums">₹24,000</span>
                        </div>
                        <div className="bg-white dark:bg-[#191919] p-2.5 rounded-xl border border-[#E0E0E0] dark:border-[#2E2E2E] flex items-center justify-between">
                          <span className="font-semibold">Quarterly Strength Pass</span>
                          <span className="font-mono font-bold text-emerald-700 dark:text-emerald-400 tabular-nums">₹7,500</span>
                        </div>
                      </div>
                    </div>
                  )}

                  {index === 2 && (
                    <div className="bg-[#F5F5F5] dark:bg-[#111111] rounded-2xl border border-[#E0E0E0] dark:border-[#2E2E2E] p-3.5 mb-5 space-y-2 text-xs">
                      <div className="flex items-center justify-between pb-1.5 border-b border-[#E0E0E0] dark:border-[#2E2E2E]">
                        <span className="font-bold">Live Operations Desk</span>
                        <span className="font-mono text-emerald-700 dark:text-emerald-400 text-[10px] font-bold">Turnstiles Active</span>
                      </div>
                      <div className="space-y-1.5 text-[11px]">
                        <div className="bg-white dark:bg-[#191919] p-2.5 rounded-xl border border-[#E0E0E0] dark:border-[#2E2E2E] flex items-center justify-between">
                          <span className="font-semibold">Arjun K. • Gate 1</span>
                          <span className="font-mono text-emerald-700 dark:text-emerald-400 font-bold">Verified 0.28s ✓</span>
                        </div>
                        <div className="bg-white dark:bg-[#191919] p-2.5 rounded-xl border border-[#E0E0E0] dark:border-[#2E2E2E] flex items-center justify-between">
                          <span className="font-semibold">Priya N. • Auto-Debit</span>
                          <span className="font-mono text-emerald-700 dark:text-emerald-400 font-bold">₹4,500 Settled ✓</span>
                        </div>
                      </div>
                    </div>
                  )}

                  {index === 3 && (
                    <div className="bg-[#F5F5F5] dark:bg-[#111111] rounded-2xl border border-[#E0E0E0] dark:border-[#2E2E2E] p-3.5 mb-5 space-y-2 text-xs">
                      <div className="flex items-center justify-between pb-1.5 border-b border-[#E0E0E0] dark:border-[#2E2E2E]">
                        <span className="font-bold">Weekly Performance</span>
                        <span className="font-mono text-emerald-700 dark:text-emerald-400 text-[10px] font-bold">+18% MoM Growth</span>
                      </div>
                      <div className="grid grid-cols-3 gap-1.5 text-[11px]">
                        <div className="bg-white dark:bg-[#191919] p-2 rounded-xl border border-[#E0E0E0] dark:border-[#2E2E2E] text-center">
                          <div className="text-[9px] text-[#595959] dark:text-[#B0B0B0]">Check-ins</div>
                          <div className="font-bold tabular-nums mt-0.5">1,482</div>
                        </div>
                        <div className="bg-white dark:bg-[#191919] p-2 rounded-xl border border-[#E0E0E0] dark:border-[#2E2E2E] text-center">
                          <div className="text-[9px] text-[#595959] dark:text-[#B0B0B0]">Collections</div>
                          <div className="font-bold text-emerald-700 dark:text-emerald-400 tabular-nums mt-0.5">₹3.42L</div>
                        </div>
                        <div className="bg-white dark:bg-[#191919] p-2 rounded-xl border border-[#E0E0E0] dark:border-[#2E2E2E] text-center">
                          <div className="text-[9px] text-[#595959] dark:text-[#B0B0B0]">Retention</div>
                          <div className="font-bold text-[var(--brand-text)] tabular-nums mt-0.5">94%</div>
                        </div>
                      </div>
                    </div>
                  )}
                </div>

                <div className="pt-4 border-t border-[#E0E0E0] dark:border-[#2E2E2E] grid grid-cols-1 sm:grid-cols-2 gap-2">
                  {step.details.map((detail) => (
                    <div key={detail} className="flex items-start gap-2 text-xs text-[#595959] dark:text-[#B0B0B0]">
                      <CheckCircle2 className="w-3.5 h-3.5 text-[var(--brand-text)] shrink-0 mt-0.5" />
                      <span className="leading-snug">{detail}</span>
                    </div>
                  ))}
                </div>
              </motion.div>
            );
          })}
        </div>

        {/* Workspace Creation Callout */}
        <div className="rounded-3xl bg-white dark:bg-[#191919] border border-[#E0E0E0] dark:border-[#2E2E2E] p-6 sm:p-8 shadow-xs flex flex-col md:flex-row items-center justify-between gap-6">
          <div className="text-center md:text-left">
            <h3 className="font-heading font-extrabold text-xl sm:text-2xl text-[#111111] dark:text-[#F5F5F5] mb-1.5">
              Your daily operations, organized in one place.
            </h3>
            <p className="text-xs sm:text-sm text-[#595959] dark:text-[#B0B0B0] max-w-xl">
              Start with a 14-day free trial and configure your facility workflow in under two minutes.
            </p>
          </div>
          <Link
            href="/signup"
            className="group shrink-0 inline-flex items-center justify-center gap-2 h-11 px-7 rounded-lg bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] text-sm font-semibold transition-all duration-200 shadow-md hover:shadow-lg active:scale-95"
          >
            <span>Create Your Workspace</span>
            <ArrowRight className="w-4 h-4 transition-transform duration-200 group-hover:translate-x-1" />
          </Link>
        </div>
      </div>
    </section>
  );
}
