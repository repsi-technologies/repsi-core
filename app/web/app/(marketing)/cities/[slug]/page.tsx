import { notFound } from "next/navigation";
import type { Metadata } from "next";
import { CITY_DATA } from "@/lib/city-data";
import { constructMetadata, getFaqSchema } from "@/lib/seo";
import { DetailPage } from "@/components/marketing/detail-page";
import { JsonLd } from "@/components/seo/json-ld";

interface Props {
  params: Promise<{ slug: string }>;
}

export async function generateStaticParams() {
  return Object.keys(CITY_DATA).map((slug) => ({ slug }));
}

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { slug } = await params;
  const cityInfo = CITY_DATA[slug];

  if (!cityInfo) {
    return constructMetadata({
      title: "City Page Not Found",
      description: "The requested city page does not exist.",
    });
  }

  return constructMetadata({
    title: cityInfo.title,
    description: cityInfo.metaDescription,
    keywords: cityInfo.keywords,
    path: `/cities/${slug}`,
  });
}

export default async function CityDetailPage({ params }: Props) {
  const { slug } = await params;
  const cityInfo = CITY_DATA[slug];

  if (!cityInfo) {
    notFound();
  }

  const faqSchema = getFaqSchema(cityInfo.faq);

  const localBusinessSchema = {
    "@context": "https://schema.org",
    "@type": "SoftwareApplication",
    name: `Repsi Gym Software ${cityInfo.city}`,
    areaServed: {
      "@type": "City",
      name: cityInfo.city,
      containedIn: cityInfo.state,
    },
    description: cityInfo.metaDescription,
    applicationCategory: "BusinessApplication",
  };

  return (
    <>
      <JsonLd data={faqSchema} />
      <JsonLd data={localBusinessSchema} />
      <DetailPage
        title={cityInfo.h1}
        intro={cityInfo.subtitle}
        photo="owner"
        crumbs={{ label: "Repsi across India", href: "/gym-management-software-india" }}
        sections={[{ title: `For gym and studio owners in ${cityInfo.city}`, text: cityInfo.localContext }, { title: "What it costs", text: cityInfo.pricingContext }]}
        includes={{ title: `What gyms in ${cityInfo.city} can use`, items: cityInfo.popularFeatures }}
        faq={cityInfo.faq}
      />
    </>
  );
}
