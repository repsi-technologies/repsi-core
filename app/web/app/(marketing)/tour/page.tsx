import type { Metadata } from "next";

import { DetailPage } from "@/components/marketing/detail-page";
import { constructMetadata } from "@/lib/seo";

export const metadata: Metadata = constructMetadata({ title: "Product tour", description: "See the Repsi screens a gym uses every day: check-in, members, payments and reports.", path: "/tour" });

export default function Page() {
  return (
    <DetailPage
      title="Product tour"
      intro="Four screens your front desk will use every day, shown with a demo gym."
      photo="studio"
      sections={[
        { title: "Who is inside right now", text: "The front desk screen fills up as members scan in.", points: ["Check people in and out", "Paid and expired plans marked"], shot: "checkin" },
        { title: "Every member in one list", text: "Search a name or number and open their plan, payments and visits.", points: ["Filter by active, ending soon or expired", "Add someone with a name and a mobile number"], shot: "members" },
        { title: "What came in and what is owed", text: "This month's collection, how people paid, and who to remind.", points: ["UPI, cash and card side by side", "Dues sorted by how late they are"], shot: "payments" },
        { title: "The day at a glance", text: "Home shows income, visits and the few things that need you.", points: ["Busiest hour of the day", "Plans ending this week"], shot: "reports" },
      ]}
    />
  );
}
