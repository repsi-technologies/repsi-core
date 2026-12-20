import type { Metadata, Viewport } from "next";
import "./globals.css";
import { ThemeProvider } from "@/components/layout/theme-provider";
import { DesktopShell } from "@/components/layout/desktop-shell";
import { AuthProvider } from "@/components/providers/auth-provider";
import { Barlow_Condensed, IBM_Plex_Sans, Noto_Sans_Tamil, Noto_Sans_Malayalam, Noto_Sans_Devanagari } from "next/font/google";

import { LanguageProvider } from "@/lib/i18n";
import { SUPPORTED_LANGUAGES } from "@/lib/i18n/languages";
import { DynamicPageTitle } from "@/components/layout/dynamic-page-title";
import { ImpersonationBanner } from "@/components/layout/impersonation-banner";
import { LIGHT_ONLY_PREFIXES } from "@/lib/marketing-routes";
import { THEME_IDS } from "@/lib/themes";

// Self-hosted by next/font: no render-blocking request to Google Fonts, and the Latin face is
// preloaded. The Indic faces are not preloaded; a browser fetches them only when that script is on
// the page.
const plex = IBM_Plex_Sans({
  subsets: ["latin"],
  weight: ["400", "500", "600", "700"],
  display: "swap",
  variable: "--font-plex",
});
const barlow = Barlow_Condensed({ subsets: ["latin", "latin-ext"], weight: ["700", "800"], display: "swap", variable: "--font-barlow" });
const notoTamil = Noto_Sans_Tamil({ subsets: ["tamil"], weight: ["400", "600"], display: "swap", preload: false, variable: "--font-noto-ta" });
const notoMalayalam = Noto_Sans_Malayalam({ subsets: ["malayalam"], weight: ["400", "600"], display: "swap", preload: false, variable: "--font-noto-ml" });
const notoDevanagari = Noto_Sans_Devanagari({ subsets: ["devanagari"], weight: ["400", "600"], display: "swap", preload: false, variable: "--font-noto-hi" });

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  maximumScale: 5,
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#FFFFFF" },
    { media: "(prefers-color-scheme: dark)", color: "#0F0F0F" },
  ],
};

export const metadata: Metadata = {
  metadataBase: new URL("https://repsi.app"),
  title: {
    default: "Repsi",
    template: "%s | Repsi",
  },
  description:
    "Repsi is the modern operating system for gyms. Manage members, memberships, attendance, trainers, classes, payments, and more — all in one powerful platform.",
  keywords: ["gym management", "fitness software", "membership management", "gym software", "REPSI"],
  authors: [{ name: "REPSI" }],
  openGraph: {
    title: "Repsi",
    description: "The modern operating system for gyms. Manage members, attendance, memberships and payments in one place.",
    url: "https://repsi.app",
    siteName: "Repsi",
    locale: "en_IN",
    type: "website",
    images: [
      {
        url: "https://repsi.app/images/og-image.png",
        secureUrl: "https://repsi.app/images/og-image.png",
        width: 1200,
        height: 630,
        type: "image/png",
        alt: "REPSI - Gym Management Platform",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: "Repsi",
    description: "The modern operating system for gyms.",
    images: ["https://repsi.app/images/og-image.png"],
    creator: "@repsi_app",
  },
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html
      lang="en"
      suppressHydrationWarning
      className={`${plex.variable} ${barlow.variable} ${notoTamil.variable} ${notoMalayalam.variable} ${notoDevanagari.variable}`}
    >
      <head>
        {/* Sets <html lang/dir> from the saved language before hydration (see lib/i18n). */}
        <script
          suppressHydrationWarning
          dangerouslySetInnerHTML={{
            __html: `
              (function() {
                try {
                  var lang = localStorage.getItem('repsi_preferred_locale');
                  if (lang && ${JSON.stringify(SUPPORTED_LANGUAGES.map((l) => l.code))}.indexOf(lang) !== -1) {
                    document.documentElement.lang = lang;
                    document.documentElement.dir = ${JSON.stringify(SUPPORTED_LANGUAGES.filter((l) => l.dir === "rtl").map((l) => l.code))}.indexOf(lang) !== -1 ? 'rtl' : 'ltr';
                  }
                } catch(e) {}
              })();
            `,
          }}
        />
        {/*
          Inline script to prevent flash of incorrect theme.
          Runs before React hydration — sets the class immediately.
          Defaults to light theme, and the public site is always light. Theme ids double as the <html> class (see lib/themes).
        */}
        <script
          suppressHydrationWarning
          dangerouslySetInnerHTML={{
            __html: `
              (function() {
                try {
                  var themes = ${JSON.stringify(THEME_IDS)};
                  var theme = localStorage.getItem('repsi-theme');
                  // The public site is always light, like ThemeProvider's forcedTheme.
                  var path = location.pathname.replace(/\\/+$/, '') || '/';
                  var isSite = path === '/' || ${JSON.stringify(LIGHT_ONLY_PREFIXES)}.some(function (p) {
                    return path === p || path.indexOf(p + '/') === 0;
                  });
                  if (isSite || themes.indexOf(theme) === -1) theme = 'light';
                  var cl = document.documentElement.classList;
                  themes.forEach(function (t) { cl.remove(t); });
                  cl.add(theme);
                } catch(e) {}
              })();
            `,
          }}
        />
      </head>
      <body suppressHydrationWarning>
        <ThemeProvider
          attribute="class"
          defaultTheme="light"
          themes={THEME_IDS}
          enableSystem={false}
          disableTransitionOnChange
          storageKey="repsi-theme"
        >
          <AuthProvider>
            <LanguageProvider>
              <DynamicPageTitle />
              <ImpersonationBanner />
              <DesktopShell />
              {children}
            </LanguageProvider>
          </AuthProvider>
        </ThemeProvider>
      </body>
    </html>
  );
}
