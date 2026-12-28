import type { Metadata } from "next";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { HomeHero } from "@/components/marketing/home-hero";
import { ThemeSection } from "@/components/marketing/theme-section";
import { AudienceSection } from "@/components/marketing/audience-section";
import { RolesSection } from "@/components/marketing/roles-section";
import { StartSteps } from "@/components/marketing/start-steps";
import { HomePricing } from "@/components/marketing/home-pricing";
import { ReviewsSection } from "@/components/marketing/reviews-section";
import { DownloadSection } from "@/components/marketing/download-section";
import { HomeFaqSection } from "@/components/marketing/home-faq-section";
import { FinalCtaSection } from "@/components/marketing/final-cta-section";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { BackToTop } from "@/components/ui/back-to-top";
import { JsonLd } from "@/components/seo/json-ld";
import { HOME_FAQS } from "@/lib/home-faq";
import { constructMetadata, getFaqSchema, getWebsiteSchema } from "@/lib/seo";

export const metadata: Metadata = constructMetadata({
  title: "Repsi — One App to Run Your Gym or Fitness Studio",
  description:
    "Run your gym, fitness studio, yoga studio or training business from one app: members, payments, check-in, classes, workouts and reports. Made for fitness businesses everywhere. Free for 14 days.",
  keywords: [
    "best gym management software",
    "gym management app",
    "fitness center management software",
    "personal trainer management software",
  ],
  path: "/",
});

export default function MarketingLandingPage() {
  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)]">
      <JsonLd data={getWebsiteSchema()} />
      <JsonLd data={getFaqSchema(HOME_FAQS)} />

      <MarketingNav />
      <main>
        <HomeHero />
        <ThemeSection />
        <AudienceSection />
        <RolesSection />
        <HomePricing />
        <StartSteps />
        <ReviewsSection />
        <DownloadSection />
        <HomeFaqSection />
        <FinalCtaSection />
      </main>
      <MarketingFooter />
      <BackToTop />
    </div>
  );
}
