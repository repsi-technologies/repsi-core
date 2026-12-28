export const SITE = "https://repsitechnologies.in";
export const REPSI = "https://repsi.app";
// repsi.app's address until the company has its own.
export const EMAIL = "contact@repsi.app";

export const mailto = (subject: string) => `mailto:${EMAIL}?subject=${encodeURIComponent(subject)}`;

export const NAV = [
  { href: "/products", label: "Products" },
  { href: "/what-we-do", label: "What we do" },
  { href: "/contact", label: "Contact" },
];

export type Product = {
  id: string;
  name: string;
  kind: string;
  tone: "orange" | "black" | "grey" | "soft";
  available: boolean;
  short: string;
  long: string;
  points: string[];
};

// Only Repsi can be bought today. The other three describe what is planned, so they must read that way.
export const PRODUCTS: Product[] = [
  {
    id: "repsi",
    name: "Repsi",
    kind: "Fitness business software",
    tone: "orange",
    available: true,
    short: "Members, check-in, payments and training for gyms, fitness studios and trainers.",
    long: "Repsi runs the working day of a gym, a fitness studio or any fitness business. The owner sees who came in, who paid and whose plan is ending. Trainers get their clients, plans and sessions. Members get one app for check-in, workouts, food, runs and steps.",
    points: [
      "QR check-in at the door, from a tablet or a phone",
      "Plans, renewals, payments and receipts",
      "A mode for trainers with their own clients",
      "Free to use on your own",
    ],
  },
  {
    id: "track",
    name: "Repsi Track",
    kind: "Cycling",
    tone: "black",
    available: false,
    short: "Record rides, routes and climbs, and see how you’re improving.",
    long: "An app for people who ride. It will record the route, the climbs and the time, then show how this month compares with the last one.",
    points: ["Routes and climbs on a map", "Progress on the roads you ride most", "The same account as Repsi"],
  },
  {
    id: "attendance",
    name: "Repsi Attendance",
    kind: "Entrance hardware",
    tone: "grey",
    available: false,
    short: "A device at the entrance that checks members in and talks to Repsi.",
    long: "Today members check in with a tablet or a phone. This will be a device made for the job, fixed at the entrance, that tells Repsi who walked in.",
    points: ["Check-in without a person at the desk", "Plan status shown at the door", "Attendance goes straight into Repsi"],
  },
  {
    id: "gps",
    name: "Repsi GPS",
    kind: "Location tracking",
    tone: "soft",
    available: false,
    short: "A small tracker for runs and rides when you leave your phone behind.",
    long: "Some people don’t want a phone on a run. This will be a small tracker that records where you went and hands the route to your Repsi account afterwards.",
    points: ["Records a route on its own", "Small enough to forget about", "Works with Repsi and Repsi Track"],
  },
];
