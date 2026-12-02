"use client";

import React, { useState } from "react";
import Link from "next/link";
import { motion, useReducedMotion, AnimatePresence } from "framer-motion";
import { Monitor, Globe, Download, Apple, CheckCircle2, ArrowRight, ShieldCheck, RefreshCw, Share, Package } from "lucide-react";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { useTranslation } from "@/lib/i18n";
import { DOWNLOADS, GITHUB_LATEST_RELEASE_URL, GITHUB_RELEASES_URL, PWA_URL } from "@/lib/releases";

type PlatformCategory = "all" | "mobile" | "desktop" | "web";

type Action = { label: string; href: string; external?: boolean; download?: boolean };

type Platform = {
  id: string;
  category: Exclude<PlatformCategory, "all">;
  name: string;
  platform: string;
  icon: React.ReactNode;
  description: string;
  highlights: string[];
  primary: Action;
  secondary: Action;
};

const EASE = [0.22, 1, 0.36, 1] as const;

const AndroidIcon = () => (
  <svg className="w-8 h-8 fill-current text-[#3DDC84]" viewBox="0 0 24 24" aria-hidden="true">
    <path d="M17.523 15.3414c-.5511 0-.9993-.4486-.9993-.9997s.4482-.9993.9993-.9993c.551 0 .9993.4482.9993.9993.0001.5511-.4483.9997-.9993.9997m-11.046 0c-.5511 0-.9993-.4486-.9993-.9997s.4482-.9993.9993-.9993c.5511 0 .9993.4482.9993.9993 0 .5511-.4482.9997-.9993.9997m11.4045-6.02l1.996-3.4572c.105-.1818.043-.4146-.139-.5196-.182-.105-.415-.043-.52.139l-2.024 3.506c-1.464-.666-3.111-1.042-4.887-1.042s-3.423.376-4.887 1.042l-2.024-3.506c-.105-.182-.338-.244-.52-.139-.182.105-.244.3378-.139.5196l1.996 3.4572C3.12 10.923 1.11 14.186 1 18h22c-.11-3.814-2.12-7.077-5.118-8.6786" />
  </svg>
);

const PLATFORMS: Platform[] = [
  {
    id: "android",
    category: "mobile",
    name: "Android",
    platform: "Android 8.0 and newer",
    icon: <AndroidIcon />,
    description: "The full REPSI app for members, independent athletes, trainers and gym owners.",
    highlights: ["QR check-in at your gym", "Workouts, meals and progress tracking", "WhatsApp and Google sign-in", "Signed APK: new versions install over old ones"],
    primary: { label: "Download APK", href: DOWNLOADS.androidApk, download: true },
    secondary: { label: "All Android releases", href: GITHUB_RELEASES_URL, external: true },
  },
  {
    id: "ios",
    category: "mobile",
    name: "iPhone & iPad",
    platform: "Safari on iOS 16.4+",
    icon: <Apple className="w-8 h-8 text-[#191919]" />,
    description: "Install REPSI from Safari as a web app. It opens full screen from your home screen, like any other app.",
    highlights: ["No App Store needed", "Home-screen icon, full-screen", "Always the latest version", "Same account as Android and web"],
    primary: { label: "Open REPSI for iPhone", href: PWA_URL, external: true },
    secondary: { label: "How to add to Home Screen", href: "#ios-install" },
  },
  {
    id: "windows",
    category: "desktop",
    name: "Windows",
    platform: "Windows 10 / 11 (64-bit)",
    icon: <Monitor className="w-8 h-8 text-[#0078D4]" />,
    description: "A desktop window for the front desk: members, check-ins, payments and reports.",
    highlights: ["Runs in its own window", "Keyboard-friendly reception flow", "Installer (.exe) or MSI for IT teams"],
    primary: { label: "Download for Windows (.exe)", href: DOWNLOADS.windowsSetup, download: true },
    secondary: { label: "MSI installer", href: DOWNLOADS.windowsMsi, download: true },
  },
  {
    id: "mac",
    category: "desktop",
    name: "macOS",
    platform: "macOS 12 and newer",
    icon: <Apple className="w-8 h-8 text-[#191919]" />,
    description: "The REPSI desktop app for Mac reception desks and owners.",
    highlights: ["Native window and menu bar", "Same data as web and mobile", "Not notarised yet: right-click → Open the first time"],
    primary: { label: "Download for Mac (.dmg)", href: DOWNLOADS.macDmg, download: true },
    secondary: { label: "All macOS releases", href: GITHUB_RELEASES_URL, external: true },
  },
  {
    id: "linux",
    category: "desktop",
    name: "Linux",
    platform: "Ubuntu, Debian, Fedora, Arch",
    icon: <Monitor className="w-8 h-8 text-[#E95420]" />,
    description: "Desktop REPSI as an AppImage that runs anywhere, or a .deb for Debian-based systems.",
    highlights: ["AppImage: download, mark executable, run", ".deb for apt-based distros"],
    primary: { label: "Download .AppImage", href: DOWNLOADS.linuxAppImage, download: true },
    secondary: { label: "Download .deb", href: DOWNLOADS.linuxDeb, download: true },
  },
  {
    id: "web",
    category: "web",
    name: "Web",
    platform: "Chrome, Edge, Safari, Firefox",
    icon: <Globe className="w-8 h-8 text-[#E25822]" />,
    description: "Nothing to install. Sign in from any browser and pick up where you left off.",
    highlights: ["Always up to date", "Gym dashboard and personal fitness", "Works on any computer"],
    primary: { label: "Open REPSI on the web", href: "/login" },
    secondary: { label: "Create a free account", href: "/signup" },
  },
];

