import { IBM_Plex_Sans } from "next/font/google";

// Gym owners' own websites keep the typeface they were built with; the rest of the site uses Figtree.
const plex = IBM_Plex_Sans({ subsets: ["latin"], weight: ["400", "500", "600", "700"], display: "swap", variable: "--font-plex" });

export default function GymSiteLayout({ children }: { children: React.ReactNode }) {
  return <div className={plex.variable}>{children}</div>;
}
