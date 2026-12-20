/**
 * Homepage FAQ. Rendered as visible content and as FAQPage JSON-LD, so answers must stay
 * factual and match what the product actually does (search engines and AI answer engines
 * quote these directly). Keep pricing in sync with lib/flex-catalog.json.
 */
export interface HomeFaq {
  id: string;
  question: string;
  answer: string;
}

export const HOME_FAQS: HomeFaq[] = [
  {
    id: "what_is_repsi",
    question: "What is Repsi?",
    answer:
      "Repsi is gym management software for gyms, fitness studios, yoga studios, swimming pools and personal trainers. Owners manage members, memberships, attendance, payments, trainers, classes, workout plans and diet plans from one dashboard, and members use the Repsi app to check in, follow workouts and chat with their trainer.",
  },
  {
    id: "who_for",
    question: "Who is Repsi gym management software for?",
    answer:
      "Repsi is built for independent gyms, multi-branch fitness chains, boutique studios, CrossFit boxes, yoga studios, swimming pools and personal trainers — especially in India, with INR pricing, UPI payments and an interface in English, Tamil, Malayalam and Hindi.",
  },
  {
    id: "features",
    question: "What features does Repsi include?",
    answer:
      "Member and membership management, QR code attendance, online and UPI payments with invoices and receipts, automated WhatsApp, SMS and email renewal reminders, trainer management, workout and diet plans, trainer–member chat, classes, CRM and leads, a gym website builder, expense tracking, reports and analytics.",
  },
  {
    id: "pricing",
    question: "How much does Repsi cost?",
    answer:
      "The Basic plan is ₹299 per month and covers 50 members, 3 trainers and 3 staff. You add extras such as a CRM, a gym website, diet plans or more members only if you need them, from ₹99 per month each. Paying for 3, 6 or 12 months at a time costs less, and every gym starts with a 14-day free trial.",
  },
  {
    id: "mobile",
    question: "Does Repsi have a mobile app for members and trainers?",
    answer:
      "Yes. Members get an Android app to check in with a QR pass, follow assigned workouts, track progress, view payments and message their trainer. Trainers use the same app to manage their clients, workout plans and diet plans.",
  },
  {
    id: "switch",
    question: "Can I move my existing members into Repsi?",
    answer:
      "Yes. You can import members from a CSV file, and Repsi detects duplicates by phone and email so your existing records stay clean.",
  },
  {
    id: "data",
    question: "Is my gym's data kept separate and secure?",
    answer:
      "Every gym's data is isolated to its own workspace, access is controlled by roles (owner, admin, manager, front desk, trainer, member), and important changes such as payments and membership updates are kept as history rather than overwritten.",
  },
];
