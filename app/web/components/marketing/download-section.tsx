"use client";

import Link from "next/link";
import { motion, useReducedMotion } from "framer-motion";
import { Apple, ArrowRight, Download, Monitor, Package } from "lucide-react";
import { DOWNLOADS, GITHUB_LATEST_RELEASE_URL, PWA_URL } from "@/lib/releases";

const EASE = [0.22, 1, 0.36, 1] as const;

const CARDS = [
  {
    title: "Android",
    badge: "Signed APK",
    body: "Signed APK. Every new version installs smoothly over the last one.",
    cta: "Download APK",
    href: DOWNLOADS.androidApk,
    icon: Download,
  },
  {
    title: "iPhone & iPad",
    badge: "Web App (PWA)",
    body: "Open in Safari, tap Share, then Add to Home Screen for instant pass access.",
    cta: "Open my.repsi.app",
    href: PWA_URL,
    icon: Apple,
  },
  {
    title: "Windows & Linux",
    badge: "Desktop Client",
    body: "A desktop app for the front desk, synced in real time with your phone.",
    cta: "Get the desktop app",
    href: "/download",
    icon: Monitor,
  },
];

/** Homepage download band: one card per platform plus the GitHub release link. */
export function DownloadSection() {
  const reduce = useReducedMotion();
  return (
    <section id="download" className="w-full bg-[#17191C] text-white py-16 sm:py-24 lg:py-28 overflow-hidden relative border-b border-[#2E3237]">
      {/* Subtle Grid & Ambient Orange Glow */}
      <div
        aria-hidden
        className="pointer-events-none absolute inset-0 opacity-[0.14]"
        style={{
          backgroundImage:
            "linear-gradient(to right, rgba(255,255,255,0.12) 1px, transparent 1px), linear-gradient(to bottom, rgba(255,255,255,0.12) 1px, transparent 1px)",
          backgroundSize: "56px 56px",
          maskImage: "radial-gradient(ellipse 75% 70% at 50% 45%, #000 10%, transparent 100%)",
          WebkitMaskImage:
            "radial-gradient(ellipse 75% 70% at 50% 45%, #000 10%, transparent 100%)",
        }}
      />
      <div
        aria-hidden
        className="pointer-events-none absolute -top-36 left-1/2 -translate-x-1/2 w-[820px] h-[440px] rounded-full bg-[#E25822]/22 blur-[140px]"
      />
      <div className="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10">
        <motion.div
          initial={reduce ? false : { opacity: 0, y: 16 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.6, ease: EASE }}
          className="text-center max-w-2xl mx-auto mb-12"
        >
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-[11px] font-mono font-bold tracking-[0.14em] uppercase text-[#FF8A5B] bg-[#E25822]/15 border border-[#E25822]/30 mb-4">
            Cross-Platform
          </span>
          <h2 className="font-heading font-extrabold text-3xl sm:text-4xl lg:text-[44px] tracking-tight leading-[1.12]">
            REPSI on every screen you own
          </h2>
          <p className="mt-3 text-sm sm:text-base lg:text-lg text-white/70">
            Phone in the gym, laptop at the desk, browser anywhere. Sign in once and everything follows you.
          </p>
        </motion.div>

        <div className="grid grid-cols-1 md:grid-cols-3 gap-5">
          {CARDS.map((card, i) => {
            const Icon = card.icon;
            const internal = card.href.startsWith("/");
            const inner = (
              <>
                <div className="flex items-center justify-between gap-3">
                  <span className="w-12 h-12 rounded-2xl bg-white/10 border border-white/10 flex items-center justify-center text-[#FF8A5B] transition-colors duration-200 group-hover:bg-[#E25822] group-hover:text-white group-hover:border-[#E25822]">
                    <Icon className="w-6 h-6" aria-hidden />
                  </span>
                  <span className="text-[10px] font-mono font-semibold uppercase tracking-wider px-2.5 py-1 rounded-full bg-white/[0.06] border border-white/10 text-white/70">
                    {card.badge}
                  </span>
                </div>
                <span className="block">
                  <span className="block font-heading font-bold text-xl">{card.title}</span>
                  <span className="block mt-1.5 text-sm text-white/65 leading-relaxed">{card.body}</span>
                </span>
                <span className="mt-auto inline-flex items-center gap-1.5 text-sm font-semibold text-[#FF8A5B] group-hover:text-white transition-colors pt-2">
                  {card.cta}
                  <ArrowRight className="w-4 h-4 transition-transform duration-200 group-hover:translate-x-1" aria-hidden />
                </span>
              </>
            );
            const className =
              "group h-full flex flex-col gap-5 rounded-3xl bg-white/[0.04] border border-white/10 p-6 sm:p-7 backdrop-blur-sm transition-all duration-200 hover:bg-white/[0.08] hover:border-white/20 hover:-translate-y-1";
            return (
              <motion.div
                key={card.title}
                initial={reduce ? false : { opacity: 0, y: 20 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: "-60px" }}
                transition={{ duration: 0.5, delay: i * 0.06, ease: EASE }}
              >
                {internal ? (
                  <Link href={card.href} className={className}>
                    {inner}
                  </Link>
                ) : (
                  <a
                    href={card.href}
                    className={className}
                    {...(card.href === PWA_URL ? { target: "_blank", rel: "noopener noreferrer" } : {})}
                  >
                    {inner}
                  </a>
                )}
              </motion.div>
            );
          })}
        </div>

        <div className="mt-10 flex flex-wrap items-center justify-center gap-x-6 gap-y-3 text-sm text-white/60">
          <a
            href={GITHUB_LATEST_RELEASE_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="inline-flex items-center gap-2 font-semibold text-white hover:text-[#FF8A5B] transition-colors"
          >
            <Package className="w-4 h-4" aria-hidden />
            All files on GitHub Releases
          </a>
          <span aria-hidden className="hidden sm:block h-4 w-px bg-white/20" />
          <span>Free to install. One account across every device.</span>
        </div>
      </div>
    </section>
  );
}
