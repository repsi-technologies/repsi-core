"use client";

import Link from "next/link";
import { Globe, Monitor, Smartphone } from "lucide-react";

import { CTA_QUIET, H2, WRAP } from "@/components/marketing/home-hero";
import { DOWNLOADS, PWA_URL } from "@/lib/releases";
import { useTranslation } from "@/lib/i18n";

const PLATFORMS = [
  { id: "android", icon: Smartphone, title: "Android", text: "For owners, trainers and members.", cta: "Download for Android", href: DOWNLOADS.androidApk },
  { id: "iphone", icon: Globe, title: "iPhone and iPad", text: "Open it in Safari and add it to your home screen.", cta: "Open the web app", href: PWA_URL },
  { id: "desktop", icon: Monitor, title: "Windows and Linux", text: "For the computer at your front desk.", cta: "Get the desktop app", href: "/download" },
];

export function DownloadSection() {
  const { t } = useTranslation();
  return (
    <section id="download" className={`${WRAP} grid scroll-mt-20 gap-10 pt-20 sm:pt-28 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.4fr)] lg:gap-16`}>
      <div>
        <h2 className={H2}>{t("home.apps_title", "On the phone and at the desk")}</h2>
        <p className="mt-4 max-w-md text-lg">{t("home.apps_text", "One account works everywhere. Change something on one device and the others show it.")}</p>
      </div>
      <ul className="flex flex-col gap-2.5">
        {PLATFORMS.map(({ id, icon: Icon, title, text, cta, href }) => (
          <li key={id} className="flex flex-wrap items-center gap-x-5 gap-y-3 rounded-xl border border-[var(--border)] bg-[var(--surface)] p-5">
            <span className="grid size-14 shrink-0 place-items-center rounded-lg bg-[var(--teal-soft)]"><Icon className="size-6" strokeWidth={1.9} aria-hidden /></span>
            <div className="min-w-44 flex-1">
              <h3 className="text-xl">{t(`home.apps_${id}`, title)}</h3>
              <p className="text-[var(--text-secondary)]">{t(`home.apps_${id}_text`, text)}</p>
            </div>
            <Link href={href} className={`${CTA_QUIET} !h-12 !px-5 !text-base`}>{t(`home.apps_${id}_cta`, cta)}</Link>
          </li>
        ))}
      </ul>
    </section>
  );
}
