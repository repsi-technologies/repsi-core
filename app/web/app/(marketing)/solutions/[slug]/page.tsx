import { notFound } from "next/navigation";
import type { Metadata } from "next";
import { SOLUTION_ALIASES, SOLUTIONS_DATA } from "@/lib/solutions-data";
import { constructMetadata, getFaqSchema } from "@/lib/seo";
import { DetailPage } from "@/components/marketing/detail-page";
import { JsonLd } from "@/components/seo/json-ld";

interface Props {
  params: Promise<{ slug: string }>;
}

export async function generateStaticParams() {
  return Object.keys(SOLUTIONS_DATA).map((slug) => ({ slug }));
}

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { slug } = await params;
  const solution = SOLUTIONS_DATA[slug];

  if (!solution) {
    return constructMetadata({
      title: "Solution Not Found",
      description: "The requested solution page does not exist.",
    });
  }

  return constructMetadata({
    title: solution.title,
    description: solution.metaDescription,
    keywords: solution.keywords,
    path: `/solutions/${SOLUTION_ALIASES[slug] ?? slug}`,
  });
}

export default async function SolutionDetailPage({ params }: Props) {
  const { slug } = await params;
  const solution = SOLUTIONS_DATA[slug];

  if (!solution) {
    notFound();
  }

  const faqSchema = getFaqSchema(solution.faq);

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
        name: "Solutions",
        item: "https://repsi.app/#solutions",
      },
      {
        "@type": "ListItem",
        position: 3,
        name: solution.badge,
        item: `https://repsi.app/solutions/${slug}`,
      },
    ],
  };

  return (
    <>
      <JsonLd data={faqSchema} />
      <JsonLd data={breadcrumbSchema} />
      <DetailPage
        title={solution.h1}
        intro={solution.subtitle}
        photo={/yoga/.test(slug) ? "yoga" : /studio/.test(slug) ? "studio" : /crossfit/.test(slug) ? "member" : "owner"}
        sections={solution.keyBenefits.map((b) => ({ title: b.title, text: b.description }))}
        includes={{ title: "What you can use", items: solution.features }}
        faq={solution.faq}
      />
    </>
  );
}
