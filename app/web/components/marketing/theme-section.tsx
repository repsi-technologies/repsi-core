"use client";

import { useState } from "react";
import Image from "next/image";
import Link from "next/link";
import { ChevronsLeftRight } from "lucide-react";

import { H2, WRAP } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

/** The owner's real home screen, light on one side of the handle and dark on the other. */
export function ThemeSection() {
  const { t } = useTranslation();
  const [at, setAt] = useState(58);
  const alt = t("home.screen_alt", "The Repsi home screen for a demo studio");
  return (
    <section id="why-repsi" className={`${WRAP} scroll-mt-20 pt-20 sm:pt-28`}>
      <div className="grid items-end gap-x-12 gap-y-4 lg:grid-cols-2">
        <h2 className={H2}>{t("home.screen_title", "See your whole day on one screen")}</h2>
        <p className="text-lg text-[var(--text-secondary)]">
          {t("home.screen_text", "Who is in, who has paid and whose plan ends this week. Light or dark, on a phone, a tablet or the front desk computer.")}{" "}
          <Link href="/features" className="font-semibold text-[var(--brand-text)] underline underline-offset-4">{t("home.tour_all", "See every feature")}</Link>
        </p>
      </div>
      <div className="relative mt-9 aspect-[390/600] overflow-hidden rounded-xl border border-[var(--border)] bg-[#121212] sm:aspect-[1440/900]" style={{ "--at": `${at}%` } as React.CSSProperties}>
        {(["light", "dark"] as const).map((theme) => (
          <div key={theme} className="absolute inset-0" style={theme === "dark" ? { clipPath: "inset(0 0 0 var(--at))" } : undefined}>
            <Image src={`/images/product/home-${theme}-phone.webp`} alt={theme === "light" ? alt : ""} fill sizes="100vw" className="object-cover object-top sm:hidden" />
            <Image src={`/images/product/home-${theme}.webp`} alt={theme === "light" ? alt : ""} fill sizes="(min-width: 1200px) 1150px, 100vw" className="hidden object-cover object-top sm:block" />
          </div>
        ))}
        <div aria-hidden className="pointer-events-none absolute inset-y-0 left-[var(--at)] w-1 -translate-x-1/2 bg-[var(--accent)]">
          <span className="absolute left-1/2 top-1/2 grid size-12 -translate-x-1/2 -translate-y-1/2 place-items-center rounded-lg bg-[#0A0A0A] text-white ring-2 ring-[var(--accent)]"><ChevronsLeftRight className="size-6" /></span>
        </div>
        <input type="range" min={0} max={100} value={at} onChange={(e) => setAt(Number(e.target.value))}
          aria-label={t("home.screen_range", "Compare the light and dark themes")}
          className="peer absolute inset-0 size-full cursor-ew-resize touch-pan-y opacity-0" />
        <span aria-hidden className="pointer-events-none absolute inset-0 rounded-xl peer-focus-visible:ring-3 peer-focus-visible:ring-inset peer-focus-visible:ring-[var(--accent)]" />
      </div>
    </section>
  );
}
