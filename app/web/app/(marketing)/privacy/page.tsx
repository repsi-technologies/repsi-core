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
      updated="1 January 2027"
      intro="Repsi is made by Repsi Technologies. Gyms use it to run their business, and anyone can use it to track their own fitness. This policy covers the Repsi apps, my.repsi.app and repsi.app."
    >
      <LegalSection title="What we collect">
        <ul>
          <li><strong>Your account:</strong> name, mobile number, email address, profile photo, and how you sign in (Google, a WhatsApp code, or email and password).</li>
          <li><strong>Your birth month and year:</strong> asked once, before AI is first used, to check that you are 18 or over. If your gym saved your date of birth, or you gave your age in your fitness profile, we use that for the same check.</li>
          <li><strong>Gym records:</strong> if you join a gym, or a gym adds you, your membership, payments, receipts, attendance, classes, and the workout and diet plans your trainer sets.</li>
          <li><strong>Documents:</strong> files your gym adds to your record, such as agreements, waivers, ID proof and medical forms, and payment screenshots you send as proof.</li>
          <li><strong>Messages:</strong> what you and your trainer write to each other in the app.</li>
          <li><strong>Fitness you record:</strong> workouts, food and water, body measurements, goals, and walks or runs.</li>
          <li><strong>Progress photos:</strong> pictures of yourself you choose to add to a six-pack goal, with the date. Only you can see them in the app: not your gym, not your trainer. They are never sent to an AI company or used for Shop offers.</li>
          <li><strong>History you bring in:</strong> if you import a Strava or MyFitnessPal export, the file is read on your phone. We save the activities, routes and meals you choose to bring in, not the file itself.</li>
          <li><strong>Gym business details:</strong> for owners, the gym&apos;s name, address, contact details, staff, plans and billing history. If you want members to pay you directly, also your UPI ID, payment QR code, payment phone number or bank account details.</li>
          <li><strong>Reports you send us:</strong> if you report an AI answer, we keep that answer, your reason and what you write, so our team can review it.</li>
          <li><strong>Technical data:</strong> server logs and security records, such as sign-in times and network address, used to keep accounts safe. On repsi.app we count page visits and button presses ourselves, without cookies. To tell visitors apart within one day we keep a scrambled code made from the network address and browser, and erase it the next day.</li>
        </ul>
      </LegalSection>

      <LegalSection id="permissions" title="What the Android app asks for">
        <p>Each of these is optional, and asked for only when you use the feature. You can turn any of them off in your phone&apos;s settings.</p>
        <ul>
          <li><strong>Location:</strong> used only while you record a walk, run or ride that you started, including when the screen is off during that activity. A notification shows while it is recording. We store the route with your activity. We don&apos;t track your location at any other time.</li>
          <li><strong>Camera and photos:</strong> to scan a gym&apos;s QR code, scan a barcode on food, take a profile or progress photo, or attach a meal or payment photo you choose.</li>
          <li><strong>Notifications:</strong> for gym updates, reminders and the activity you are recording.</li>
        </ul>
      </LegalSection>

      <LegalSection id="health" title="Health Connect data">
        <p>
          If you connect Health Connect, Repsi reads your daily <strong>steps, distance and active calories</strong>. It never writes to Health Connect.
        </p>
        <p>
          If you also turn on <strong>Watch workouts</strong>, which is off until you choose it, Repsi reads the <strong>workouts</strong> your watch or
          other apps saved there: the type, start and end time, distance, steps and calories, including total calories burned. Each one is added to your
          activities. It doesn&apos;t read your heart rate or the route from Health Connect.
        </p>
        <p>
          We use all of this only to show your activity, goals and progress to you in the app.
        </p>
        <p>
          We don&apos;t sell Health Connect data, use it for advertising, or share it with data brokers, insurers or lenders. You can disconnect at any
          time in the app or in Health Connect, and the daily totals and workouts we saved are erased when you delete your account. You can also delete any single workout in Activity.
        </p>
      </LegalSection>

      <LegalSection title="How we use it">
        <p>To run the service: signing you in, checking you in, recording payments, sending the reminders your gym sets up, showing your progress, giving support, and preventing misuse. We don&apos;t sell personal data.</p>
      </LegalSection>

      <LegalSection id="shop" title="Shop offers">
        <p>
          The Shop shows products from other companies. These offers are advertising, and we may earn a commission when you buy. We choose which ones to
          show you first by using the <strong>fitness goal and favourite activities</strong> in your profile. We never use Health Connect data, body
          measurements, documents or messages for this.
        </p>
        <p>
          We don&apos;t tell the seller who you are or what your goal is. We count how often an offer is opened, without recording who opened it. Once you
          are on the seller&apos;s site, its own privacy policy applies.
        </p>
      </LegalSection>

      <LegalSection title="Who else handles it">
        <ul>
          <li><strong>Your gym:</strong> its owner and the staff they allow see your membership record and documents. Your trainer sees your training record and your messages with them. If one of you reports a conversation, the gym&apos;s owner and managers can read it. Your own fitness log is yours and isn&apos;t shown to a gym unless the app tells you it is shared.</li>
          <li><strong>Members of a gym:</strong> they see the UPI ID, QR code, phone number or bank details its owner adds for payments.</li>
          <li><strong>Message delivery:</strong> WhatsApp and email providers receive your number or address and the message.</li>
          <li><strong>Payments:</strong> Cashfree or Razorpay handle online payments. We never see or store card numbers or UPI PINs. When you pay a gym directly, the money goes straight to the gym.</li>
          <li><strong>Photos and hosting:</strong> our hosting and image storage providers keep data for us.</li>
          <li><strong>AI features:</strong> when you use the AI coach, a meal scan or a payment screenshot check, the text or photo needed for it is sent to Google Gemini or Groq, or to the AI company you choose if you connect your own key. This happens only for people aged 18 and over. We never send your birth month to them. AI can be wrong, so every AI answer in the app has a &quot;Report this answer&quot; button.</li>
          <li><strong>Maps:</strong> MapTiler or OpenStreetMap supply map images, and so receive the area of the map being viewed.</li>
          <li><strong>Food details and pictures:</strong> when you scan a barcode, our server looks the number up in Open Food Facts, without saying who asked. Pictures of dishes load straight from Wikimedia Commons, so Wikimedia sees your network address, as any website does.</li>
          <li><strong>Apps you share to:</strong> when you share a picture of a run, you choose the app it goes to, such as Instagram. The start and finish of the route are left off that picture, and you can leave out the whole route.</li>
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
        <p>Repsi isn&apos;t for children under 13. If you are under 18, use it with the permission of your parent or guardian. AI is only for people aged 18 and over: anyone younger gets Repsi&apos;s own standard suggestions, and nothing they write or photograph is sent to an AI company. A gym may keep a membership record for a younger member with that permission.</p>
      </LegalSection>

      <LegalSection title="Your choices and contact">
        <p>
          You can ask to see, correct or delete your data, or withdraw a consent you gave, by writing to{" "}
          <a href="mailto:contact@repsi.app">contact@repsi.app</a>. If we change this policy in a way that matters, we will say so here and in the app.
        </p>
        <p>
          On 29 December 2026 we explained more clearly how we handle documents, trainer messages, payment details owners add, Shop offers and reports
          about AI answers. On 31 December 2026 we added progress photos, workouts from a watch, importing from other apps, barcodes, food pictures and sharing
          a run.
        </p>
      </LegalSection>
    </LegalPage>
  );
}
