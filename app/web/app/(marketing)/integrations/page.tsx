import type { Metadata } from "next";

import { DetailPage } from "@/components/marketing/detail-page";
import { constructMetadata } from "@/lib/seo";

export const metadata: Metadata = constructMetadata({ title: "Integrations", description: "What Repsi works with today: UPI, WhatsApp, email, Google sign-in, Google Meet and Zoom links, and health apps on your phone.", path: "/integrations" });

export default function Page() {
  return (
    <DetailPage
      title="Works with what you already use"
      intro="Repsi uses the tools people already have on their phones."
      photo="member"
      sections={[
        { title: "UPI", text: "Show your UPI QR to a member, then record the payment and send a receipt." },
        { title: "WhatsApp", text: "Open a chat with a member with the message already written." },
        { title: "Google Meet and Zoom", text: "Trainers add their own meeting link to an online session. Clients tap to join." },
        { title: "Health apps", text: "Members can let the app read steps and watch workouts from Health Connect or Apple Health." },
        { title: "Excel and CSV", text: "Bring your member list in, and take reports out." },
        { title: "Google sign-in", text: "Sign up and sign in with a Google account or a mobile number." },
      ]}
    />
  );
}
