import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import { Header } from "@/components/header";
import { EMAIL, REPSI, SITE } from "@/lib/site";
import "./globals.css";

// Open Font License, see fonts/OFL.txt. The same files as repsi.app and the app.
const figtree = localFont({
  src: [
    { path: "./fonts/Figtree-Regular.ttf", weight: "400" },
    { path: "./fonts/Figtree-Medium.ttf", weight: "500" },
    { path: "./fonts/Figtree-SemiBold.ttf", weight: "600" },
    { path: "./fonts/Figtree-Bold.ttf", weight: "700" },
  ],
  display: "swap",
  variable: "--font-figtree",
});
const gabarito = localFont({ src: "./fonts/Gabarito-Bold.ttf", weight: "700", display: "swap", variable: "--font-gabarito" });

const description = "We make software for gyms, trainers, runners and riders, with our own hardware on the way. Makers of Repsi.";

export const viewport: Viewport = { width: "device-width", initialScale: 1, themeColor: "#FFFFFF" };

export const metadata: Metadata = {
  metadataBase: new URL(SITE),
  title: { default: "Repsi Technologies", template: "%s | Repsi Technologies" },
  description,
  openGraph: { type: "website", siteName: "Repsi Technologies", locale: "en_IN", description },
  twitter: { card: "summary_large_image" },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${figtree.variable} ${gabarito.variable}`}>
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
