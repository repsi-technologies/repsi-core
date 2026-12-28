import Link from "next/link";
import type { Metadata } from "next";
import { CITY_DATA } from "@/lib/city-data";
import { constructMetadata, getFaqSchema } from "@/lib/seo";
import { DetailPage } from "@/components/marketing/detail-page";
import { JsonLd } from "@/components/seo/json-ld";

export const metadata: Metadata = constructMetadata({
  title: "Gym Management Software India | UPI Payments & WhatsApp Billing | Repsi",
  description:
    "Gym management software for India. Built for gyms, fitness studios, swimming pools, and CrossFit centers with direct UPI billing, WhatsApp reminders, and QR code attendance.",
  keywords: [
    "gym management software India",
    "gym billing software India",
    "gym software UPI payments",
    "gym management software with WhatsApp",
    "gym attendance app India",
  ],
  path: "/gym-management-software-india",
});

const faqs = [
  {
    question: "Why choose Repsi as gym management software in India?",
    answer:
      "Repsi is built specifically for Indian gym and studio owners with direct UPI/Cashfree payment links, WhatsApp reminders, numbered receipts, QR code attendance, and prices in rupees.",
  },
  {
    question: "Does Repsi issue GST invoices for gym memberships?",
    answer:
      "You can add your GSTIN so it is printed on receipts, and send receipts to members on WhatsApp. Please check your GST filing with your accountant.",
  },
];

export default function IndiaGymSoftwarePage() {
  const faqSchema = getFaqSchema(faqs);

  return (
    <>
      <JsonLd data={faqSchema} />
      <DetailPage
        title="Gym Management Software for India"
        intro="Take UPI and cash, remind people on WhatsApp and check members in with a QR code. Prices in rupees, screens in English, Tamil, Malayalam and Hindi."
        photo="owner"
        sections={[
          { title: "Check-in without extra machines", text: "Members scan a QR code with their phone or type their number on a tablet you already have.", points: ["See who is inside", "Expired plans show at the door"], shot: "checkin" },
          { title: "UPI, cash and card in one place", text: "Record what people pay, give a numbered receipt and see what is still owed.", points: ["Part payments and balances", "Your GSTIN printed on receipts"], shot: "payments" },
        ]}
        faq={faqs}
      >
        <section className="mx-auto max-w-[1200px] px-5 pt-24 sm:px-6 sm:pt-32">
          <h2 className="text-[clamp(2rem,3.6vw,2.875rem)]">Repsi in your city</h2>
          <ul className="mt-7 flex flex-wrap gap-3">
            {Object.values(CITY_DATA).map((c) => (
              <li key={c.slug}><Link href={`/cities/${c.slug}`} className="inline-flex min-h-12 items-center rounded-lg bg-[var(--teal-soft)] px-6 font-semibold transition-colors hover:bg-[var(--border)]">{c.city}</Link></li>
            ))}
          </ul>
        </section>
      </DetailPage>
    </>
  );
}
