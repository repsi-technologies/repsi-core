import type { Metadata } from "next";
import { constructMetadata } from "@/lib/seo";

export const metadata: Metadata = constructMetadata({
  title: "Pricing — Basic, Growth and Pro for Gyms and Studios",
  description: "Three plans with every feature included: Basic from ₹299 or $19 a month, Growth and Pro. Prices in rupees, dollars, euros and pounds. Free for 14 days.",
  path: "/pricing",
});

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
