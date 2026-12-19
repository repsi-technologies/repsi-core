"use client";

import React, { useState } from "react";
import Link from "next/link";
import Image from "next/image";
import { motion, AnimatePresence, useReducedMotion } from "framer-motion";
import {
  Users,
  CalendarCheck,
  RefreshCw,
  CreditCard,
  QrCode,
  BarChart3,
  ArrowRight,
  Check,
  ChevronLeft,
  ChevronRight,
} from "lucide-react";
import { useTranslation } from "@/lib/i18n";

interface FeatureModule {
  id: string;
  number: string;
  shortLabel: string;
  title: string;
  shortDesc: string;
  longDesc: string;
  icon: React.ComponentType<{ className?: string }>;
  imageSrc: string;
  imageAlt: string;
  highlights: string[];
  metricLabel: string;
  metricValue: string;
}

export function FlexCarouselFeatures() {
  const { t } = useTranslation();
  const [activeIndex, setActiveIndex] = useState(0);
  const shouldReduceMotion = useReducedMotion();

  const modules: FeatureModule[] = [
    {
      id: "members",
      number: "01",
      shortLabel: "Members",
      title: t("features_section.members_title", "Member Management"),
      shortDesc: t("features_section.members_short", "Organize member profiles, contact information, and membership records."),
      longDesc: t(
        "features_section.members_long",
        "Keep all member records, medical notes, emergency contacts, and active plans organized in a central, searchable directory. No more spreadsheets or lost paper files."
      ),
      icon: Users,
      imageSrc: "/images/scattered-records.jpg",
      imageAlt: "Member Management",
      highlights: [
        t("features_section.members_h1", "Comprehensive digital member profiles"),
        t("features_section.members_h2", "Instant search by name, phone or member ID"),
        t("features_section.members_h3", "Emergency contacts & health notes"),
        t("features_section.members_h4", "Active membership history & records"),
      ],
      metricLabel: "Directory Lookup",
      metricValue: "< 100ms search",
    },
    {
      id: "attendance",
      number: "02",
      shortLabel: "Attendance",
      title: t("features_section.attendance_title", "Attendance Tracking"),
      shortDesc: t("features_section.attendance_short", "Record and review member attendance efficiently."),
      longDesc: t(
        "features_section.attendance_long",
        "Fast check-in workflow for front-desk staff or automated turnstiles. Eliminate rush-hour entry bottlenecks and get accurate attendance counts in real time."
      ),
      icon: CalendarCheck,
      imageSrc: "/images/manual-attendance.jpg",
      imageAlt: "Attendance Tracking",
      highlights: [
        t("features_section.attendance_h1", "1-second QR or manual front-desk check-in"),
        t("features_section.attendance_h2", "Real-time live gym occupancy count"),
        t("features_section.attendance_h3", "Daily attendance logs & peak-hour metrics"),
        t("features_section.attendance_h4", "Automated alerts for lapsed members"),
      ],
      metricLabel: "Gate Check-in",
      metricValue: "0.28s verified",
    },
    {
      id: "renewals",
      number: "03",
      shortLabel: "Renewals",
      title: t("features_section.renewals_title", "Memberships & Renewals"),
      shortDesc: t("features_section.renewals_short", "Manage membership plans, expiry dates, and renewal workflows."),
      longDesc: t(
        "features_section.renewals_long",
        "Monitor expiring memberships before they lapse. Automate renewal reminders via WhatsApp and keep retention rates high with customizable plan structures."
      ),
      icon: RefreshCw,
      imageSrc: "/images/renewal-calendar.jpg",
      imageAlt: "Memberships & Renewals",
      highlights: [
        t("features_section.renewals_h1", "Flexible daily, monthly and annual plan tiers"),
        t("features_section.renewals_h2", "Upcoming expiry notifications & alerts"),
        t("features_section.renewals_h3", "1-click WhatsApp renewal reminder triggers"),
        t("features_section.renewals_h4", "Overdue and grace-period management"),
      ],
      metricLabel: "Expiry Alerts",
      metricValue: "Auto WhatsApp & SMS",
    },
    {
      id: "payments",
      number: "04",
      shortLabel: "Payments",
      title: t("features_section.payments_title", "Payments & Invoicing"),
      shortDesc: t("features_section.payments_short", "Track cash, UPI and card fees with automated receipt generation."),
      longDesc: t(
        "features_section.payments_long",
        "Streamline fee collections, manage partial payments, and issue professional receipts instantly. Keep your financial books clean and audit-ready."
      ),
      icon: CreditCard,
      imageSrc: "/images/payment-followup.jpg",
      imageAlt: "Payments & Invoicing",
      highlights: [
        t("features_section.payments_h1", "UPI, card and cash payment logging"),
        t("features_section.payments_h2", "Automated PDF and WhatsApp receipts"),
        t("features_section.payments_h3", "Pending dues tracking & reminder queues"),
        t("features_section.payments_h4", "GST-ready billing and tax invoicing"),
      ],
      metricLabel: "Receipts",
      metricValue: "Instant PDF & UPI",
    },
    {
      id: "passes",
      number: "05",
      shortLabel: "QR Passes",
      title: t("features_section.qr_title", "Digital QR Passes"),
      shortDesc: t("features_section.qr_short", "Frictionless digital entry passes directly on members' phones."),
      longDesc: t(
        "features_section.qr_long",
        "Provide members with dynamic QR access codes for seamless check-in at front desk or turnstile scanners. Eliminates plastic cards and entry disputes."
      ),
      icon: QrCode,
      imageSrc: "/images/reception-turnstile.jpg",
      imageAlt: "Digital QR Passes",
      highlights: [
        t("features_section.qr_h1", "Dynamic anti-screenshot digital QR passes"),
        t("features_section.qr_h2", "Instant photo and status verification"),
        t("features_section.qr_h3", "Works seamlessly with gym turnstiles"),
        t("features_section.qr_h4", "Zero plastic card printing expenses"),
      ],
      metricLabel: "Pass Security",
      metricValue: "Dynamic Rotating QR",
    },
    {
      id: "analytics",
      number: "06",
      shortLabel: "Financials",
      title: t("features_section.reports_title", "Reports & Financials"),
      shortDesc: t("features_section.reports_short", "Actionable insights into revenue, member growth, and gym operations."),
      longDesc: t(
        "features_section.reports_long",
        "Clear, visual dashboards showing daily revenue collections, member retention trends, and class attendance to help you make informed business decisions."
      ),
      icon: BarChart3,
      imageSrc: "/images/gym-sunset-weights.jpg",
      imageAlt: "Reports & Financials",
      highlights: [
        t("features_section.reports_h1", "Real-time daily collection dashboards"),
        t("features_section.reports_h2", "Monthly revenue & P&L summaries"),
        t("features_section.reports_h3", "Member retention and churn analysis"),
        t("features_section.reports_h4", "CSV and Excel exports for accounting"),
      ],
      metricLabel: "Audit Exports",
      metricValue: "CSV, Excel & P&L",
    },
  ];

  const active = modules[activeIndex] || modules[0];
  const ActiveIcon = active.icon;

  return (
    <section
      id="features"
      className="relative w-full bg-white dark:bg-[#191919] text-[#111111] dark:text-[#F5F5F5] py-16 sm:py-24 lg:py-28 border-b border-[#E0E0E0] dark:border-[#2E2E2E] overflow-hidden"
    >
      <div className="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto mb-8 sm:mb-12">
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-lg text-[11px] font-mono font-bold tracking-[0.14em] uppercase text-[var(--brand-text)] bg-[#EDEDED] dark:bg-[#FF5A1F]/15 border border-[#E0E0E0] dark:border-[#FF5A1F]/30 mb-4">
            Core Platform
          </span>
          <motion.h2
            initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 14 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.45 }}
            className="font-heading font-extrabold text-3xl sm:text-4xl lg:text-[44px] text-[#111111] dark:text-[#F5F5F5] tracking-tight leading-[1.12] mb-3"
          >
            {t("features_section.section_title", "Everything your gym needs, built into one platform.")}
          </motion.h2>
          <motion.p
            initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 12 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.45, delay: 0.08 }}
            className="text-sm sm:text-base lg:text-lg text-[#595959] dark:text-[#B0B0B0] leading-relaxed max-w-2xl mx-auto font-normal"
          >
            {t(
              "features_section.section_subtitle",
              "Designed from real gym floor workflows to help you save time, reduce missed payments, and give members a seamless experience."
            )}
          </motion.p>
        </div>

        {/* Interactive Module Pill Bar */}
        <div
          role="tablist"
          aria-label="REPSI Platform Modules"
          className="flex items-center justify-start sm:justify-center gap-2 overflow-x-auto pb-2 mb-6 sm:mb-8 no-scrollbar"
        >
          {modules.map((mod, idx) => {
            const Icon = mod.icon;
            const isSelected = idx === activeIndex;
            return (
              <button
                key={mod.id}
                type="button"
                role="tab"
                aria-selected={isSelected}
                onClick={() => setActiveIndex(idx)}
                className={`inline-flex items-center gap-2 px-3.5 sm:px-4 py-2 rounded-lg text-xs font-semibold whitespace-nowrap shrink-0 border transition-all cursor-pointer ${
                  isSelected
                    ? "bg-[#111111] dark:bg-[#FF5A1F] text-white border-[#111111] dark:border-[#FF5A1F] shadow-sm"
                    : "bg-[#F5F5F5] dark:bg-[#111111] text-[#595959] dark:text-[#B0B0B0] border-[#E0E0E0] dark:border-[#2E2E2E] hover:text-[#111111] dark:hover:text-[#F5F5F5]"
                }`}
              >
                <Icon className="w-3.5 h-3.5 shrink-0" />
                <span>{mod.shortLabel}</span>
              </button>
            );
          })}
        </div>

        {/* Unified SaaS Module Showcase Card */}
        <div className="rounded-lg sm:rounded-lg border border-[#E0E0E0] dark:border-[#2E2E2E] bg-[#F5F5F5] dark:bg-[#111111] p-4 sm:p-6 lg:p-8 shadow-lg shadow-black/[0.03]">
          <AnimatePresence mode="wait">
            <motion.div
              key={active.id}
              initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 8 }}
              animate={{ opacity: 1, y: 0 }}
              exit={shouldReduceMotion ? { opacity: 0 } : { opacity: 0, y: -8 }}
              transition={{ duration: 0.25 }}
              className="grid grid-cols-1 lg:grid-cols-12 gap-6 lg:gap-8 items-center"
            >
              {/* Left Info & Highlights */}
              <div className="lg:col-span-6 space-y-5">
                <div className="flex items-center gap-3">
                  <div className="w-11 h-11 rounded-2xl bg-[#EDEDED] dark:bg-[#FF5A1F]/15 border border-[#E0E0E0] dark:border-[#FF5A1F]/30 text-[var(--brand-text)] flex items-center justify-center shrink-0">
                    <ActiveIcon className="w-5 h-5" />
                  </div>
                  <div>
                    <span className="font-mono text-[10px] font-bold uppercase tracking-wider text-[var(--brand-text)] block">
                      MODULE {active.number} OF 06
                    </span>
                    <h3 className="font-heading font-extrabold text-xl sm:text-2xl text-[#111111] dark:text-[#F5F5F5]">
                      {active.title}
                    </h3>
                  </div>
                </div>

                <p className="text-sm sm:text-[15px] text-[#595959] dark:text-[#B0B0B0] leading-relaxed">
                  {active.longDesc}
                </p>

                {/* Verified Capabilities Grid */}
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 pt-1">
                  {active.highlights.map((h) => (
                    <div
                      key={h}
                      className="flex items-start gap-2.5 bg-white dark:bg-[#191919] border border-[#E0E0E0] dark:border-[#2E2E2E] rounded-xl p-3 text-xs text-[#111111] dark:text-[#F5F5F5] font-medium"
                    >
                      <span className="w-4 h-4 rounded-full bg-[#EDEDED] dark:bg-[#FF5A1F]/20 text-[var(--brand-text)] flex items-center justify-center shrink-0 mt-0.5">
                        <Check className="w-2.5 h-2.5 stroke-[3]" />
                      </span>
                      <span className="leading-snug">{h}</span>
                    </div>
                  ))}
                </div>

                {/* Controls & Explore Link */}
                <div className="flex flex-wrap items-center justify-between gap-4 pt-2">
                  <Link
                    href="/features"
                    className="group inline-flex items-center gap-1.5 text-xs sm:text-sm font-semibold text-[var(--brand-text)] hover:text-[#E04A12] transition-colors"
                  >
                    <span>Explore all features</span>
                    <ArrowRight className="w-4 h-4 transition-transform group-hover:translate-x-1" />
                  </Link>

                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() =>
                        setActiveIndex((prev) => (prev - 1 + modules.length) % modules.length)
                      }
                      aria-label="Previous module"
                      className="w-9 h-9 rounded-full bg-white dark:bg-[#191919] border border-[#E0E0E0] dark:border-[#2E2E2E] flex items-center justify-center text-[#111111] dark:text-[#F5F5F5] hover:border-[#FF5A1F] hover:text-[var(--brand-text)] transition-colors cursor-pointer"
                    >
                      <ChevronLeft className="w-4 h-4" />
                    </button>
                    <button
                      type="button"
                      onClick={() => setActiveIndex((prev) => (prev + 1) % modules.length)}
                      aria-label="Next module"
                      className="w-9 h-9 rounded-full bg-white dark:bg-[#191919] border border-[#E0E0E0] dark:border-[#2E2E2E] flex items-center justify-center text-[#111111] dark:text-[#F5F5F5] hover:border-[#FF5A1F] hover:text-[var(--brand-text)] transition-colors cursor-pointer"
                    >
                      <ChevronRight className="w-4 h-4" />
                    </button>
                  </div>
                </div>
              </div>

              {/* Right High-Res Preview Frame */}
              <div className="lg:col-span-6">
                <div className="relative w-full aspect-[16/11] rounded-2xl overflow-hidden border border-[#E0E0E0] dark:border-[#2E2E2E] bg-[#EDEDED] dark:bg-[#191919] shadow-md">
                  <Image
                    src={active.imageSrc}
                    alt={active.imageAlt}
                    fill
                    sizes="(max-width: 1024px) 100vw, 560px"
                    className="object-cover"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-black/75 via-black/20 to-transparent pointer-events-none" />

                  <div className="absolute bottom-3.5 left-3.5 right-3.5 flex items-end justify-between gap-3">
                    <div className="bg-white/95 dark:bg-[#111111]/95 backdrop-blur-md border border-white/40 dark:border-[#2E2E2E] rounded-xl px-3.5 py-2.5 shadow-sm">
                      <div className="text-[10px] font-mono uppercase tracking-wider text-[#595959] dark:text-[#B0B0B0]">
                        {active.metricLabel}
                      </div>
                      <div className="text-xs sm:text-sm font-bold text-[#111111] dark:text-[#F5F5F5]">
                        {active.metricValue}
                      </div>
                    </div>

                    <div className="hidden sm:flex items-center gap-1.5 bg-black/55 backdrop-blur-md px-3 py-1.5 rounded-lg text-[11px] font-medium text-white">
                      {modules.map((m, idx) => (
                        <button
                          key={m.id}
                          type="button"
                          onClick={() => setActiveIndex(idx)}
                          aria-label={`Select ${m.shortLabel}`}
                          className={`h-1.5 rounded-full transition-all cursor-pointer ${
                            idx === activeIndex ? "w-5 bg-[#FF5A1F]" : "w-1.5 bg-white/45 hover:bg-white/80"
                          }`}
                        />
                      ))}
                    </div>
                  </div>
                </div>
              </div>
            </motion.div>
          </AnimatePresence>
        </div>
      </div>
    </section>
  );
}

export default FlexCarouselFeatures;