function ActionLink({ action, primary }: { action: Action; primary?: boolean }) {
  const className = primary
    ? "group w-full inline-flex items-center justify-center gap-2 h-11 px-6 rounded-full bg-[#E25822] hover:bg-[#C94715] text-white text-sm font-semibold shadow-sm shadow-[#E25822]/30 transition-[background-color,transform,box-shadow] duration-200 hover:shadow-md active:scale-[0.98]"
    : "w-full inline-flex items-center justify-center gap-1.5 h-10 px-4 rounded-full bg-[#FAF9F6] hover:bg-[#F5F2ED] border border-[#E7E4DE] text-[#191919] text-xs font-semibold transition-colors duration-200";
  const content = (
    <>
      {primary && action.download && <Download className="w-4 h-4" aria-hidden />}
      <span>{action.label}</span>
      {primary && !action.download && (
        <ArrowRight className="w-4 h-4 transition-transform duration-200 group-hover:translate-x-1" aria-hidden />
      )}
    </>
  );
  if (action.href.startsWith("/") || action.href.startsWith("#")) {
    return (
      <Link href={action.href} className={className}>
        {content}
      </Link>
    );
  }
  return (
    <a href={action.href} className={className} {...(action.external ? { target: "_blank", rel: "noopener noreferrer" } : {})}>
      {content}
    </a>
  );
}

