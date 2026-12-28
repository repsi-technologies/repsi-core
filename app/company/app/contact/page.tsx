import type { Metadata } from "next";
import { EMAIL, REPSI, mailto } from "@/lib/site";

export const metadata: Metadata = {
  title: "Contact",
  description: `Write to Repsi Technologies at ${EMAIL}.`,
  alternates: { canonical: "/contact" },
};

const REASONS = [
  { title: "I run a gym or studio, or train clients", text: "Tell us how many members or clients you have and what takes up your day.", label: "Email about Repsi", subject: "Repsi for my gym" },
  { title: "I want to work with you", text: "Hardware makers, resellers and people who’d like a job: say what you do and where you are.", label: "Email about working together", subject: "Working with Repsi Technologies" },
  { title: "Something else", text: "Press, questions, or a product we haven’t thought of.", label: "Email a question", subject: "A question for Repsi Technologies" },
];

export default function Contact() {
  return (
    <>
      <section className="wrap hero small">
        <h1>Write to us</h1>
        <p>
          Everything comes to <a href={`mailto:${EMAIL}`}>{EMAIL}</a>. Pick the closest reason and your email opens with the
          subject filled in.
        </p>
      </section>
      <div className="wrap reasons">
        {REASONS.map((r) => (
          <section key={r.title}>
            <div>
              <h2>{r.title}</h2>
              <p>{r.text}</p>
            </div>
            <a className="button" href={mailto(r.subject)}>{r.label}</a>
          </section>
        ))}
        <p className="note">Already using Repsi? Help and guides are on <a href={`${REPSI}/contact`}>repsi.app</a>.</p>
      </div>
    </>
  );
}
