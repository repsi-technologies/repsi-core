"use client";

import React from "react";
import Link from "next/link";
import Image from "next/image";
import { Mail, Phone } from "lucide-react";
import { useTranslation } from "@/lib/i18n";

export function MarketingFooter() {
  const { t } = useTranslation();
  const currentYear = new Date().getFullYear();

  return (
    <footer className="relative bg-[var(--surface)] text-[var(--text)] border-t border-[var(--border)] overflow-hidden pt-8 sm:pt-10 pb-5 sm:pb-6 font-sans">
      <div className="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 xl:px-10">
        {/* ───────────────────────────────────────────────────────────── */}
        {/* 01. UPPER FOOTER: FOUR CLEAN COLUMNS                          */}
        {/* ───────────────────────────────────────────────────────────── */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-12 gap-8 lg:gap-10 pb-6 sm:pb-8 border-b border-[var(--border)]">
          {/* Brand Column (Spans 5 cols on lg) */}
          <div className="lg:col-span-5 space-y-4">
            <Link
              href="/"
              className="inline-block group focus:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F] rounded-md"
            >
              <Image
                src="/logos/logo-dark.png"
                alt="REPSI"
                width={140}
                height={42}
                className="h-8 w-auto object-contain transition-transform duration-200 group-hover:scale-[1.02] brand-logo"
              />
            </Link>

            <p className="text-sm text-[#595959] leading-relaxed max-w-sm font-normal">
              {t("footer.tagline", "A smarter way to manage your fitness business. Members, attendance, memberships and payments in one place.")}
            </p>

            {/* Verified Contact Details */}
            <div className="space-y-2 pt-1 text-xs text-[#595959]">
              <div className="flex items-center gap-2">
                <Mail className="w-3.5 h-3.5 text-[var(--brand-text)] shrink-0" />
                <a
                  href="mailto:contact@repsi.app"
                  className="font-medium hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                >
                  contact@repsi.app
                </a>
              </div>
              <div className="flex items-center gap-2">
                <Phone className="w-3.5 h-3.5 text-[var(--brand-text)] shrink-0" />
                <a
                  href="tel:+918667783321"
                  className="font-medium hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                >
                  +91 86677 83321
                </a>
              </div>
            </div>

            {/* Verified Social Media Accounts */}
            <div className="flex items-center gap-2.5 pt-2">
              <a
                href="https://linkedin.com/company/repsi"
                target="_blank"
                rel="noreferrer"
                aria-label="REPSI on LinkedIn"
                className="w-8 h-8 rounded-lg bg-white border border-[#E0E0E0] flex items-center justify-center text-[#595959] hover:text-[var(--brand-text)] hover:border-[#E0E0E0] shadow-2xs transition-all focus:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F]"
              >
                <svg className="w-3.5 h-3.5 fill-current" viewBox="0 0 24 24" aria-hidden="true">
                  <path d="M19 3a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h14m-.5 15.5v-5.3a3.26 3.26 0 0 0-3.26-3.26c-.85 0-1.84.52-2.28 1.3v-1.11h-2.79v8.37h2.79v-4.93c0-.77.62-1.4 1.39-1.4a1.4 1.4 0 0 1 1.4 1.4v4.93h2.75M6.88 8.56a1.68 1.68 0 0 0 1.68-1.68c0-.93-.75-1.69-1.68-1.69a1.69 1.69 0 0 0-1.69 1.69c0 .93.76 1.68 1.69 1.68m1.39 9.94v-8.37H5.5v8.37h2.77z" />
                </svg>
              </a>
              <a
                href="https://instagram.com/repsi.app"
                target="_blank"
                rel="noreferrer"
                aria-label="REPSI on Instagram"
                className="w-8 h-8 rounded-lg bg-white border border-[#E0E0E0] flex items-center justify-center text-[#595959] hover:text-[var(--brand-text)] hover:border-[#E0E0E0] shadow-2xs transition-all focus:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F]"
              >
                <svg
                  className="w-3.5 h-3.5 fill-none stroke-current stroke-2 stroke-linecap-round stroke-linejoin-round"
                  viewBox="0 0 24 24"
                  aria-hidden="true"
                >
                  <rect x="2" y="2" width="20" height="20" rx="5" ry="5" />
                  <path d="M16 11.37A4 4 0 1 1 12.63 8 4 4 0 0 1 16 11.37z" />
                  <line x1="17.5" y1="6.5" x2="17.51" y2="6.5" />
                </svg>
              </a>
              <a
                href="https://wa.me/918667783321"
                target="_blank"
                rel="noreferrer"
                aria-label="REPSI on WhatsApp"
                className="w-8 h-8 rounded-lg bg-white border border-[#E0E0E0] flex items-center justify-center text-[#595959] hover:text-[var(--brand-text)] hover:border-[#E0E0E0] shadow-2xs transition-all focus:outline-none focus-visible:ring-2 focus-visible:ring-[#FF5A1F]"
              >
                <svg className="w-3.5 h-3.5 fill-current" viewBox="0 0 24 24" aria-hidden="true">
                  <path d="M.057 24l1.687-6.163c-1.041-1.804-1.588-3.849-1.587-5.946.003-6.556 5.338-11.891 11.893-11.891 3.181.001 6.167 1.24 8.413 3.488 2.245 2.248 3.481 5.236 3.48 8.414-.003 6.557-5.338 11.892-11.893 11.892-1.99-.001-3.951-.5-5.688-1.448l-6.305 1.654zm6.597-3.807c1.676.995 3.276 1.591 5.392 1.592 5.448 0 9.886-4.434 9.889-9.885.002-5.462-4.415-9.89-9.881-9.892-5.452 0-9.887 4.434-9.889 9.884-.001 2.225.651 3.891 1.746 5.634l-1.15 4.201 4.293-1.126z" />
                </svg>
              </a>
            </div>
          </div>

          {/* Navigation Columns (Right 7 cols) */}
          <div className="lg:col-span-7 grid grid-cols-2 sm:grid-cols-3 gap-8">
            {/* 01. PRODUCT */}
            <div className="space-y-3">
              <h4 className="text-xs font-mono font-bold uppercase tracking-wider text-[#111111]">
                {t("footer.col_product", "Product")}
              </h4>
              <ul className="space-y-2.5 text-xs sm:text-sm text-[#595959]">
                <li>
                  <Link
                    href="/features"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    {t("footer.link_features", "Features")}
                  </Link>
                </li>
                <li>
                  <a
                    href="#why-repsi"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    {t("footer.link_why_repsi", "Why REPSI?")}
                  </a>
                </li>
                <li>
                  <Link
                    href="/pricing"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    {t("footer.link_pricing", "Pricing")}
                  </Link>
                </li>
                <li>
                  <Link
                    href="/download"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    {t("footer.link_download", "Download")}
                  </Link>
                </li>
              </ul>
            </div>

            {/* 02. RESOURCES */}
            <div className="space-y-3">
              <h4 className="text-xs font-mono font-bold uppercase tracking-wider text-[#111111]">
                {t("footer.col_resources", "Resources")}
              </h4>
              <ul className="space-y-2.5 text-xs sm:text-sm text-[#595959]">
                <li>
                  <a
                    href="#pricing"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    {t("footer.link_faqs", "FAQs")}
                  </a>
                </li>
                <li>
                  <Link
                    href="/contact"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    {t("footer.link_contact", "Contact")}
                  </Link>
                </li>
                <li>
                  <Link
                    href="/help"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    {t("footer.link_help", "Help Center")}
                  </Link>
                </li>
              </ul>
            </div>

            {/* 03. LEGAL */}
            <div className="space-y-3">
              <h4 className="text-xs font-mono font-bold uppercase tracking-wider text-[#111111]">
                {t("footer.col_legal", "Legal")}
              </h4>
              <ul className="space-y-2.5 text-xs sm:text-sm text-[#595959]">
                <li>
                  <Link
                    href="/privacy"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    {t("footer.link_privacy", "Privacy")}
                  </Link>
                </li>
                <li>
                  <Link
                    href="/terms"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    {t("footer.link_terms", "Terms")}
                  </Link>
                </li>
                <li>
                  <Link
                    href="/delete-account"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    {t("footer.link_delete", "Delete your account")}
                  </Link>
                </li>
                <li>
                  <Link
                    href="/terms#cancellation"
                    className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
                  >
                    Cancellation
                  </Link>
                </li>
              </ul>
            </div>
          </div>
        </div>

        {/* Oversized wordmark. Plain text: the old WebGL halftone and 3D lanyard pulled three.js onto
            every marketing page. */}
        <div className="flex items-center justify-center overflow-hidden py-6 sm:py-8 select-none" aria-hidden="true">
          <span className="font-display text-[clamp(5rem,22vw,17rem)] leading-[0.8] text-[var(--text)] whitespace-nowrap">
            REPSI
          </span>
        </div>

        {/* ───────────────────────────────────────────────────────────── */}
        {/* 03. THIN BOTTOM BAR (SUBTLE & RESTRAINED)                     */}
        {/* ───────────────────────────────────────────────────────────── */}
        <div className="pt-5 border-t border-[#E0E0E0] flex flex-col sm:flex-row items-center justify-between gap-4 text-xs text-[#595959]">
          <p>© {currentYear} REPSI Technologies. {t("footer.copyright", "All rights reserved. Built for fitness businesses.")}</p>

          <div className="flex items-center gap-5">
            <Link
              href="/privacy"
              className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
            >
              {t("footer.link_privacy", "Privacy")}
            </Link>
            <Link
              href="/terms"
              className="hover:text-[var(--brand-text)] transition-colors focus:outline-none focus-visible:underline"
            >
              {t("footer.link_terms", "Terms")}
            </Link>
          </div>
        </div>
      </div>
    </footer>
  );
}
