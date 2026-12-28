"use client";

import { useEffect, useRef, useState } from "react";
import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { ChevronDown, Menu, X } from "lucide-react";

import { LanguageSelector } from "@/components/language-selector";
import { navLabelKey, useTranslation } from "@/lib/i18n";
import { cn } from "@/lib/utils";

const LINKS = [
  { label: "Features", href: "/features" },
  { label: "For trainers", href: "/solutions/personal-trainers" },
  { label: "Pricing", href: "/pricing" },
];
const GROUPS = [
  {
    title: "Who it's for",
    links: [
      { label: "Gyms & Health Clubs", href: "/solutions/gyms" },
      { label: "Boutique Fitness Studios", href: "/solutions/studios" },
      { label: "Yoga & Pilates", href: "/solutions/yoga" },
      { label: "Swimming Pools", href: "/solutions/pools" },
    ],
  },
  {
    title: "Help and guides",
    links: [
      { label: "Owner Guide", href: "/owner" },
      { label: "Trainer Guide", href: "/trainer" },
      { label: "Member Guide", href: "/user" },
      { label: "Help Center", href: "/help" },
      { label: "Documentation", href: "/docs" },
      { label: "Blog", href: "/blog" },
      { label: "Changelog", href: "/changelog" },
      { label: "Download App", href: "/download" },
    ],
  },
];

const PILL = "inline-flex min-h-11 items-center whitespace-nowrap rounded-lg px-3.5 text-base font-semibold transition-colors";

export function MarketingNav() {
  const pathname = usePathname();
  const { t } = useTranslation();
  const tr = (label: string) => t(navLabelKey(label), label);
  const [more, setMore] = useState(false);
  const menu = useRef<HTMLDialogElement>(null);
  const moreBox = useRef<HTMLDivElement>(null);
  const close = () => menu.current?.close();

  useEffect(() => {
    setMore(false);
    menu.current?.close();
  }, [pathname]);

  useEffect(() => {
    if (!more) return;
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setMore(false);
    const onDown = (e: PointerEvent) => !moreBox.current?.contains(e.target as Node) && setMore(false);
    window.addEventListener("keydown", onKey);
    window.addEventListener("pointerdown", onDown);
    return () => {
      window.removeEventListener("keydown", onKey);
      window.removeEventListener("pointerdown", onDown);
    };
  }, [more]);

  const logo = <Image src="/logos/repsi-logo-white.png" alt="Repsi" width={160} height={50} className="h-7 w-auto shrink-0 object-contain sm:h-8" priority />;

  return (
    <header className="on-ink sticky top-0 z-40 bg-[#0A0A0A] text-white">
      <div className="mx-auto flex min-h-[68px] max-w-[1200px] items-center gap-2 px-5 sm:min-h-[76px] sm:px-6">
        <Link href="/" className="mr-auto shrink-0 rounded-lg">{logo}</Link>

        <nav aria-label="Main" className="hidden items-center lg:flex max-xl:[&:lang(ml)]:hidden max-xl:[&:lang(ta)]:hidden">
          {LINKS.map((l) => (
            <Link key={l.href} href={l.href} aria-current={pathname === l.href ? "page" : undefined}
              className={cn(PILL, "hover:bg-[#262626]", pathname === l.href && "bg-[#262626]")}>
              {tr(l.label)}
            </Link>
          ))}
          <div ref={moreBox} className="relative">
            <button type="button" aria-expanded={more} aria-controls="nav-more" onClick={() => setMore(!more)} className={cn(PILL, "gap-1.5 hover:bg-[#262626]")}>
              {t("nav.more", "More")}
              <ChevronDown className={cn("size-4 transition-transform", more && "rotate-180")} aria-hidden />
            </button>
            <div id="nav-more" hidden={!more} className="absolute right-0 top-full mt-2 w-[520px] rounded-xl border border-[#333333] bg-[#1D1D1D] p-5 shadow-lg">
              <div className="grid grid-cols-2 gap-4">
                {GROUPS.map((g) => (
                  <div key={g.title}>
                    <p className="px-3 pb-1 font-display text-lg">{tr(g.title)}</p>
                    {g.links.map((l) => (
                      <Link key={l.href} href={l.href} className="block rounded-lg px-3 py-2 text-[15px] transition-colors hover:bg-[#333333]">{tr(l.label)}</Link>
                    ))}
                  </div>
                ))}
              </div>
            </div>
          </div>
        </nav>

        <LanguageSelector showLabel={false} className="hidden sm:inline-flex" onDark />
        <a href="/login" className={cn(PILL, "hidden hover:bg-[#262626] sm:inline-flex")}>{t("auth.signIn", "Sign in")}</a>
        <a href="/signup" className={cn(PILL, "bg-[var(--accent)] font-bold text-[var(--accent-foreground)] hover:bg-[var(--accent-hover)] max-sm:text-[15px] sm:px-5")}>{t("home.start_trial", "Start free trial")}</a>
        <button type="button" onClick={() => menu.current?.showModal()} aria-label="Open navigation menu" aria-haspopup="dialog"
          className="grid size-11 place-items-center rounded-full transition-colors hover:bg-[#262626] lg:hidden max-xl:[&:lang(ml)]:grid max-xl:[&:lang(ta)]:grid">
          <Menu className="size-6" aria-hidden />
        </button>
      </div>

      {/* <dialog> gives the phone menu its focus trap, Escape key and backdrop. */}
      <dialog ref={menu} aria-label="Menu" onClick={(e) => e.target === e.currentTarget && close()}
        className="m-0 h-dvh max-h-none w-full max-w-none overflow-y-auto bg-[#0A0A0A] text-white xl:hidden">
        <div className="flex min-h-[68px] items-center justify-between px-5">
          {logo}
          <button type="button" onClick={close} aria-label="Close navigation menu" className="grid size-11 place-items-center rounded-lg hover:bg-[#262626]"><X className="size-6" aria-hidden /></button>
        </div>
        <div className="flex flex-col gap-7 px-5 pb-10 pt-3">
          <div>
            {LINKS.map((l) => (
              <Link key={l.href} href={l.href} onClick={close} className="block py-2 font-display text-[32px] leading-tight">{tr(l.label)}</Link>
            ))}
          </div>
          {GROUPS.map((g) => (
            <div key={g.title}>
              <p className="font-display text-lg">{tr(g.title)}</p>
              <div className="mt-1 grid grid-cols-2 gap-x-4">
                {g.links.map((l) => (
                  <Link key={l.href} href={l.href} onClick={close} className="flex min-h-11 items-center text-[#C4C4C4]">{tr(l.label)}</Link>
                ))}
              </div>
            </div>
          ))}
          <div className="flex flex-wrap items-center gap-3">
            <a href="/login" className={cn(PILL, "flex-1 justify-center bg-[#262626]")}>{t("auth.signIn", "Sign in")}</a>
            <LanguageSelector onDark />
          </div>
        </div>
      </dialog>
    </header>
  );
}
