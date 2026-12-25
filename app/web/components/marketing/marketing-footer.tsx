"use client";

import Image from "next/image";
import Link from "next/link";

import { useTranslation } from "@/lib/i18n";

const COLUMNS = [
  {
    title: ["footer.col_product", "Product"],
    links: [
      ["footer.link_features", "Features", "/features"],
      ["footer.link_pricing", "Pricing", "/pricing"],
      ["footer.link_trainers", "For trainers", "/solutions/personal-trainers"],
      ["footer.link_download", "Download", "/download"],
      ["footer.link_changelog", "What's new", "/changelog"],
    ],
  },
  {
    title: ["footer.col_resources", "Resources"],
    links: [
      ["footer.link_help", "Help Center", "/help"],
      ["footer.link_blog", "Blog", "/blog"],
      ["footer.link_about", "About", "/about"],
      ["footer.link_partners", "Partners", "/partners"],
      ["footer.link_contact", "Contact", "/contact"],
    ],
  },
  {
    title: ["footer.col_legal", "Legal"],
    links: [
      ["footer.link_privacy", "Privacy", "/privacy"],
      ["footer.link_terms", "Terms", "/terms"],
      ["footer.link_cancellation", "Cancellation", "/terms#cancellation"],
      ["footer.link_delete", "Delete your account", "/delete-account"],
    ],
  },
] as const;

const SOCIAL = [
  { label: "Repsi on LinkedIn", href: "https://linkedin.com/company/repsi", icon: <svg className="size-5 fill-current" viewBox="0 0 24 24" aria-hidden="true"> <path d="M19 3a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h14m-.5 15.5v-5.3a3.26 3.26 0 0 0-3.26-3.26c-.85 0-1.84.52-2.28 1.3v-1.11h-2.79v8.37h2.79v-4.93c0-.77.62-1.4 1.39-1.4a1.4 1.4 0 0 1 1.4 1.4v4.93h2.75M6.88 8.56a1.68 1.68 0 0 0 1.68-1.68c0-.93-.75-1.69-1.68-1.69a1.69 1.69 0 0 0-1.69 1.69c0 .93.76 1.68 1.69 1.68m1.39 9.94v-8.37H5.5v8.37h2.77z" /> </svg> },
  { label: "Repsi on Instagram", href: "https://instagram.com/repsi.app", icon: <svg className="size-5 fill-none stroke-current stroke-2" viewBox="0 0 24 24" aria-hidden="true" > <rect x="2" y="2" width="20" height="20" rx="5" ry="5" /> <path d="M16 11.37A4 4 0 1 1 12.63 8 4 4 0 0 1 16 11.37z" /> <line x1="17.5" y1="6.5" x2="17.51" y2="6.5" /> </svg> },
  { label: "Repsi on WhatsApp", href: "https://wa.me/918667783321", icon: <svg className="size-5 fill-current" viewBox="0 0 24 24" aria-hidden="true"> <path d="M.057 24l1.687-6.163c-1.041-1.804-1.588-3.849-1.587-5.946.003-6.556 5.338-11.891 11.893-11.891 3.181.001 6.167 1.24 8.413 3.488 2.245 2.248 3.481 5.236 3.48 8.414-.003 6.557-5.338 11.892-11.893 11.892-1.99-.001-3.951-.5-5.688-1.448l-6.305 1.654zm6.597-3.807c1.676.995 3.276 1.591 5.392 1.592 5.448 0 9.886-4.434 9.889-9.885.002-5.462-4.415-9.89-9.881-9.892-5.452 0-9.887 4.434-9.889 9.884-.001 2.225.651 3.891 1.746 5.634l-1.15 4.201 4.293-1.126z" /> </svg> },
];

const LINK = "rounded transition-colors hover:text-white hover:underline hover:underline-offset-4";

export function MarketingFooter() {
  const { t } = useTranslation();
  return (
    <footer className="on-ink bg-[#0F4A4C] text-[#CFE3E1]">
      <div className="mx-auto max-w-[1200px] px-5 pb-8 pt-14 sm:px-6">
        <div className="grid gap-10 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.5fr)]">
          <div>
            <Link href="/" className="inline-block rounded-lg">
              <Image src="/logos/repsi-logo-white.png" alt="Repsi" width={160} height={50} className="h-8 w-auto object-contain" />
            </Link>
            <p className="mt-4 max-w-sm">{t("footer.tagline", "A smarter way to manage your fitness business. Members, attendance, memberships and payments in one place.")}</p>
            <p className="mt-5 flex flex-col items-start gap-1">
              <a href="mailto:contact@repsi.app" className={LINK}>contact@repsi.app</a>
              <a href="tel:+918667783321" className={LINK}>+91 86677 83321</a>
            </p>
            <div className="mt-5 flex gap-2">
              {SOCIAL.map((s) => (
                <a key={s.href} href={s.href} target="_blank" rel="noreferrer" aria-label={s.label} className="grid size-11 place-items-center rounded-full bg-[#1A5F61] text-white transition-colors hover:bg-[#2A6F71]">{s.icon}</a>
              ))}
            </div>
          </div>
          <nav aria-label="Footer" className="grid grid-cols-2 gap-8 sm:grid-cols-3">
            {COLUMNS.map((c) => (
              <div key={c.title[0]}>
                <h2 className="text-xl text-white">{t(c.title[0], c.title[1])}</h2>
                <ul className="mt-2">
                  {c.links.map(([key, label, href]) => (
                    <li key={href}><Link href={href} className={`inline-flex min-h-10 items-center ${LINK}`}>{t(key, label)}</Link></li>
                  ))}
                </ul>
              </div>
            ))}
          </nav>
        </div>
        <p className="mt-12 text-[15px]">
          © {new Date().getFullYear()} {t("footer.made_by", "Repsi is made by Repsi Technologies.")} {t("footer.copyright", "All rights reserved. Built for fitness businesses.")}
        </p>
      </div>
    </footer>
  );
}
