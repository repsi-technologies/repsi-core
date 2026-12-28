"use client";

import React from "react";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { PricingSection } from "@/components/marketing/pricing-section";
import { BackToTop } from "@/components/ui/back-to-top";

export default function FullPricingPage() {
  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] font-sans antialiased selection:bg-[#FF5A1F] selection:text-[#0A0A0A] flex flex-col">
      <MarketingNav />

      <main className="flex-1">
        {/* Streamlined, single-job Pricing Page */}
        <PricingSection />
      </main>

      <MarketingFooter />
      <BackToTop />
    </div>
  );
}
