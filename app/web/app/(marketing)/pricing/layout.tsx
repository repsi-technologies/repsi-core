import type { Metadata } from "next";
import { constructMetadata } from "@/lib/seo";

export const metadata: Metadata = constructMetadata({
  title: "Pricing — Gym Management Software from ₹299/month",
  description: "Start with the Basic plan at ₹299 a month and add only the extras your gym needs: CRM, website, diet plans, classes or more members. Save up to 35% when you pay yearly.",
  path: "/pricing",
});

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
