import type { Metadata } from "next";

import { DetailPage } from "@/components/marketing/detail-page";
import { constructMetadata } from "@/lib/seo";

export const metadata: Metadata = constructMetadata({ title: "Repsi for gym and studio owners", description: "See income, dues, visits and staff for every branch, from your phone.", path: "/solutions/owners" });

export default function Page() {
  return (
    <DetailPage
      title="Repsi for gym and studio owners"
      intro="Open the app and know how the gym is doing, even when you are not there."
      photo="owner"
      sections={[
        { title: "Money without a notebook", text: "What came in today, how it was paid and who still owes you.", points: ["Numbered receipts", "Cash drawer count at closing"], shot: "payments" },
        { title: "The few things that need you", text: "Plans ending this week, join requests and payments waiting for your yes.", points: ["Your team sees only what their role allows", "Changes are kept as history"], shot: "reports" },
      ]}
    />
  );
}
