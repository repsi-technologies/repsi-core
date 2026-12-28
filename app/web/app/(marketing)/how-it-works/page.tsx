import type { Metadata } from "next";

import { StartSteps } from "@/components/marketing/start-steps";
import { DetailPage } from "@/components/marketing/detail-page";
import { constructMetadata } from "@/lib/seo";

export const metadata: Metadata = constructMetadata({ title: "How Repsi works", description: "Set up your gym, bring your members and open the doors: how Repsi works, step by step.", path: "/how-it-works" });

export default function Page() {
  return (
    <DetailPage title="How Repsi works" intro="Most gyms are ready in an afternoon. You need your price list and your member list." photo="owner">
      <StartSteps />
    </DetailPage>
  );
}
