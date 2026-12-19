import type { Metadata } from "next";
import { KioskScreen } from "@/features/kiosk/kiosk-screen";

export const metadata: Metadata = { title: "Check in", robots: { index: false, follow: false } };

export default function KioskPage() {
  return <KioskScreen />;
}
