import type { Metadata } from "next";

import { AudienceSection } from "@/components/marketing/audience-section";
import { DetailPage } from "@/components/marketing/detail-page";
import { constructMetadata } from "@/lib/seo";

export const metadata: Metadata = constructMetadata({ title: "Who uses Repsi", description: "Gyms, studios, pools, trainers and people training on their own: how each one can use Repsi.", path: "/use-cases" });

export default function Page() {
  return (
    <DetailPage title="Who Repsi is for" intro="A front desk, a trainer with twelve clients and someone going for a run all need different things. They get different screens in the same app." photo="studio">
      <AudienceSection />
    </DetailPage>
  );
}
