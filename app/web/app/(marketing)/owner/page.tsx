import type { Metadata } from "next";
import { constructMetadata } from "@/lib/seo";
import { GuidePage } from "@/features/guides/guide-page";

export const metadata: Metadata = constructMetadata({
  title: "Gym Owner Guide",
  description:
    "How to run your gym on REPSI: gym setup, membership plans, member sections and fees, join requests, UPI payment proofs, reminders, trainers and daily running.",
  keywords: ["gym owner guide", "how to use REPSI", "gym fee collection app", "gym member approval"],
  path: "/owner",
});

export default function Page() {
  return <GuidePage role="owner" />;
}
