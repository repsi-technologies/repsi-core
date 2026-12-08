import type { Metadata } from "next";
import { constructMetadata } from "@/lib/seo";
import { GuidePage } from "@/features/guides/guide-page";

export const metadata: Metadata = constructMetadata({
  title: "Member Guide",
  description:
    "How to use REPSI for your own fitness and at your gym: workouts, weekly plans, nutrition, water, activity tracking, joining a gym and paying fees.",
  keywords: ["fitness app guide", "gym member app", "workout tracker India"],
  path: "/user",
});

export default function Page() {
  return <GuidePage role="user" />;
}
