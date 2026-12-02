/**
 * Customer reviews shown on the homepage (components/marketing/reviews-section.tsx).
 *
 * Only add reviews from real customers who agreed to be quoted. The section stays hidden while this
 * list is empty, so the site never shows placeholder or invented testimonials.
 *
 * Example:
 *   { name: "Priya S.", role: "Owner", org: "Iron Temple Gym", city: "Coimbatore", rating: 5,
 *     quote: "Renewal reminders on WhatsApp cut our unpaid dues in half." }
 */
export type Review = {
  name: string;
  /** "Owner", "Trainer", "Member", "Independent athlete"… */
  role: string;
  /** Gym or studio name; leave out for independent users. */
  org?: string;
  city?: string;
  /** 1–5 */
  rating: number;
  quote: string;
  /** Optional square photo under /public/images/reviews/. */
  photo?: string;
};

export const REVIEWS: Review[] = [];
