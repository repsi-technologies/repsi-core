import type { Metadata, Viewport } from "next";
import "./globals.css";
import { ThemeProvider } from "@/components/layout/theme-provider";
import { DesktopShell } from "@/components/layout/desktop-shell";
import { AuthProvider } from "@/components/providers/auth-provider";
import localFont from "next/font/local";

import { LanguageProvider } from "@/lib/i18n";
import { SUPPORTED_LANGUAGES } from "@/lib/i18n/languages";
import { DynamicPageTitle } from "@/components/layout/dynamic-page-title";
import { LIGHT_ONLY_PREFIXES } from "@/lib/marketing-routes";
import { THEME_IDS } from "@/lib/themes";

// Self-hosted by next/font: no request to Google Fonts, and the Latin face is preloaded. The Indic
// faces are not preloaded; a browser fetches them only when that script is on the page.
// Anek is one family across all four scripts (Open Font License, see app/fonts/OFL-Anek.txt).
// Variable files: weight 400-700, width 100-112 (headings use the wider end, see globals.css).
const anek = localFont({ src: "./fonts/AnekLatin.woff2", weight: "400 700", declarations: [{ prop: "font-stretch", value: "100% 112%" }], display: "swap", variable: "--font-anek" });
const anekTamil = localFont({ src: "./fonts/AnekTamil.woff2", weight: "400 700", declarations: [{ prop: "font-stretch", value: "100% 112%" }], display: "swap", preload: false, variable: "--font-anek-ta" });
const anekMalayalam = localFont({ src: "./fonts/AnekMalayalam.woff2", weight: "400 700", declarations: [{ prop: "font-stretch", value: "100% 112%" }], display: "swap", preload: false, variable: "--font-anek-ml" });
const anekDevanagari = localFont({ src: "./fonts/AnekDevanagari.woff2", weight: "400 700", declarations: [{ prop: "font-stretch", value: "100% 112%" }], display: "swap", preload: false, variable: "--font-anek-hi" });

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  maximumScale: 5,
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#F5F5F5" },
    { media: "(prefers-color-scheme: dark)", color: "#121212" },
  ],
};

export const metadata: Metadata = {
  metadataBase: new URL("https://repsi.app"),
  title: {
    default: "Repsi",
    template: "%s | Repsi",
  },
  description:
    "Run your gym, fitness studio or club from one app: members, payments, attendance, classes, trainers and workouts.",
  keywords: ["gym management", "fitness studio software", "membership management", "gym software", "Repsi"],
  authors: [{ name: "Repsi" }],
  openGraph: {
    title: "Repsi",
    description: "Run your gym, fitness studio or club from one app: members, payments, classes and workouts.",
    url: "https://repsi.app",
    siteName: "Repsi",
    locale: "en",
    type: "website",
    images: [
      {
        url: "https://repsi.app/images/og-image.png",
        secureUrl: "https://repsi.app/images/og-image.png",
        width: 1200,
        height: 630,
        type: "image/png",
        alt: "Repsi, the app for gyms and fitness studios",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: "Repsi",
    description: "Run your gym, fitness studio or club from one app.",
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
      className={`${anek.variable} ${anekTamil.variable} ${anekMalayalam.variable} ${anekDevanagari.variable}`}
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
              <DesktopShell />
              {children}
            </LanguageProvider>
          </AuthProvider>
        </ThemeProvider>
      </body>
    </html>
  );
}
