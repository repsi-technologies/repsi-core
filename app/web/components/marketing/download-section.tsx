"use client";

import Link from "next/link";
import { motion, useReducedMotion } from "framer-motion";
import { Apple, ArrowRight, Download, Monitor, Package } from "lucide-react";
import { DOWNLOADS, GITHUB_LATEST_RELEASE_URL, PWA_URL } from "@/lib/releases";

const EASE = [0.22, 1, 0.36, 1] as const;

const CARDS = [
  {
    title: "Android",
    body: "Signed APK. Every new version installs over the last one.",
    cta: "Download APK",
    href: DOWNLOADS.androidApk,
    icon: Download,
  },
  {
    title: "iPhone & iPad",
    body: "Open in Safari, tap Share, then Add to Home Screen.",
    cta: "Open app.repsi.app",
    href: PWA_URL,
    icon: Apple,
  },
  {
    title: "Windows, Mac & Linux",
    body: "A desktop app for the front desk, with the same data as your phone.",
    cta: "Choose your desktop",
    href: "/download",
    icon: Monitor,
  },
];

/** Homepage download band: one card per platform plus the GitHub release link. */
export function DownloadSection() {
  const reduce = useReducedMotion();
  return (
    <section id="download" className="w-full bg-[#191919] text-white py-20 sm:py-28 overflow-hidden relative">
      <div
        aria-hidden
        className="pointer-events-none absolute -top-40 left-1/2 -translate-x-1/2 w-[900px] h-[500px] rounded-full bg-[#E25822]/25 blur-[140px]"
      />
      <div className="relative max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 xl:px-10">
        <motion.div
          initial={reduce ? false : { opacity: 0, y: 16 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.7, ease: EASE }}
          className="text-center max-w-2xl mx-auto mb-12"
        >
          <h2 className="font-heading font-extrabold text-3xl sm:text-4xl md:text-5xl tracking-tight leading-[1.12]">
            REPSI on every screen you own
          </h2>
          <p className="mt-3 text-base sm:text-lg text-white/70">
            Phone in the gym, laptop at the desk, browser anywhere. Sign in once and everything follows you.
          </p>
        </motion.div>

        <div className="grid grid-cols-1 md:grid-cols-3 gap-5">
          {CARDS.map((card, i) => {
            const Icon = card.icon;
            const internal = card.href.startsWith("/");
            const inner = (
              <>
                <span className="w-12 h-12 rounded-2xl bg-white/10 border border-white/10 flex items-center justify-center text-[#FF8A5B] transition-colors duration-300 group-hover:bg-[#E25822] group-hover:text-white">
                  <Icon className="w-6 h-6" aria-hidden />
                </span>
                <span className="block">
                  <span className="block font-heading font-bold text-xl">{card.title}</span>
                  <span className="block mt-1.5 text-sm text-white/65 leading-relaxed">{card.body}</span>
                </span>
                <span className="mt-auto inline-flex items-center gap-1.5 text-sm font-semibold text-[#FF8A5B] group-hover:text-white transition-colors">
                  {card.cta}
                  <ArrowRight className="w-4 h-4 transition-transform duration-300 group-hover:translate-x-1" aria-hidden />
                </span>
              </>
            );
            const className =
              "group h-full flex flex-col gap-5 rounded-[28px] bg-white/[0.04] border border-white/10 p-7 backdrop-blur-sm transition-[background-color,border-color,transform] duration-300 hover:bg-white/[0.08] hover:border-white/20 hover:-translate-y-1";
            return (
              <motion.div
                key={card.title}
                initial={reduce ? false : { opacity: 0, y: 24 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: "-60px" }}
                transition={{ duration: 0.6, delay: i * 0.08, ease: EASE }}
              >
                {internal ? (
                  <Link href={card.href} className={className}>
                    {inner}
                  </Link>
                ) : (
                  <a href={card.href} className={className} {...(card.href === PWA_URL ? { target: "_blank", rel: "noopener noreferrer" } : {})}>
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
