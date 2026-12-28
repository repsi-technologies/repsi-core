import type { Metadata } from "next";

import { FinalCtaSection } from "@/components/marketing/final-cta-section";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { TrainerPage } from "@/components/marketing/trainer-page";
import { constructMetadata } from "@/lib/seo";

export const metadata: Metadata = constructMetadata({ title: "Software for Personal Trainers & Coaches | Repsi", description: "Run personal training without a gym: clients, workout and diet plans, sessions with video call links, reminders and fees in one app.", path: "/solutions/personal-trainers" });

export default function Page() {
  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)]">
      <MarketingNav />
      <main>
        <TrainerPage />
        <FinalCtaSection />
      </main>
      <MarketingFooter />
    </div>
  );
}
