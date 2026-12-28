import type { Metadata } from "next";
import Link from "next/link";
import { LegalPage, LegalSection } from "@/components/marketing/legal-page";

export const metadata: Metadata = {
  title: "Privacy Policy",
  description: "What Repsi collects, why, who handles it, and how to see or delete your data.",
  alternates: { canonical: "/privacy" },
};

export default function PrivacyPolicyPage() {
  return (
    <LegalPage
      title="Privacy policy"
      updated="20 December 2026"
      intro="Repsi is made by Repsi Technologies. Gyms use it to run their business, and anyone can use it to track their own fitness. This policy covers the Repsi apps, my.repsi.app and repsi.app."
    >
      <LegalSection title="What we collect">
        <ul>
          <li><strong>Your account:</strong> name, mobile number, email address, profile photo, and how you sign in (Google, a WhatsApp code, or email and password).</li>
          <li><strong>Gym records:</strong> if you join a gym, or a gym adds you, your membership, payments, receipts, attendance, classes, and the workout and diet plans your trainer sets.</li>
          <li><strong>Fitness you record:</strong> workouts, food and water, body measurements, goals, and walks or runs.</li>
          <li><strong>Gym business details:</strong> for owners, the gym&apos;s name, address, contact details, staff, plans and billing history.</li>
          <li><strong>Technical data:</strong> server logs and security records, such as sign-in times and network address, used to keep accounts safe. repsi.app may also measure page visits with Google Analytics.</li>
        </ul>
      </LegalSection>

      <LegalSection id="permissions" title="What the Android app asks for">
        <p>Each of these is optional, and asked for only when you use the feature. You can turn any of them off in your phone&apos;s settings.</p>
        <ul>
          <li><strong>Location:</strong> used only while you record a walk, run or ride that you started, including when the screen is off during that activity. A notification shows while it is recording. We store the route with your activity. We don&apos;t track your location at any other time.</li>
          <li><strong>Camera and photos:</strong> to scan a gym&apos;s QR code, take a profile photo, or attach a meal or payment photo you choose.</li>
          <li><strong>Notifications:</strong> for gym updates, reminders and the activity you are recording.</li>
        </ul>
      </LegalSection>

      <LegalSection id="health" title="Health Connect data">
        <p>
          If you connect Health Connect, Repsi reads your daily <strong>steps, distance and active calories</strong>. It never writes to Health Connect.
          We use these only to show your activity, goals and progress to you in the app.
        </p>
        <p>
          We don&apos;t sell Health Connect data, use it for advertising, or share it with data brokers, insurers or lenders. You can disconnect at any
          time in the app or in Health Connect, and the daily totals we saved are erased when you delete your account.
        </p>
      </LegalSection>

      <LegalSection title="How we use it">
        <p>To run the service: signing you in, checking you in, recording payments, sending the reminders your gym sets up, showing your progress, giving support, and preventing misuse. We don&apos;t sell personal data.</p>
      </LegalSection>

      <LegalSection title="Who else handles it">
        <ul>
          <li><strong>Your gym:</strong> its owner, staff and trainers see your membership record with them. Your own fitness log is yours and isn&apos;t shown to a gym unless the app tells you it is shared.</li>
          <li><strong>Messages:</strong> WhatsApp and email delivery providers receive your number or address and the message.</li>
          <li><strong>Payments:</strong> Cashfree or Razorpay handle online payments. We never see or store card numbers or UPI PINs.</li>
          <li><strong>Photos and hosting:</strong> our hosting and image storage providers keep data for us.</li>
          <li><strong>AI features:</strong> when you use the AI coach, a meal scan or a payment screenshot check, the text or photo needed for it is sent to Google Gemini or Groq.</li>
          <li><strong>Maps:</strong> MapTiler or OpenStreetMap supply map images, and so receive the area of the map being viewed.</li>
          <li><strong>The law:</strong> we share data if the law requires it.</li>
        </ul>
      </LegalSection>

      <LegalSection title="Keeping it safe">
        <p>Data is encrypted while it travels between your device and our servers. Each gym&apos;s records are kept separate, and what staff can see depends on their role. No system is perfectly secure. If a breach affects you, we will tell you.</p>
      </LegalSection>

      <LegalSection title="How long we keep it, and deleting it">
        <p>
          We keep your data while your account is open. You can delete your account at any time in the app or on the web: see{" "}
          <Link href="/delete-account">Delete your Repsi account</Link> for the steps and what stays. Records a gym keeps about its members belong to that
          gym, so ask the gym to correct or remove those. Gym and studio owners can export their members and payments from the dashboard.
        </p>
      </LegalSection>

      <LegalSection title="Children">
        <p>Repsi isn&apos;t for children under 13. If you are under 18, use it with the permission of your parent or guardian. A gym may keep a membership record for a younger member with that permission.</p>
      </LegalSection>

      <LegalSection title="Your choices and contact">
        <p>
          You can ask to see, correct or delete your data, or withdraw a consent you gave, by writing to{" "}
          <a href="mailto:support@repsi.app">support@repsi.app</a>. If we change this policy in a way that matters, we will say so here and in the app.
        </p>
      </LegalSection>
    </LegalPage>
  );
}
