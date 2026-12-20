"use client";

import Link from "next/link";
import { Globe, Monitor, Smartphone } from "lucide-react";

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
    <section id="download" className="scroll-mt-20 border-b border-[#E0E0E0] bg-[#F5F5F5] py-20 sm:py-28">
      <div className="mx-auto grid max-w-[1240px] gap-10 px-5 sm:px-8 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.4fr)] lg:gap-16">
        <div>
          <h2 className="text-[clamp(2.5rem,5vw,4rem)] text-[#111111]">{t("home.apps_title", "On the phone and at the desk")}</h2>
          <p className="mt-4 max-w-md text-lg text-[#444444]">{t("home.apps_text", "One account works everywhere. Change something on one device and the others show it.")}</p>
        </div>
        <ul className="divide-y divide-[#D6D6D6] border-y border-[#D6D6D6]">
          {PLATFORMS.map(({ id, icon: Icon, title, text, cta, href }) => (
            <li key={id} className="flex flex-wrap items-center gap-x-5 gap-y-3 py-6">
              <Icon className="size-7 text-[#111111]" strokeWidth={1.75} aria-hidden />
              <div className="min-w-52 flex-1">
                <h3 className="text-lg font-semibold text-[#111111]">{t(`home.apps_${id}`, title)}</h3>
                <p className="text-[#444444]">{t(`home.apps_${id}_text`, text)}</p>
              </div>
              <Link href={href} className="inline-flex h-11 items-center border border-[#111111] bg-white px-4 text-sm font-semibold text-[#111111] transition-colors hover:bg-[#111111] hover:text-white">
                {t(`home.apps_${id}_cta`, cta)}
              </Link>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
