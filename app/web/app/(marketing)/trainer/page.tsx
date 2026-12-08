import type { Metadata } from "next";
import { constructMetadata } from "@/lib/seo";
import { GuidePage } from "@/features/guides/guide-page";

export const metadata: Metadata = constructMetadata({
  title: "Trainer Guide",
  description:
    "How trainers use REPSI: join your gym, manage clients, build and assign workout and diet plans, run sessions and mark attendance.",
  keywords: ["personal trainer app guide", "gym trainer app", "assign workout plans"],
  path: "/trainer",
});

export default function Page() {
  return <GuidePage role="trainer" />;
}
