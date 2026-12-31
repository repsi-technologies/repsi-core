import type { Metadata } from "next";
import { LegalPage, LegalSection } from "@/components/marketing/legal-page";

export const metadata: Metadata = {
  title: "Delete your Repsi account",
  description: "How to delete your Repsi account and what happens to your data.",
  alternates: { canonical: "/delete-account" },
};

export default function DeleteAccountPage() {
  return (
    <LegalPage
      title="Delete your Repsi account"
      intro="You can delete your account yourself at any time, in the Repsi app or in a browser. It takes effect straight away and can't be undone."
    >
      <LegalSection title="Delete it yourself">
        <ol>
          <li>Open the Repsi app, or sign in at <a href="https://my.repsi.app">my.repsi.app</a> in any browser. You don&apos;t need the app installed.</li>
          <li>Open <strong>Settings</strong>, then choose <strong>Delete account</strong>.</li>
          <li>Type DELETE to confirm. If you sign in with a password, enter it too.</li>
        </ol>
      </LegalSection>
      <LegalSection title="Can't sign in?">
        <p>
          Email <a href="mailto:contact@repsi.app?subject=Delete%20my%20REPSI%20account">contact@repsi.app</a> from the address on your account,
          or include the mobile number you sign in with. We&apos;ll check that the account is yours before deleting it.
        </p>
      </LegalSection>
      <LegalSection title="What is deleted">
        <ul>
          <li>Your name, email address, mobile number, profile photo and ways of signing in.</li>
          <li>Your personal fitness data: activities and routes, steps, workouts, food and water logs, measurements, goals and progress photos.</li>
          <li>Requests to join a gym, your own AI key if you added one, and any AI answers you reported.</li>
        </ul>
      </LegalSection>
      <LegalSection title="What stays">
        <ul>
          <li>
            Records your gym keeps about your membership, such as your name on its member list, payments, receipts and attendance. They belong to the gym
            and are no longer linked to your account. Ask the gym to remove them.
          </li>
          <li>Copies in our database backups, until those backups expire.</li>
        </ul>
      </LegalSection>
      <LegalSection title="If you own a gym">
        <p>
          Close the gym first, or hand it over to someone else, so your staff and members don&apos;t lose access without warning. You can do this in
          the web dashboard under Settings. Then delete your account as above.
        </p>
      </LegalSection>
    </LegalPage>
  );
}
