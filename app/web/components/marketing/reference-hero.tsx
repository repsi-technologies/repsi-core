"use client";

import React, { useState } from "react";
import Link from "next/link";
import {
  Users,
  CalendarCheck,
  CreditCard,
  ArrowRight,
  Search,
  CheckCircle2,
  Settings,
  LayoutDashboard,
  BarChart3,
  QrCode,
  ShieldCheck,
  Wifi,
  Battery,
  Smartphone,
  Globe2,
  MessageSquare,
  Building2,
  Zap,
} from "lucide-react";
import { RepsiRLogo } from "@/components/ui/repsi-r-logo";
import { useTranslation } from "@/lib/i18n";

type HeroTab = "overview" | "checkins" | "payments";

export function ReferenceHero() {
  const { t } = useTranslation();
  const [activeTab, setActiveTab] = useState<HeroTab>("overview");

  const handleScrollToSection = (e: React.MouseEvent<HTMLAnchorElement>, id: string) => {
    e.preventDefault();
    const target = document.getElementById(id);
    if (target) {
      target.scrollIntoView({ behavior: "smooth" });
    }
  };

  return (
    <section className="relative w-full bg-[#FAF9F6] dark:bg-[#17191C] text-[#17191C] dark:text-[#F7F7F5] pt-24 sm:pt-28 lg:pt-32 pb-12 sm:pb-16 lg:pb-20 border-b border-[#E4E2DC] dark:border-[#3A3F45] overflow-hidden">
      {/* Subtle Architectural Grid & Warm Radial Glow */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 opacity-[0.45] dark:opacity-[0.18]"
        style={{
          backgroundImage:
            "linear-gradient(to right, rgba(228,226,220,0.45) 1px, transparent 1px), linear-gradient(to bottom, rgba(228,226,220,0.45) 1px, transparent 1px)",
          backgroundSize: "56px 56px",
          maskImage: "radial-gradient(ellipse 85% 65% at 50% 18%, #000 10%, transparent 100%)",
          WebkitMaskImage:
            "radial-gradient(ellipse 85% 65% at 50% 18%, #000 10%, transparent 100%)",
        }}
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute -top-24 left-1/2 -translate-x-1/2 w-[760px] h-[380px] rounded-full bg-[#E25822]/10 dark:bg-[#E25822]/16 blur-[120px]"
      />

      <div className="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10">
        {/* ───────────────────────────────────────────────────────────── */}
        {/* 01. CENTERED SAAS EDITORIAL HEADER                            */}
        {/* ───────────────────────────────────────────────────────────── */}
        <div className="max-w-3xl mx-auto text-center">
          {/* Top Eyebrow Pill */}
          <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-white dark:bg-[#24272B] border border-[#E4E2DC] dark:border-[#3A3F45] shadow-2xs text-xs font-medium text-[#6B6F76] dark:text-[#A6A8AC] mb-5 sm:mb-6">
            <span className="relative flex h-2 w-2">
              <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-[#E25822] opacity-75" />
              <span className="relative inline-flex rounded-full h-2 w-2 bg-[#E25822]" />
            </span>
            <span>{t("hero.built_for", "Built for fitness business owners")}</span>
            <span className="text-[#C9C7C1] dark:text-[#4B5158]" aria-hidden>·</span>
            <span className="font-semibold text-[#E25822]">v2.0</span>
          </div>

          {/* LCP Headline — server-rendered visible immediately */}
          <h1 className="display-heading font-heading font-extrabold text-[34px] xs:text-4xl sm:text-5xl lg:text-[56px] xl:text-[62px] text-[#17191C] dark:text-[#F7F7F5] leading-[1.06] tracking-[-0.03em] mb-4 sm:mb-5">
            <span className="sr-only">
              {t("hero.seo_h1", "Gym management software for gyms, studios & personal trainers")}:{" "}
            </span>
            {t("hero.headline_part1", "You run your")}{" "}
            {t("hero.headline_part2", "fitness business,")}{" "}
            <span className="block sm:inline text-[#E25822]">
              {t("hero.headline_part3", "we handle the")}{" "}
              <span className="relative inline-block whitespace-nowrap">
                {t("hero.headline_accent", "rest.")}
                <svg
                  className="absolute -bottom-1.5 sm:-bottom-2 left-0 w-full h-2.5 sm:h-3 text-[#E25822] overflow-visible pointer-events-none"
                  viewBox="0 0 100 12"
                  fill="none"
                  preserveAspectRatio="none"
                  aria-hidden="true"
                >
                  <path
                    d="M 2 8 L 14 2 L 26 10 L 38 2 L 50 10 L 62 2 L 74 10 L 86 2 L 98 8"
                    stroke="currentColor"
                    strokeWidth="3.2"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  />
                </svg>
              </span>
            </span>
          </h1>

          {/* Supporting Copy */}
          <p className="text-sm sm:text-base lg:text-lg text-[#6B6F76] dark:text-[#A6A8AC] leading-relaxed max-w-2xl mx-auto mb-6 sm:mb-7 font-normal">
            {t(
              "hero.subheading",
              "Members, attendance, memberships and payments. Everything in one place, so you can focus on growing your business."
            )}
          </p>

          {/* Primary & Secondary CTAs */}
          <div className="flex flex-wrap items-center justify-center gap-3 mb-5">
            <Link
              href="/signup"
              className="group inline-flex items-center justify-center gap-2 h-11 sm:h-12 px-6 sm:px-7 rounded-full bg-[#E25822] hover:bg-[#C94715] text-white text-sm font-semibold transition-all duration-200 shadow-md shadow-[#E25822]/25 hover:shadow-lg hover:shadow-[#E25822]/30 hover:-translate-y-0.5 active:translate-y-0 active:scale-[0.98]"
            >
              <span>{t("hero.cta_primary", "Get Started Free")}</span>
              <ArrowRight className="w-4 h-4 transition-transform duration-200 group-hover:translate-x-1" />
            </Link>

            <a
              href="#how-it-works"
              onClick={(e) => handleScrollToSection(e, "how-it-works")}
              className="group inline-flex items-center justify-center gap-2 h-11 sm:h-12 px-5 sm:px-6 rounded-full bg-white dark:bg-[#24272B] hover:bg-[#EFEEEA] dark:hover:bg-[#2E3237] border border-[#E4E2DC] dark:border-[#3A3F45] text-[#17191C] dark:text-[#F7F7F5] text-sm font-semibold shadow-2xs hover:-translate-y-0.5 transition-all duration-200 active:translate-y-0"
            >
              <span className="w-5 h-5 rounded-full bg-[#FDF1EB] dark:bg-[#E25822]/20 text-[#E25822] flex items-center justify-center text-[9px] pl-0.5 transition-transform duration-200 group-hover:scale-110">
                ▶
              </span>
              <span>{t("hero.cta_secondary", "See how it works")}</span>
            </a>
          </div>

          {/* Compact Trust & Android App Strip */}
          <div className="flex items-center justify-center gap-3 sm:gap-4 flex-wrap text-xs text-[#6B6F76] dark:text-[#A6A8AC] mb-10 sm:mb-12">
            <span>{t("hero.free_trial_note", "14-day free trial · No card needed")}</span>
            <span className="h-3 w-px bg-[#E4E2DC] dark:bg-[#3A3F45]" aria-hidden />
            <Link
              href="/download"
              className="inline-flex items-center gap-1.5 font-semibold text-[#17191C] dark:text-[#F7F7F5] hover:text-[#E25822] dark:hover:text-[#E25822] transition-colors"
            >
              <Smartphone className="w-3.5 h-3.5 text-[#E25822]" aria-hidden />
              <span>{t("hero.get_android_app", "Get the Android app")}</span>
              <ArrowRight className="w-3 h-3" aria-hidden />
            </Link>
          </div>
        </div>

        {/* ───────────────────────────────────────────────────────────── */}
        {/* 02. INTERACTIVE SAAS PRODUCT SHOWCASE (DESKTOP + MOBILE PASS) */}
        {/* ───────────────────────────────────────────────────────────── */}
        <div className="relative rounded-[28px] sm:rounded-[34px] bg-white/80 dark:bg-[#24272B]/70 backdrop-blur-md border border-[#E4E2DC] dark:border-[#3A3F45] p-3 sm:p-5 lg:p-6 shadow-[0_32px_70px_-20px_rgba(23,25,28,0.12)] dark:shadow-[0_32px_70px_-20px_rgba(0,0,0,0.55)]">
          {/* Interactive View Switcher Bar */}
          <div className="flex flex-col sm:flex-row items-center justify-between gap-3 pb-3 sm:pb-4 px-1">
            <div className="flex items-center gap-2">
              <div className="w-7 h-7 rounded-lg bg-[#FAF9F6] dark:bg-[#17191C] border border-[#E4E2DC] dark:border-[#3A3F45] flex items-center justify-center">
                <RepsiRLogo size={18} variant="light" animated={false} className="dark:hidden" />
                <RepsiRLogo size={18} variant="dark" animated={false} className="hidden dark:inline-flex" />
              </div>
              <span className="text-xs font-semibold text-[#17191C] dark:text-[#F7F7F5]">
                REPSI Workspace
              </span>
              <span className="hidden md:inline-block text-[11px] text-[#6B6F76] dark:text-[#A6A8AC] border-l border-[#E4E2DC] dark:border-[#3A3F45] pl-2">
                {t("hero.monitor_branch", "Central Branch • Main Facility")}
              </span>
            </div>

            {/* Interactive Tab Switcher */}
            <div
              role="tablist"
              aria-label="Preview workspace views"
              className="inline-flex items-center p-1 rounded-full bg-[#EFEEEA] dark:bg-[#17191C] border border-[#E4E2DC] dark:border-[#3A3F45]"
            >
              {[
                { id: "overview" as const, label: "Overview" },
                { id: "checkins" as const, label: "QR Check-ins" },
                { id: "payments" as const, label: "UPI & Dues" },
              ].map((tab) => {
                const active = activeTab === tab.id;
                return (
                  <button
                    key={tab.id}
                    type="button"
                    role="tab"
                    aria-selected={active}
                    onClick={() => setActiveTab(tab.id)}
                    className={`px-3 sm:px-4 py-1 rounded-full text-xs font-semibold transition-all cursor-pointer ${
                      active
                        ? "bg-white dark:bg-[#24272B] text-[#17191C] dark:text-[#F7F7F5] shadow-xs"
                        : "text-[#6B6F76] dark:text-[#A6A8AC] hover:text-[#17191C] dark:hover:text-[#F7F7F5]"
                    }`}
                  >
                    {tab.label}
                  </button>
                );
              })}
            </div>

            <div className="hidden sm:flex items-center gap-1.5 bg-[#FAF9F6] dark:bg-[#17191C] px-2.5 py-1 rounded-full border border-[#E4E2DC] dark:border-[#3A3F45]">
              <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 animate-pulse shrink-0" />
              <span className="text-[11px] font-semibold text-[#17191C] dark:text-[#F7F7F5] tabular-nums">
                {t("hero.monitor_live_full", "Live: 342 active")}
              </span>
            </div>
          </div>

          {/* Main Showcase Grid: Desktop App Window (8 cols) + Member Mobile Pass (4 cols) */}
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-4 lg:gap-5 items-stretch">
            {/* LEFT: Clean Desktop SaaS Application Frame */}
            <div className="lg:col-span-8 rounded-2xl border border-[#E4E2DC] dark:border-[#3A3F45] bg-[#FAF9F6] dark:bg-[#17191C] overflow-hidden flex flex-col justify-between shadow-sm">
              {/* App Window Chrome */}
              <div className="flex items-center justify-between px-3.5 py-2.5 bg-white dark:bg-[#24272B] border-b border-[#E4E2DC] dark:border-[#3A3F45]">
                <div className="flex items-center gap-2">
                  <div className="flex items-center gap-1.5">
                    <span className="w-2.5 h-2.5 rounded-full bg-[#FF5F56]/90" />
                    <span className="w-2.5 h-2.5 rounded-full bg-[#FFBD2E]/90" />
                    <span className="w-2.5 h-2.5 rounded-full bg-[#27C93F]/90" />
                  </div>
                  <span className="text-[11px] font-mono text-[#6B6F76] dark:text-[#A6A8AC] ml-2 hidden xs:inline">
                    my.repsi.app/dashboard
                  </span>
                </div>

                <div className="flex items-center gap-1.5 bg-[#FAF9F6] dark:bg-[#17191C] border border-[#E4E2DC] dark:border-[#3A3F45] rounded-lg px-2.5 py-1 text-[11px] text-[#6B6F76] dark:text-[#A6A8AC] w-44 sm:w-56">
                  <Search className="w-3 h-3 shrink-0" />
                  <span className="truncate">{t("hero.monitor_search", "Search members, dues...")}</span>
                </div>
              </div>

              {/* App Body */}
              <div className="grid grid-cols-12 flex-1">
                {/* Sidebar */}
                <div className="hidden sm:flex sm:col-span-3 flex-col gap-1 border-r border-[#E4E2DC] dark:border-[#3A3F45] bg-white dark:bg-[#24272B] p-2.5">
                  {[
                    { icon: LayoutDashboard, label: "Overview", tab: "overview" as const },
                    { icon: Users, label: "Members", badge: "342", tab: "overview" as const },
                    { icon: CalendarCheck, label: "Attendance", dot: true, tab: "checkins" as const },
                    { icon: CreditCard, label: "Payments", tab: "payments" as const },
                    { icon: BarChart3, label: "Analytics", tab: "overview" as const },
                    { icon: Settings, label: "Settings", tab: "overview" as const },
                  ].map((item) => {
                    const Icon = item.icon;
                    const isSelected =
                      (activeTab === "overview" && item.label === "Overview") ||
                      (activeTab === "checkins" && item.label === "Attendance") ||
                      (activeTab === "payments" && item.label === "Payments");
                    return (
                      <button
                        key={item.label}
                        type="button"
                        onClick={() => setActiveTab(item.tab)}
                        className={`w-full text-left text-[11px] font-medium px-2.5 py-1.5 rounded-lg flex items-center justify-between transition-colors cursor-pointer ${
                          isSelected
                            ? "bg-[#FDF1EB] dark:bg-[#E25822]/15 text-[#AC3A0E] dark:text-[#FF8A5B] font-semibold"
                            : "text-[#6B6F76] dark:text-[#A6A8AC] hover:bg-[#EFEEEA] dark:hover:bg-[#2E3237]"
                        }`}
                      >
                        <span className="flex items-center gap-2">
                          <Icon className="w-3.5 h-3.5 shrink-0" />
                          <span>{item.label}</span>
                        </span>
                        {item.badge && (
                          <span className="text-[9px] font-mono font-bold bg-[#EFEEEA] dark:bg-[#17191C] text-[#17191C] dark:text-[#F7F7F5] px-1.5 py-0.5 rounded">
                            {item.badge}
                          </span>
                        )}
                        {item.dot && <span className="w-1.5 h-1.5 rounded-full bg-emerald-500" />}
                      </button>
                    );
                  })}

                  <div className="mt-auto pt-2.5 border-t border-[#E4E2DC] dark:border-[#3A3F45] text-[10px] text-[#6B6F76] dark:text-[#A6A8AC] flex items-center gap-1.5 px-1">
                    <ShieldCheck className="w-3 h-3 text-emerald-600 dark:text-emerald-400 shrink-0" />
                    <span>Cloud Synced</span>
                  </div>
                </div>

                {/* Dynamic Tab Content */}
                <div className="col-span-12 sm:col-span-9 p-3.5 sm:p-4 flex flex-col justify-between gap-3">
                  {activeTab === "overview" && (
                    <>
                      {/* 3 Full-Width Metric Cards */}
                      <div className="grid grid-cols-3 gap-2.5">
                        <div className="bg-white dark:bg-[#24272B] p-2.5 sm:p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45]">
                          <div className="text-[10px] sm:text-[11px] text-[#6B6F76] dark:text-[#A6A8AC]">
                            {t("hero.monitor_members", "Members")}
                          </div>
                          <div className="flex items-baseline justify-between gap-1 mt-1">
                            <span className="text-base sm:text-xl font-bold font-heading tabular-nums">342</span>
                            <span className="text-[10px] font-semibold text-emerald-700 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-500/15 px-1.5 py-0.5 rounded-md">
                              +12%
                            </span>
                          </div>
                        </div>
                        <div className="bg-white dark:bg-[#24272B] p-2.5 sm:p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45]">
                          <div className="text-[10px] sm:text-[11px] text-[#6B6F76] dark:text-[#A6A8AC]">
                            {t("hero.monitor_checkins", "Check-ins")}
                          </div>
                          <div className="flex items-baseline justify-between gap-1 mt-1">
                            <span className="text-base sm:text-xl font-bold font-heading tabular-nums">118</span>
                            <span className="text-[10px] font-semibold text-emerald-700 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-500/15 px-1.5 py-0.5 rounded-md">
                              {t("hero.phone_active", "Active")}
                            </span>
                          </div>
                        </div>
                        <div className="bg-white dark:bg-[#24272B] p-2.5 sm:p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45]">
                          <div className="text-[10px] sm:text-[11px] text-[#6B6F76] dark:text-[#A6A8AC]">
                            {t("hero.monitor_collection", "Collection")}
                          </div>
                          <div className="flex items-baseline justify-between gap-1 mt-1">
                            <span className="text-base sm:text-xl font-bold font-heading tabular-nums">₹48.5K</span>
                            <span className="text-[10px] font-semibold text-[#E25822] bg-[#FDF1EB] dark:bg-[#E25822]/15 px-1.5 py-0.5 rounded-md">
                              {t("hero.monitor_today", "Today")}
                            </span>
                          </div>
                        </div>
                      </div>

                      {/* Chart + Live Turnstile Stream */}
                      <div className="grid grid-cols-1 md:grid-cols-12 gap-3 flex-1">
                        <div className="md:col-span-7 bg-white dark:bg-[#24272B] p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45] flex flex-col justify-between">
                          <div className="flex items-center justify-between text-xs mb-2">
                            <span className="font-semibold">{t("hero.monitor_attendance", "Attendance")}</span>
                            <span className="text-[#E25822] font-mono font-bold text-[11px]">
                              {t("hero.monitor_attendance_change", "+28 today")}
                            </span>
                          </div>
                          <div className="h-24 sm:h-28 w-full relative">
                            <svg className="w-full h-full overflow-visible" viewBox="0 0 240 80" preserveAspectRatio="none">
                              <defs>
                                <linearGradient id="heroAreaGrad" x1="0" y1="0" x2="0" y2="1">
                                  <stop offset="0%" stopColor="#E25822" stopOpacity="0.28" />
                                  <stop offset="100%" stopColor="#E25822" stopOpacity="0.0" />
                                </linearGradient>
                              </defs>
                              <line x1="0" y1="20" x2="240" y2="20" stroke="currentColor" strokeOpacity="0.08" strokeDasharray="3 3" />
                              <line x1="0" y1="45" x2="240" y2="45" stroke="currentColor" strokeOpacity="0.08" strokeDasharray="3 3" />
                              <line x1="0" y1="70" x2="240" y2="70" stroke="currentColor" strokeOpacity="0.08" strokeDasharray="3 3" />
                              <path
                                d="M 0,62 Q 35,54 70,40 T 140,28 T 190,18 T 240,10 L 240,80 L 0,80 Z"
                                fill="url(#heroAreaGrad)"
                              />
                              <path
                                d="M 0,62 Q 35,54 70,40 T 140,28 T 190,18 T 240,10"
                                fill="none"
                                stroke="#E25822"
                                strokeWidth="2.5"
                                strokeLinecap="round"
                              />
                              <circle cx="240" cy="10" r="3.5" fill="#E25822" />
                            </svg>
                          </div>
                          <div className="flex justify-between text-[10px] text-[#6B6F76] dark:text-[#A6A8AC] font-mono pt-1.5 border-t border-[#E4E2DC] dark:border-[#3A3F45]">
                            <span>Mon</span>
                            <span>Wed</span>
                            <span>Fri</span>
                            <span className="font-bold text-[#E25822]">{t("hero.monitor_today", "Today")}</span>
                          </div>
                        </div>

                        <div className="md:col-span-5 bg-white dark:bg-[#24272B] p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45] flex flex-col justify-between gap-2">
                          <div className="flex items-center justify-between">
                            <span className="font-semibold text-xs">
                              {t("hero.monitor_turnstile_live", "Turnstile 01 Live")}
                            </span>
                            <span className="w-2 h-2 rounded-full bg-emerald-500 animate-pulse" />
                          </div>
                          <div className="space-y-2 text-[11px]">
                            <div className="flex items-center justify-between gap-2 pb-1.5 border-b border-[#E4E2DC]/60 dark:border-[#3A3F45]">
                              <span className="font-medium truncate">Arjun Kumar</span>
                              <span className="text-emerald-700 dark:text-emerald-400 font-semibold bg-emerald-50 dark:bg-emerald-500/15 px-1.5 py-0.5 rounded text-[10px] shrink-0">
                                {t("hero.monitor_pass_verified", "Pass Verified")}
                              </span>
                            </div>
                            <div className="flex items-center justify-between gap-2 pb-1.5 border-b border-[#E4E2DC]/60 dark:border-[#3A3F45]">
                              <span className="font-medium truncate">Pooja V.</span>
                              <span className="text-[#E25822] font-semibold bg-[#FDF1EB] dark:bg-[#E25822]/15 px-1.5 py-0.5 rounded text-[10px] shrink-0">
                                {t("hero.monitor_renewed", "Renewed")}
                              </span>
                            </div>
                            <div className="flex items-center justify-between gap-2">
                              <span className="font-medium truncate">Rahul M.</span>
                              <span className="text-amber-700 dark:text-amber-300 font-semibold bg-amber-50 dark:bg-amber-500/15 px-1.5 py-0.5 rounded text-[10px] shrink-0">
                                {t("hero.monitor_due", "Due 3d")}
                              </span>
                            </div>
                          </div>
                          <div className="text-[10px] text-[#6B6F76] dark:text-[#A6A8AC] pt-1.5 border-t border-[#E4E2DC] dark:border-[#3A3F45] flex items-center justify-between">
                            <span>{t("hero.monitor_instant_sync", "Instant Mobile Sync Active")}</span>
                          </div>
                        </div>
                      </div>
                    </>
                  )}

                  {activeTab === "checkins" && (
                    <div className="flex flex-col justify-between gap-3 h-full">
                      <div className="grid grid-cols-2 sm:grid-cols-3 gap-2.5">
                        <div className="bg-white dark:bg-[#24272B] p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45]">
                          <div className="text-[11px] text-[#6B6F76] dark:text-[#A6A8AC]">Gate Speed</div>
                          <div className="text-lg font-bold font-heading tabular-nums mt-0.5">0.28s</div>
                        </div>
                        <div className="bg-white dark:bg-[#24272B] p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45]">
                          <div className="text-[11px] text-[#6B6F76] dark:text-[#A6A8AC]">Floor Occupancy</div>
                          <div className="text-lg font-bold font-heading tabular-nums mt-0.5">59% (118/200)</div>
                        </div>
                        <div className="col-span-2 sm:col-span-1 bg-white dark:bg-[#24272B] p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45]">
                          <div className="text-[11px] text-[#6B6F76] dark:text-[#A6A8AC]">Gate Status</div>
                          <div className="text-sm font-bold text-emerald-700 dark:text-emerald-400 mt-1 flex items-center gap-1.5">
                            <span className="w-2 h-2 rounded-full bg-emerald-500" />
                            <span>{t("hero.monitor_turnstile_online", "Gate 01: Turnstile Online")}</span>
                          </div>
                        </div>
                      </div>
                      <div className="bg-white dark:bg-[#24272B] p-3.5 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45] space-y-2.5">
                        <div className="flex items-center justify-between text-xs font-semibold">
                          <span>Recent QR Pass Scans</span>
                          <span className="text-[11px] font-mono text-emerald-700 dark:text-emerald-400">Anti-Screenshot Active</span>
                        </div>
                        {[
                          { name: "Arjun Kumar", plan: "Annual All-Access", time: "08:42 AM", ok: true },
                          { name: "Sneha Iyer", plan: "Quarterly Strength", time: "08:39 AM", ok: true },
                          { name: "Vikram S.", plan: "Expired 2d ago · Blocked", time: "08:36 AM", ok: false },
                        ].map((row) => (
                          <div
                            key={row.name}
                            className="flex items-center justify-between text-xs py-1.5 border-b last:border-b-0 border-[#E4E2DC]/60 dark:border-[#3A3F45]"
                          >
                            <div>
                              <span className="font-semibold">{row.name}</span>
                              <span className="text-[11px] text-[#6B6F76] dark:text-[#A6A8AC] ml-2">{row.plan}</span>
                            </div>
                            <span
                              className={`font-mono text-[11px] font-semibold px-2 py-0.5 rounded-md ${
                                row.ok
                                  ? "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400"
                                  : "bg-rose-50 dark:bg-rose-500/15 text-rose-700 dark:text-rose-400"
                              }`}
                            >
                              {row.ok ? `✓ ${row.time}` : "Renew prompt"}
                            </span>
                          </div>
                        ))}
                      </div>
                    </div>
                  )}

                  {activeTab === "payments" && (
                    <div className="flex flex-col justify-between gap-3 h-full">
                      <div className="grid grid-cols-2 sm:grid-cols-3 gap-2.5">
                        <div className="bg-white dark:bg-[#24272B] p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45]">
                          <div className="text-[11px] text-[#6B6F76] dark:text-[#A6A8AC]">UPI & Cashfree</div>
                          <div className="text-lg font-bold font-heading tabular-nums mt-0.5">₹38,200</div>
                        </div>
                        <div className="bg-white dark:bg-[#24272B] p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45]">
                          <div className="text-[11px] text-[#6B6F76] dark:text-[#A6A8AC]">Cash / Direct</div>
                          <div className="text-lg font-bold font-heading tabular-nums mt-0.5">₹10,300</div>
                        </div>
                        <div className="col-span-2 sm:col-span-1 bg-white dark:bg-[#24272B] p-3 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45]">
                          <div className="text-[11px] text-[#6B6F76] dark:text-[#A6A8AC]">WhatsApp Queue</div>
                          <div className="text-sm font-bold text-[#E25822] mt-1">
                            {t("hero.monitor_reminders_sent", "5 Due Reminders Sent")}
                          </div>
                        </div>
                      </div>
                      <div className="bg-white dark:bg-[#24272B] p-3.5 rounded-xl border border-[#E4E2DC] dark:border-[#3A3F45] space-y-2.5">
                        <div className="flex items-center justify-between text-xs font-semibold">
                          <span>Automated Ledger & Receipts</span>
                          <span className="text-[11px] font-mono text-[#6B6F76] dark:text-[#A6A8AC]">GST Ready</span>
                        </div>
                        {[
                          { name: "Pooja V.", mode: "UPI Auto-Pay", amt: "₹7,500", status: "Receipt Sent" },
                          { name: "Karthik R.", mode: "Cash at Desk", amt: "₹2,500", status: "Verified" },
                          { name: "Rahul M.", mode: "Expiring in 3d", amt: "₹4,500", status: "Reminder Sent" },
                        ].map((row) => (
                          <div
                            key={row.name}
                            className="flex items-center justify-between text-xs py-1.5 border-b last:border-b-0 border-[#E4E2DC]/60 dark:border-[#3A3F45]"
                          >
                            <div>
                              <span className="font-semibold">{row.name}</span>
                              <span className="text-[11px] text-[#6B6F76] dark:text-[#A6A8AC] ml-2">{row.mode}</span>
                            </div>
                            <div className="flex items-center gap-2">
                              <span className="font-mono font-bold tabular-nums">{row.amt}</span>
                              <span className="text-[10px] font-semibold bg-[#FDF1EB] dark:bg-[#E25822]/15 text-[#E25822] px-2 py-0.5 rounded-md">
                                {row.status}
                              </span>
                            </div>
                          </div>
                        ))}
                      </div>
                    </div>
                  )}

                  {/* Footer Operational Bar */}
                  <div className="flex flex-wrap items-center justify-between gap-2 text-[11px] text-[#6B6F76] dark:text-[#A6A8AC]">
                    <div className="flex items-center gap-3">
                      <span className="inline-flex items-center gap-1.5">
                        <span className="w-1.5 h-1.5 rounded-full bg-emerald-500" />
                        <span>{t("hero.monitor_turnstile_online", "Gate 01: Turnstile Online")}</span>
                      </span>
                      <span className="hidden sm:inline-flex items-center gap-1.5">
                        <span className="w-1.5 h-1.5 rounded-full bg-[#E25822]" />
                        <span>{t("hero.monitor_reminders_sent", "5 Due Reminders Sent")}</span>
                      </span>
                    </div>
                    <span className="font-mono text-[10px]">Zero spreadsheet sync</span>
                  </div>
                </div>
              </div>
            </div>

            {/* RIGHT: Member Mobile Pass Frame */}
            <div className="lg:col-span-4 rounded-2xl border border-[#E4E2DC] dark:border-[#3A3F45] bg-gradient-to-b from-[#FAF9F6] to-[#EFEEEA] dark:from-[#1B1E22] dark:to-[#17191C] p-4 sm:p-5 flex flex-col items-center justify-center relative overflow-hidden">
              {/* Mobile Device Frame */}
              <div className="w-full max-w-[238px] rounded-[30px] border-[5px] border-[#17191C] dark:border-[#3A3F45] bg-white dark:bg-[#24272B] shadow-[0_20px_45px_-12px_rgba(23,25,28,0.28)] overflow-hidden text-[#17191C] dark:text-[#F7F7F5] select-none">
                {/* Dynamic Island */}
                <div className="w-full pt-2 pb-1 flex justify-center">
                  <div className="w-16 h-2.5 bg-[#17191C] rounded-full flex items-center justify-end pr-1.5">
                    <div className="w-1 h-1 rounded-full bg-[#3A3F45]" />
                  </div>
                </div>

                {/* Status Bar */}
                <div className="px-4 flex items-center justify-between text-[9px] text-[#6B6F76] dark:text-[#A6A8AC] font-semibold">
                  <span>9:41</span>
                  <div className="flex items-center gap-1">
                    <Wifi className="w-2.5 h-2.5" />
                    <Battery className="w-3 h-3" />
                  </div>
                </div>

                {/* App Pass Content */}
                <div className="p-3 space-y-2.5">
                  <div className="flex items-center justify-between">
                    <span className="font-bold text-xs">{t("hero.phone_digital_pass", "Digital Pass")}</span>
                    <span className="text-[9px] font-bold text-emerald-700 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-500/15 border border-emerald-200 dark:border-emerald-500/30 px-2 py-0.5 rounded-full">
                      {t("hero.phone_active", "Active")}
                    </span>
                  </div>

                  {/* QR Box */}
                  <div className="bg-[#FAF9F6] dark:bg-[#17191C] border border-[#E4E2DC] dark:border-[#3A3F45] rounded-xl p-2.5 text-center space-y-1">
                    <div className="w-16 h-16 mx-auto bg-white rounded-lg p-1.5 flex items-center justify-center border border-[#E4E2DC] shadow-2xs">
                      <QrCode className="w-12 h-12 text-[#17191C]" />
                    </div>
                    <div className="text-xs font-bold leading-tight pt-1">Arjun Kumar</div>
                    <div className="text-[9px] text-[#6B6F76] dark:text-[#A6A8AC]">
                      REP-8842 · {t("hero.phone_pass_type", "Annual Pass")}
                    </div>
                    <div className="text-[8.5px] text-emerald-700 dark:text-emerald-400 font-semibold">
                      {t("hero.phone_valid_thru", "Valid thru Nov 2026")}
                    </div>
                  </div>

                  {/* Verified Badge */}
                  <div className="bg-emerald-50 dark:bg-emerald-500/15 border border-emerald-200 dark:border-emerald-500/30 px-2.5 py-1.5 rounded-lg flex items-center justify-between text-[9px] text-emerald-800 dark:text-emerald-300 font-semibold">
                    <span className="flex items-center gap-1">
                      <CheckCircle2 className="w-3 h-3 text-emerald-600 dark:text-emerald-400" />
                      <span>{t("hero.phone_verified_entry", "Turnstile 01 Verified")}</span>
                    </span>
                    <span className="font-mono">08:42</span>
                  </div>

                  {/* Stats */}
                  <div className="grid grid-cols-2 gap-1.5 text-center">
                    <div className="bg-[#FAF9F6] dark:bg-[#17191C] p-1.5 rounded-lg border border-[#E4E2DC] dark:border-[#3A3F45]">
                      <div className="text-[8px] text-[#6B6F76] dark:text-[#A6A8AC]">
                        {t("hero.phone_workouts", "Workouts")}
                      </div>
                      <div className="text-[10px] font-bold">
                        {t("hero.phone_workouts_count", "4 this wk")}
                      </div>
                    </div>
                    <div className="bg-[#FAF9F6] dark:bg-[#17191C] p-1.5 rounded-lg border border-[#E4E2DC] dark:border-[#3A3F45]">
                      <div className="text-[8px] text-[#6B6F76] dark:text-[#A6A8AC]">
                        {t("hero.phone_dues", "Dues")}
                      </div>
                      <div className="text-[10px] font-bold text-emerald-700 dark:text-emerald-400">
                        {t("hero.phone_dues_paid", "₹0 (Paid)")}
                      </div>
                    </div>
                  </div>

                  {/* Mini Tab Bar */}
                  <div className="flex items-center justify-around pt-1.5 border-t border-[#E4E2DC] dark:border-[#3A3F45] text-[9px] text-[#6B6F76] dark:text-[#A6A8AC]">
                    <span className="font-bold text-[#E25822]">{t("hero.phone_tab_pass", "Pass")}</span>
                    <span>{t("hero.phone_tab_activity", "Activity")}</span>
                    <span>{t("hero.phone_tab_workouts", "Workouts")}</span>
                    <span>{t("hero.phone_tab_profile", "Profile")}</span>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>

        {/* ───────────────────────────────────────────────────────────── */}
        {/* 03. FACTUAL CAPABILITY TRUST STRIP                            */}
        {/* ───────────────────────────────────────────────────────────── */}
        <div className="mt-8 sm:mt-10 grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-3 text-xs text-[#6B6F76] dark:text-[#A6A8AC]">
          {[
            { icon: Zap, label: "0.3s QR Turnstile Entry" },
            { icon: CreditCard, label: "UPI, Cashfree & GST Receipts" },
            { icon: MessageSquare, label: "WhatsApp Renewal Alerts" },
            { icon: Building2, label: "Multi-Branch Role Access" },
            { icon: Globe2, label: "English, Tamil, Hindi & Malayalam" },
          ].map((cap) => {
            const Icon = cap.icon;
            return (
              <div
                key={cap.label}
                className="flex items-center justify-center gap-2 px-3 py-2.5 rounded-xl bg-white/70 dark:bg-[#24272B]/60 border border-[#E4E2DC] dark:border-[#3A3F45]"
              >
                <Icon className="w-3.5 h-3.5 text-[#E25822] shrink-0" aria-hidden />
                <span className="font-medium text-[#17191C] dark:text-[#F7F7F5] truncate">{cap.label}</span>
              </div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
