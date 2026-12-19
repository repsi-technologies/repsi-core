"use client";

import React, { useState } from "react";
import { motion, AnimatePresence, useReducedMotion } from "framer-motion";
import { AlertCircle, ArrowRight, CheckCircle2 } from "lucide-react";
import { ImageWithSkeleton } from "@/components/ui/image-skeleton";
import { useTranslation } from "@/lib/i18n";

interface ProblemItem {
  id: string;
  number: string;
  tag: string;
  title: string;
  descriptionPoints: string[];
  summary: string;
  solution: string;
  imageSrc: string;
  imageAlt: string;
  badgeText: string;
  accentColor: string;
}

export function ProblemsSection() {
  const { t } = useTranslation();
  const shouldReduceMotion = useReducedMotion();
  const [activeId, setActiveId] = useState("records");

  const problemItems: ProblemItem[] = [
    {
      id: "records",
      number: "01",
      tag: t("problems.tag_records", "MEMBER INFORMATION"),
      title: t("problems.title_records", "Member information is scattered."),
      descriptionPoints: [
        t("problems.desc1_records", "Member details are spread across notebooks, spreadsheets and messaging apps."),
        t("problems.desc2_records", "Important contact information and membership history become difficult to find when you need it most."),
      ],
      summary: t("problems.summary_records", "Notebooks, Excel sheets & messaging chats"),
      solution: "Unified searchable directory with CSV import & instant phone lookup",
      imageSrc: "/images/scattered-records.jpg",
      imageAlt: "Member records, notebook, spreadsheet and phone scattered on a fitness reception desk",
      badgeText: t("problems.badge_records", "3+ disconnected apps just to check member status"),
      accentColor: "#FF5A1F",
    },
    {
      id: "attendance",
      number: "02",
      tag: t("problems.tag_attendance", "DAILY ATTENDANCE"),
      title: t("problems.title_attendance", "Manual attendance tracking takes time."),
      descriptionPoints: [
        t("problems.desc1_attendance", "Repetitive check-ins slow down daily front-desk operations during peak rush hours."),
        t("problems.desc2_attendance", "Inconsistent paper records make attendance harder to review and reconcile accurately."),
      ],
      summary: t("problems.summary_attendance", "Manual registers cause front-desk queues"),
      solution: "0.3s QR check-ins & real-time turnstile verification on every phone",
      imageSrc: "/images/manual-attendance.jpg",
      imageAlt: "Front-desk receptionist checking members into a fitness center using a paper register binder",
      badgeText: t("problems.badge_attendance", "Entry bottlenecks during 6–8 PM rush hour"),
      accentColor: "#D97706",
    },
    {
      id: "payments",
      number: "03",
      tag: t("problems.tag_payments", "PAYMENT FOLLOW-UP"),
      title: t("problems.title_payments", "Payments need constant follow-up."),
      descriptionPoints: [
        t("problems.desc1_payments", "Payment statuses are difficult to track across different notebooks, registers and bank records."),
        t("problems.desc2_payments", "Staff spend hours following up on pending payments and verifying unconfirmed receipts."),
      ],
      summary: t("problems.summary_payments", "Unclear dues & unverified UPI receipts"),
      solution: "Auto-reconciled Cashfree UPI, partial payment logs & instant PDF receipts",
      imageSrc: "/images/payment-followup.jpg",
      imageAlt: "Gym reception desk with payment receipts, pending dues register notebook and transaction receipt",
      badgeText: t("problems.badge_payments", "Unverified UPI receipts & uncollected dues"),
      accentColor: "#E11D48",
    },
    {
      id: "renewals",
      number: "04",
      tag: t("problems.tag_renewals", "MEMBERSHIP RENEWALS"),
      title: t("problems.title_renewals", "Membership renewals get missed."),
      descriptionPoints: [
        t("problems.desc1_renewals", "Expiry dates are difficult to monitor manually on paper calendars and static sheets."),
        t("problems.desc2_renewals", "Missed reminders lead to lapsed memberships and lost recurring renewal opportunities."),
      ],
      summary: t("problems.summary_renewals", "Overlooked expiry dates reduce retention"),
      solution: "Automated expiry queues & 1-click WhatsApp renewal reminders",
      imageSrc: "/images/renewal-calendar.jpg",
      imageAlt: "Paper desk calendar with sticky notes highlighting membership renewal deadlines and client files",
      badgeText: t("problems.badge_renewals", "Overdue memberships go unnoticed for weeks"),
      accentColor: "#7C3AED",
    },
  ];

  const activeItem = problemItems.find((item) => item.id === activeId) || problemItems[0];

  return (
    <section
      id="problems"
      className="relative w-full bg-[#F5F5F5] dark:bg-[#111111] text-[#111111] dark:text-[#F5F5F5] py-16 sm:py-24 lg:py-28 border-b border-[#E0E0E0] dark:border-[#2E2E2E] overflow-hidden"
    >
      <div className="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10">
        {/* Section Header */}
        <div className="max-w-3xl mx-auto text-center mb-10 sm:mb-14">
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-lg text-[11px] font-mono font-bold tracking-[0.14em] uppercase text-[var(--brand-text)] bg-[#EDEDED] dark:bg-[#FF5A1F]/15 border border-[#E0E0E0] dark:border-[#FF5A1F]/30 mb-4">
            Why Operators Switch
          </span>
          <motion.h2
            initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 14 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.45 }}
            className="font-heading font-extrabold text-3xl sm:text-4xl lg:text-[44px] text-[#111111] dark:text-[#F5F5F5] tracking-tight leading-[1.12] mb-4"
          >
            {t("problems.title_part1", "Behind every great fitness business,")}{" "}
            <span className="text-[var(--brand-text)]">{t("problems.title_part2", "there’s a lot to manage.")}</span>
          </motion.h2>

          <motion.p
            initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 12 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.45, delay: 0.08 }}
            className="text-sm sm:text-base lg:text-lg text-[#595959] dark:text-[#B0B0B0] leading-relaxed max-w-2xl mx-auto font-normal"
          >
            {t(
              "problems.subtitle_part1",
              "Members, attendance, payments, renewals, staff and daily operations can quickly become overwhelming across disconnected tools — until"
            )}{" "}
            <strong className="text-[#111111] dark:text-[#F5F5F5] font-semibold">
              {t("problems.subtitle_accent", "Repsi brings your entire fitness business all into one place")}
            </strong>
            .
          </motion.p>
        </div>

        {/* 2-Column Split Interactive Showcase */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 lg:gap-8 items-start">
          {/* Left: Selectable Challenge Stack */}
          <div className="lg:col-span-6 space-y-3" role="tablist" aria-label="Operational challenges">
            {problemItems.map((item) => {
              const isActive = item.id === activeItem.id;
              return (
                <button
                  key={item.id}
                  type="button"
                  role="tab"
                  aria-selected={isActive}
                  onClick={() => setActiveId(item.id)}
                  className={`w-full text-left rounded-2xl border p-4 sm:p-5 transition-all duration-200 cursor-pointer ${
                    isActive
                      ? "bg-white dark:bg-[#191919] border-[#FF5A1F] shadow-md shadow-[#FF5A1F]/8"
                      : "bg-white/60 dark:bg-[#191919]/50 border-[#E0E0E0] dark:border-[#2E2E2E] hover:bg-white dark:hover:bg-[#191919] hover:border-[#B8B8B8] dark:hover:border-[#4B5158]"
                  }`}
                >
                  <div className="flex items-start justify-between gap-3">
                    <div className="flex items-start gap-3.5 min-w-0">
                      <span
                        className={`font-mono text-xs font-bold px-2.5 py-1 rounded-lg border shrink-0 mt-0.5 ${
                          isActive
                            ? "bg-[#EDEDED] dark:bg-[#FF5A1F]/15 border-[#E0E0E0] dark:border-[#FF5A1F]/30 text-[var(--brand-text)]"
                            : "bg-[#F5F5F5] dark:bg-[#111111] border-[#E0E0E0] dark:border-[#2E2E2E] text-[#595959] dark:text-[#B0B0B0]"
                        }`}
                      >
                        {item.number}
                      </span>
                      <div className="min-w-0">
                        <span className="text-[10px] font-mono font-bold tracking-wider uppercase text-[#595959] dark:text-[#B0B0B0] block mb-0.5">
                          {item.tag}
                        </span>
                        <h3 className="font-heading font-bold text-base sm:text-lg text-[#111111] dark:text-[#F5F5F5] leading-snug">
                          {item.title}
                        </h3>
                        <p className="text-xs text-[#595959] dark:text-[#B0B0B0] mt-1">
                          {item.summary}
                        </p>
                      </div>
                    </div>
                    <ArrowRight
                      className={`w-4 h-4 shrink-0 mt-1 transition-transform ${
                        isActive ? "text-[var(--brand-text)] translate-x-0.5" : "text-[#B0B0B0]"
                      }`}
                      aria-hidden
                    />
                  </div>

                  {isActive && (
                    <div className="mt-4 pt-3.5 border-t border-[#E0E0E0] dark:border-[#2E2E2E] space-y-2">
                      {item.descriptionPoints.map((pt) => (
                        <div key={pt} className="flex items-start gap-2.5 text-xs sm:text-[13px] text-[#595959] dark:text-[#B0B0B0] leading-relaxed">
                          <span className="w-1.5 h-1.5 rounded-full bg-[#FF5A1F] shrink-0 mt-1.5" />
                          <span>{pt}</span>
                        </div>
                      ))}
                    </div>
                  )}
                </button>
              );
            })}
          </div>

          {/* Right: Editorial Visual + Before/After Resolution Card */}
          <div className="lg:col-span-6 lg:sticky lg:top-24">
            <AnimatePresence mode="wait">
              <motion.div
                key={activeItem.id}
                initial={shouldReduceMotion ? { opacity: 1 } : { opacity: 0, y: 8 }}
                animate={{ opacity: 1, y: 0 }}
                exit={shouldReduceMotion ? { opacity: 0 } : { opacity: 0, y: -8 }}
                transition={{ duration: 0.25 }}
                className="rounded-3xl bg-white dark:bg-[#191919] border border-[#E0E0E0] dark:border-[#2E2E2E] p-4 sm:p-5 shadow-lg shadow-black/[0.04]"
              >
                {/* Framed Image */}
                <div className="relative w-full aspect-[16/10] rounded-2xl overflow-hidden border border-[#E0E0E0] dark:border-[#2E2E2E] bg-[#EDEDED] dark:bg-[#111111]">
                  <ImageWithSkeleton
                    src={activeItem.imageSrc}
                    alt={activeItem.imageAlt}
                    fill
                    sizes="(max-width: 1024px) 100vw, 600px"
                    className="object-cover"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-black/65 via-black/15 to-transparent pointer-events-none" />
                  <div className="absolute bottom-3 left-3 right-3 bg-white/95 dark:bg-[#111111]/95 backdrop-blur-md px-3.5 py-2.5 rounded-xl border border-white/40 dark:border-[#2E2E2E] flex items-center gap-2.5 shadow-sm">
                    <AlertCircle className="w-4 h-4 text-[var(--brand-text)] shrink-0" />
                    <span className="text-xs font-semibold text-[#111111] dark:text-[#F5F5F5] truncate">
                      {activeItem.badgeText}
                    </span>
                  </div>
                </div>

                {/* With REPSI Resolution Strip */}
                <div className="mt-4 rounded-2xl bg-[#F5F5F5] dark:bg-[#111111] border border-[#E0E0E0] dark:border-[#2E2E2E] p-4 flex items-start gap-3">
                  <div className="w-8 h-8 rounded-xl bg-[#EDEDED] dark:bg-[#FF5A1F]/15 border border-[#E0E0E0] dark:border-[#FF5A1F]/30 text-[var(--brand-text)] flex items-center justify-center shrink-0">
                    <CheckCircle2 className="w-4 h-4" />
                  </div>
                  <div className="min-w-0">
                    <div className="text-[10px] font-mono font-bold uppercase tracking-wider text-[var(--brand-text)]">
                      With REPSI
                    </div>
                    <p className="text-xs sm:text-sm font-semibold text-[#111111] dark:text-[#F5F5F5] mt-0.5 leading-snug">
                      {activeItem.solution}
                    </p>
                  </div>
                </div>
              </motion.div>
            </AnimatePresence>
          </div>
        </div>

        {/* Bottom Transition Banner */}
        <div className="mt-10 sm:mt-14 text-center">
          <div className="inline-flex flex-wrap items-center justify-center gap-2 sm:gap-3 px-5 py-3 rounded-lg bg-white dark:bg-[#191919] border border-[#E0E0E0] dark:border-[#FF5A1F]/30 shadow-2xs text-xs sm:text-sm">
            <span className="font-heading font-extrabold text-[var(--brand-text)] tracking-wider uppercase">
              REPSI
            </span>
            <span className="text-[#B8B8B8] dark:text-[#4B5158] hidden sm:inline">•</span>
            <span className="text-[#111111] dark:text-[#F5F5F5] font-medium">
              {t("problems.banner_text", "Eliminating daily friction so your fitness business runs")}{" "}
              <span className="text-[var(--brand-text)] font-bold">
                {t("problems.banner_accent", "all in one place.")}
              </span>
            </span>
          </div>
        </div>
      </div>
    </section>
  );
}