export default function DownloadPage() {
  const { t } = useTranslation();
  const [selectedCategory, setSelectedCategory] = useState<PlatformCategory>("all");
  const reduce = useReducedMotion();

  const filtered = selectedCategory === "all" ? PLATFORMS : PLATFORMS.filter((p) => p.category === selectedCategory);

  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] font-sans antialiased selection:bg-[#E25822] selection:text-white flex flex-col">
      <MarketingNav />

      <main className="flex-1 pt-12 sm:pt-16 pb-20">
        <section className="relative px-4 sm:px-6 lg:px-8 max-w-5xl mx-auto text-center space-y-5 mb-12 sm:mb-16">
          <motion.h1
            initial={reduce ? false : { opacity: 0, y: 16 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.7, ease: EASE }}
            className="font-heading font-extrabold text-3xl sm:text-5xl md:text-6xl text-[#191919] tracking-tight leading-[1.12]"
          >
            {t("marketing_download.hero_title", "Download REPSI on every device")}
          </motion.h1>

          <motion.p
            initial={reduce ? false : { opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.7, delay: 0.08, ease: EASE }}
            className="text-base sm:text-lg text-[#62666D] max-w-2xl mx-auto leading-relaxed"
          >
            Android, iPhone, Windows, Mac, Linux and the web. One account, the same data everywhere.
          </motion.p>

          <motion.div
            initial={reduce ? false : { opacity: 0, y: 10 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.7, delay: 0.16, ease: EASE }}
            className="flex flex-wrap items-center justify-center gap-3 pt-1"
          >
            <a
              href={GITHUB_LATEST_RELEASE_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-2 h-10 px-5 rounded-full bg-[#191919] hover:bg-black text-white text-sm font-semibold transition-colors"
            >
              <Package className="w-4 h-4" aria-hidden />
              Latest release on GitHub
            </a>
            <span className="inline-flex items-center gap-1.5 text-xs text-[#62666D]">
              <ShieldCheck className="w-4 h-4 text-emerald-600" aria-hidden />
              Built and signed by our public release pipeline
            </span>
          </motion.div>

          <div className="pt-6 flex items-center justify-center">
            <div role="tablist" aria-label="Platform" className="inline-flex flex-wrap justify-center gap-1 p-1 bg-white border border-[#E7E4DE] rounded-full shadow-xs">
              {(
                [
                  { id: "all", label: "All" },
                  { id: "mobile", label: "Mobile" },
                  { id: "desktop", label: "Desktop" },
                  { id: "web", label: "Web" },
                ] as { id: PlatformCategory; label: string }[]
              ).map((tab) => {
                const active = selectedCategory === tab.id;
                return (
                  <button
                    key={tab.id}
                    type="button"
                    role="tab"
                    aria-selected={active}
                    onClick={() => setSelectedCategory(tab.id)}
                    className="relative px-4 py-1.5 rounded-full text-xs font-semibold cursor-pointer"
                  >
                    {active && (
                      <motion.span
                        layoutId="download-tab"
                        className="absolute inset-0 rounded-full bg-[#191919]"
                        transition={{ type: "spring", stiffness: 420, damping: 34 }}
                      />
                    )}
                    <span className={`relative ${active ? "text-white" : "text-[#62666D]"}`}>{tab.label}</span>
                  </button>
                );
              })}
            </div>
          </div>
        </section>

        <section className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8 mb-20">
          <motion.div layout className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            <AnimatePresence mode="popLayout">
              {filtered.map((p, i) => (
                <motion.div
                  layout
                  key={p.id}
                  initial={reduce ? false : { opacity: 0, y: 20, scale: 0.98 }}
                  animate={{ opacity: 1, y: 0, scale: 1 }}
                  exit={reduce ? undefined : { opacity: 0, scale: 0.98 }}
                  transition={{ duration: 0.45, delay: i * 0.04, ease: EASE }}
                  className="rounded-[28px] bg-white border border-[#E7E4DE] p-6 sm:p-7 flex flex-col justify-between gap-6 shadow-xs hover:shadow-lg hover:-translate-y-1 transition-[box-shadow,transform] duration-300"
                >
                  <div className="space-y-4">
                    <div className="flex items-center gap-3">
                      <div className="w-14 h-14 rounded-2xl bg-[#FAF9F6] border border-[#E7E4DE] flex items-center justify-center">{p.icon}</div>
                      <div>
                        <h2 className="font-heading font-bold text-lg text-[#191919]">{p.name}</h2>
                        <p className="text-xs text-[#858890]">{p.platform}</p>
                      </div>
                    </div>
                    <p className="text-sm text-[#62666D] leading-relaxed">{p.description}</p>
                    <ul className="space-y-2">
                      {p.highlights.map((h) => (
                        <li key={h} className="flex items-start gap-2 text-xs text-[#191919]">
                          <CheckCircle2 className="w-4 h-4 shrink-0 text-[#E25822]" aria-hidden />
                          <span className="leading-snug">{h}</span>
                        </li>
                      ))}
                    </ul>
                  </div>
                  <div className="space-y-2.5">
                    <ActionLink action={p.primary} primary />
                    <ActionLink action={p.secondary} />
                  </div>
                </motion.div>
              ))}
            </AnimatePresence>
          </motion.div>
        </section>

        <section id="ios-install" className="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8 mb-20 scroll-mt-24">
          <div className="rounded-[32px] bg-white border border-[#E7E4DE] p-8 sm:p-12 shadow-sm">
            <div className="text-center max-w-2xl mx-auto mb-10">
              <h2 className="font-heading font-extrabold text-2xl sm:text-3xl lg:text-4xl text-[#191919] tracking-tight">
                Install REPSI on iPhone in three taps
              </h2>
              <p className="text-sm text-[#62666D] mt-2">Use Safari. Other browsers on iOS can&apos;t add web apps to the home screen.</p>
            </div>
            <ol className="grid grid-cols-1 sm:grid-cols-3 gap-6 sm:gap-8">
              {[
                { icon: <Globe className="w-5 h-5" />, title: "Open app.repsi.app", body: "In Safari on your iPhone or iPad." },
                { icon: <Share className="w-5 h-5" />, title: "Tap Share", body: "The square with an arrow at the bottom of Safari." },
                { icon: <Download className="w-5 h-5" />, title: "Add to Home Screen", body: "REPSI now opens full screen from its own icon." },
              ].map((step, i) => (
                <li key={step.title} className="space-y-2 text-center sm:text-left">
                  <div className="w-10 h-10 rounded-xl bg-[#FDF1EB] border border-[#FACBB7] flex items-center justify-center text-[#E25822] mx-auto sm:mx-0">
                    {step.icon}
                  </div>
                  <h3 className="font-heading font-bold text-base text-[#191919]">
                    {i + 1}. {step.title}
                  </h3>
                  <p className="text-xs text-[#62666D] leading-relaxed">{step.body}</p>
                </li>
              ))}
            </ol>
          </div>
        </section>

        <section className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
          <h2 className="text-center font-heading font-extrabold text-2xl sm:text-3xl text-[#191919] mb-8">Download questions</h2>
          <div className="space-y-3">
            {[
              {
                q: "Is the Android APK safe to install?",
                a: "Yes. It is built from our source by GitHub Actions and signed with REPSI's release key. Android asks you to allow installs from your browser the first time; every later version installs as an update.",
              },
              {
                q: "Why isn't REPSI in the App Store yet?",
                a: "The iPhone version is a web app you install from Safari. It uses the same account and data, updates instantly, and doesn't need App Store approval.",
              },
              {
                q: "How do I update?",
                a: "Download the newest file from this page or from GitHub Releases and open it. On Android the new APK installs over the old one and keeps you signed in. The web and iPhone apps update by themselves.",
              },
              {
                q: "Do I need a gym to use the app?",
                a: "No. Independent mode lets you track workouts, meals and progress on your own, and you can join a gym later without losing anything.",
              },
            ].map((faq) => (
              <details key={faq.q} className="group bg-white rounded-2xl border border-[#E7E4DE] p-5 shadow-2xs open:shadow-sm transition-shadow">
                <summary className="flex items-center justify-between cursor-pointer list-none font-heading font-bold text-sm sm:text-base text-[#191919]">
                  {faq.q}
                  <RefreshCw className="w-4 h-4 text-[#858890] transition-transform duration-300 group-open:rotate-180" aria-hidden />
                </summary>
                <p className="text-sm text-[#62666D] leading-relaxed mt-2">{faq.a}</p>
              </details>
            ))}
          </div>
        </section>
      </main>

      <MarketingFooter />
    </div>
  );
}
