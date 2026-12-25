import { notFound } from "next/navigation";
import type { Metadata } from "next";
import { COMPARISON_DATA } from "@/lib/compare-data";
import { constructMetadata, getFaqSchema } from "@/lib/seo";
import { DetailPage } from "@/components/marketing/detail-page";
import { JsonLd } from "@/components/seo/json-ld";
import { Check, Minus } from "lucide-react";

interface Props {
  params: Promise<{ slug: string }>;
}

export async function generateStaticParams() {
  return Object.keys(COMPARISON_DATA).map((slug) => ({ slug }));
}

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { slug } = await params;
  const comp = COMPARISON_DATA[slug];

  if (!comp) {
    return constructMetadata({
      title: "Comparison Not Found",
      description: "The requested comparison page does not exist.",
    });
  }

  return constructMetadata({
    title: comp.title,
    description: comp.metaDescription,
    keywords: comp.keywords,
    path: `/compare/${slug}`,
  });
}

export default async function ComparisonDetailPage({ params }: Props) {
  const { slug } = await params;
  const comp = COMPARISON_DATA[slug];

  if (!comp) {
    notFound();
  }

  const faqSchema = getFaqSchema(comp.faq);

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
        name: "Compare",
        item: "https://repsi.app/compare",
      },
      {
        "@type": "ListItem",
        position: 3,
        name: comp.h1,
        item: `https://repsi.app/compare/${slug}`,
      },
    ],
  };

  const cell = (has: boolean | string) =>
    typeof has === "string" ? has : has ? <><Check className="mx-auto size-5 text-[var(--success)]" strokeWidth={3} aria-hidden /><span className="sr-only">Yes</span></>
      : <><Minus className="mx-auto size-5 text-[var(--text-secondary)]" aria-hidden /><span className="sr-only">No</span></>;

  return (
    <>
      <JsonLd data={faqSchema} />
      <JsonLd data={breadcrumbSchema} />
      <DetailPage
        title={comp.h1}
        intro={comp.subtitle}
        photo="member"
        sections={[{ title: "In short", text: comp.summary }, ...comp.keyDifferences.map((d) => ({ title: d.title, text: d.description }))]}
        faq={comp.faq}
      >
        <section className="mx-auto max-w-[1200px] px-5 pt-24 sm:px-6 sm:pt-32">
          <h2 className="mb-8 text-[clamp(2rem,3.6vw,2.875rem)]">Side by side</h2>
          <div className="overflow-x-auto rounded-[28px] bg-[var(--surface)] px-5 sm:px-8">
            <table className="w-full text-left text-[17px]">
              <thead>
                <tr className="font-display text-xl">
                  <th className="py-5 pr-4 font-bold">Feature</th>
                  <th className="px-4 py-5 text-center font-bold">Repsi</th>
                  <th className="px-4 py-5 text-center font-bold">{comp.competitor}</th>
                </tr>
              </thead>
              <tbody>
                {comp.featuresMatrix.map((row) => (
                  <tr key={row.feature} className="border-t border-[var(--divider)]">
                    <th scope="row" className="py-4 pr-4 font-semibold">{row.feature}{row.notes && <span className="block text-[15px] font-normal text-[var(--text-secondary)]">{row.notes}</span>}</th>
                    <td className="px-4 py-4 text-center">{cell(row.repsiHas)}</td>
                    <td className="px-4 py-4 text-center">{cell(row.competitorHas)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      </DetailPage>
    </>
  );
}
