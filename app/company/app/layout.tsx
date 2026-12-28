import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import { Header } from "@/components/header";
import { EMAIL, REPSI, SITE } from "@/lib/site";
import "./globals.css";

// Open Font License, see fonts/OFL-Anek.txt. The same file as repsi.app and the app.
const anek = localFont({ src: "./fonts/AnekLatin.woff2", weight: "400 700", declarations: [{ prop: "font-stretch", value: "100% 112%" }], display: "swap", variable: "--font-anek" });

const description = "We make software for gyms, fitness studios, trainers, runners and riders, with our own hardware on the way. Makers of Repsi.";

export const viewport: Viewport = { width: "device-width", initialScale: 1, themeColor: "#FFFFFF" };

export const metadata: Metadata = {
  metadataBase: new URL(SITE),
  title: { default: "Repsi Technologies", template: "%s | Repsi Technologies" },
  description,
  openGraph: { type: "website", siteName: "Repsi Technologies", description },
  twitter: { card: "summary_large_image" },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={anek.variable}>
      <body>
        <a href="#main" className="skip">Skip to content</a>
        <Header />
        <main id="main">{children}</main>
        <footer className="wrap footer">
          <span>Repsi Technologies, India</span>
          <a href={`mailto:${EMAIL}`}>{EMAIL}</a>
          <a href={REPSI}>repsi.app</a>
        </footer>
      </body>
    </html>
  );
}
