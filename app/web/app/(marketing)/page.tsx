import type { Metadata } from "next";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { HomeHero } from "@/components/marketing/home-hero";
import { FeatureStrip } from "@/components/marketing/feature-strip";
import { AudienceSection } from "@/components/marketing/audience-section";
import { ProductTour } from "@/components/marketing/product-tour";
import { StartSteps } from "@/components/marketing/start-steps";
import { HomePricing } from "@/components/marketing/home-pricing";
import { IndependentSection } from "@/components/marketing/independent-section";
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
  title: "Repsi — Gym Management Software for Gyms, Studios & Trainers",
  description:
    "Repsi is gym management software for gyms, fitness studios and personal trainers in India. Manage members, memberships, QR attendance, UPI payments, renewals, trainers, workouts and diet plans in one app. Plans from ₹299/month.",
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
    <div className="min-h-screen bg-white text-[var(--text)] font-sans antialiased selection:bg-[#FF5A1F] selection:text-white">
      <JsonLd data={getWebsiteSchema()} />
      <JsonLd data={getFaqSchema(HOME_FAQS)} />

      <MarketingNav />
      <main>
        <HomeHero />
        <FeatureStrip />
        <AudienceSection />
        <ProductTour />
        <StartSteps />
        <ReviewsSection />
        <HomePricing />
        <DownloadSection />
        <IndependentSection />
        <HomeFaqSection />
        <FinalCtaSection />
      </main>
      <MarketingFooter />
      <BackToTop />
    </div>
  );
}
