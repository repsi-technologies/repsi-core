/**
 * Homepage FAQ. Rendered as visible content and as FAQPage JSON-LD, so answers must stay
 * factual and match what the product actually does (search engines and AI answer engines
 * quote these directly). Keep pricing in sync with lib/plan-catalog.json.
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
      "Repsi is one app for running a gym, fitness studio, yoga or Pilates studio, sports club or personal training business. Owners manage members, memberships, attendance, payments, trainers, classes, workout plans and diet plans in one place, and members use the Repsi app to check in, follow workouts and chat with their trainer.",
  },
  {
    id: "who_for",
    question: "Who is Repsi for?",
    answer:
      "Any fitness business, with one location or many, anywhere in the world. You keep your accounts in your own currency, and the app works in English, Tamil, Malayalam and Hindi. Repsi is made in India.",
  },
  {
    id: "features",
    question: "What features does Repsi include?",
    answer:
      "Member and membership management, QR code attendance, online and UPI payments with invoices and receipts, renewal reminders by app and email, WhatsApp messages in one tap, trainer management, workout and diet plans, trainer–member chat, classes, leads and follow-ups, your own website, expense tracking, reports and analytics.",
  },
  {
    id: "pricing",
    question: "How much does Repsi cost?",
    answer:
      "Basic is ₹299 or $19 a month for up to 100 members, plus a one-time setup fee (₹499 in India). Growth is ₹499 or $39 with unlimited members, up to 10 trainers and free setup. Pro is ₹999 or $79 with no limits. Every plan has every feature, paying yearly costs less, and the first 14 days are free. Prices in euros and pounds are on the pricing page.",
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
    question: "Is my business's data kept separate and secure?",
    answer:
      "Every business's data is kept in its own workspace, access is controlled by roles (owner, admin, manager, front desk, trainer, member), and important changes such as payments and membership updates are kept as history rather than overwritten.",
  },
];
