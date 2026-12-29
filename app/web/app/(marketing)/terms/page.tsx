import React from "react";
import Link from "next/link";
import { ArrowLeft } from "lucide-react";

export const metadata = {
  title: "Terms of Service | Repsi",
  description: "Terms and conditions of using the Repsi fitness management platform.",
};

export default function TermsOfServicePage() {
  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] pt-24 pb-20">
      <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
        <Link
          href="/"
          className="inline-flex items-center gap-2 text-xs font-semibold text-[var(--text-muted)] hover:text-[var(--brand-text)] mb-8 transition-colors"
        >
          <ArrowLeft className="w-4 h-4" />
          <span>Back to Home</span>
        </Link>

        <div className="bg-[var(--surface)] rounded-3xl border border-[var(--border)] p-8 sm:p-12 space-y-8">
          <div className="border-b border-[var(--border)] pb-6">
            <h1 className="font-heading font-bold text-3xl sm:text-4xl text-[var(--text)]">
              Terms of Service & Cancellation Policy
            </h1>
            <p className="text-xs text-[var(--text-secondary)] mt-2">
              Effective 29 December 2026. Repsi is made by Repsi Technologies.
            </p>
          </div>

          <div className="space-y-6 text-sm text-[var(--text-secondary)] leading-relaxed">
            <section className="space-y-2">
              <h2 className="font-heading font-bold text-lg text-[var(--text)]">
                1. Acceptance of Terms
              </h2>
              <p>
                By signing up for an account or using the Repsi fitness workspace, you agree to these Terms of Service. If you are entering into this agreement on behalf of a business, gym, or fitness studio, you represent that you have the authority to bind such entity.
              </p>
            </section>

            <section className="space-y-2">
              <h2 className="font-heading font-bold text-lg text-[var(--text)]">
                2. Free trial
              </h2>
              <p>
                New businesses get 14 days free, with every feature and no card. If you don&apos;t choose a plan when the trial ends, your account becomes read-only. Your data is kept, and check-ins, member payments and exports still work.
              </p>
            </section>

            <section className="space-y-2">
              <h2 className="font-heading font-bold text-lg text-[var(--text)]">
                3. Plans, prices and setup
              </h2>
              <p>
                The plans and prices are on the <Link href="/pricing" className="text-[var(--brand-text)] font-semibold underline">pricing page</Link>. You pay for a month or a year in advance. We never charge you automatically: we remind you before your plan ends, and you choose whether to pay again.
              </p>
              <p>
                The Basic plan has a one-time setup fee (₹499 in India), added to your first payment only. For it we set up your account and bring in your member list. On Growth and Pro, setup is free.
              </p>
            </section>

            <section id="refunds" className="space-y-2">
              <h2 className="font-heading font-bold text-lg text-[var(--text)]">
                4. Cancellation and refunds
              </h2>
              <p>
                You can stop at any time and there is no cancellation fee. Your plan keeps working until the end of the time you have paid for.
              </p>
              <p>
                If you pay for a year, you can ask for a refund of the plan price within 7 days of paying. Monthly payments are not refunded. The setup fee is not refunded once we have done the setup.
              </p>
              <p>
                To ask for a refund, write to <a href="mailto:contact@repsi.app" className="text-[var(--brand-text)] font-semibold underline">contact@repsi.app</a> with your business name and invoice number. The money goes back to the way you paid.
              </p>
            </section>

            <section className="space-y-2">
              <h2 className="font-heading font-bold text-lg text-[var(--text)]">
                5. Availability & Support
              </h2>
              <p>
                We strive for 99.9% platform uptime for all cloud gate controllers and database sync. Official customer support is available via WhatsApp and email at{" "}
                <a href="mailto:contact@repsi.app" className="text-[var(--brand-text)] font-semibold underline">
                  contact@repsi.app
                </a>.
              </p>
            </section>
          </div>
        </div>
      </div>
    </div>
  );
}
