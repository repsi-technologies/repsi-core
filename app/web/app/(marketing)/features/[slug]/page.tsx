import { notFound } from "next/navigation";
import type { Metadata } from "next";
import { FEATURES_DATA } from "@/lib/features-data";
import { constructMetadata, getFaqSchema } from "@/lib/seo";
import { DetailPage, type DetailSection, type GymPhoto } from "@/components/marketing/detail-page";
import { JsonLd } from "@/components/seo/json-ld";

const SHOTS: Record<string, DetailSection["shot"]> = {
  "gym-management": "reports", "member-management": "members", "gym-billing": "payments", "gym-attendance": "checkin", "gym-analytics": "reports",
};
const PHOTOS: Record<string, GymPhoto> = {
  "trainer-management": "trainer", "workout-management": "member", "diet-management": "yoga", "gym-crm": "studio", "gym-website-builder": "studio", "gym-billing": "member",
};

interface Props {
  params: Promise<{ slug: string }>;
}

export async function generateStaticParams() {
  return Object.keys(FEATURES_DATA).map((slug) => ({ slug }));
}

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { slug } = await params;
  const feature = FEATURES_DATA[slug];

  if (!feature) {
    return constructMetadata({
      title: "Feature Not Found",
      description: "The requested feature page does not exist.",
    });
  }

  return constructMetadata({
    title: feature.title,
    description: feature.metaDescription,
    keywords: feature.keywords,
    path: `/features/${slug}`,
  });
}

export default async function FeatureDetailPage({ params }: Props) {
  const { slug } = await params;
  const feature = FEATURES_DATA[slug];

  if (!feature) {
    notFound();
  }

  const faqSchema = getFaqSchema(feature.faq);

  const breadcrumbSchema = {
    "@context": "https://schema.org",
    "@type": "BreadcrumbList",
    itemListElement: [
      {
        "@type": "ListItem",
        position: 1,
        name: "Home",
        item: "https://repsi.app",
      },
      {
        "@type": "ListItem",
        position: 2,
        name: "Features",
        item: "https://repsi.app/features",
      },
      {
        "@type": "ListItem",
        position: 3,
        name: feature.h1,
        item: `https://repsi.app/features/${slug}`,
      },
    ],
  };

  return (
    <>
      <JsonLd data={faqSchema} />
      <JsonLd data={breadcrumbSchema} />
      <DetailPage
        title={feature.h1}
        intro={feature.subtitle}
        photo={PHOTOS[slug] ?? "owner"}
        crumbs={{ label: "All features", href: "/features" }}
        sections={feature.sections.map((s, i) => ({ title: s.h2, text: s.description, points: s.bullets, shot: i === 0 ? SHOTS[slug] : undefined }))}
        faq={feature.faq}
      />
    </>
  );
}
