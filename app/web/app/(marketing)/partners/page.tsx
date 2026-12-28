"use client";

import { useState } from "react";
import Link from "next/link";
import {
  Users,
  CheckCircle2,
  TrendingUp,
  ArrowRight,
  Sparkles,
  ShieldCheck,
  Building,
  Dumbbell,
  HelpCircle,
  ChevronRight,
  Layers,
} from "lucide-react";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { FadeIn } from "@/components/ui/fade-in";
import { getStoredPartners, saveStoredPartners, PartnerAccount } from "@/lib/content-growth-store";

const PARTNER_CATEGORIES = [
  {
    title: "Gym Consultants",
    desc: "You help entrepreneurs set up and optimize gym operations. Bundle Repsi into your advisory packages.",
    icon: Building,
  },
  {
    title: "Fitness Equipment Dealers",
    desc: "You supply machines and free weights to new gyms. Pair hardware deliveries with software licenses.",
    icon: Dumbbell,
  },
  {
    title: "Personal Trainers & Coaches",
    desc: "You interact with gym owners daily. Introduce them to automated billing and client workout apps.",
    icon: Users,
  },
  {
    title: "Gym Setup Companies",
    desc: "You design gym interiors and turnkey facilities. Offer Repsi as their day-one management OS.",
    icon: Layers,
  },
  {
    title: "Fitness Influencers & Creators",
    desc: "You inspire gym owners and fitness communities. Monetize your industry reach transparently.",
    icon: Sparkles,
  },
  {
    title: "Digital Marketing Agencies",
    desc: "You run social ads and lead generation for gyms. Connect Repsi's CRM to show direct ROI.",
    icon: TrendingUp,
  },
];

const FAQS = [
  {
    q: "How does the Repsi Partner Program work?",
    a: "Once approved, you receive both a unique partner promo code and a dedicated referral link (repsi.app/?ref=YOURCODE). When a gym owner signs up through your link or uses your code at checkout, all their subscription payments earn you up to 25% recurring commission.",
  },
  {
    q: "How and when are commissions paid out?",
    a: "Commissions transition from Pending to Confirmed following our 14-day refund window, then become Payable. Payouts are transferred directly to your bank account or UPI ID monthly with a minimum payout threshold of ₹1,000.",
  },
  {
    q: "Can I refer multi-branch gym chains?",
    a: "Yes! Multi-branch gym chains on Pro or Business tiers generate significant subscription volume, allowing you to earn recurring payouts across every location they activate.",
  },
  {
    q: "What marketing materials do you provide?",
    a: "Partners receive a full marketing kit inside their Partner Dashboard, including co-branded pitch decks, feature breakdown PDFs, demo video links, and pre-written WhatsApp templates.",
  },
];

export default function PartnersPage() {
  const [openModal, setOpenModal] = useState(false);
  const [name, setName] = useState("");
  const [company, setCompany] = useState("");
  const [email, setEmail] = useState("");
  const [phone, setPhone] = useState("");
  const [partnerType, setPartnerType] = useState<any>("Gym Consultant");
  const [preferredCode, setPreferredCode] = useState("");
  const [submitted, setSubmitted] = useState(false);
  const [loading, setLoading] = useState(false);

  const handleApply = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name || !email || !phone) return;

    setLoading(true);
    setTimeout(() => {
      const generatedCode = (preferredCode || name.slice(0, 4) + "50").toUpperCase().replace(/[^A-Z0-9]/g, "");
      const newPartner: PartnerAccount = {
        id: `partner-${Date.now()}`,
        name,
        company: company || `${name} Enterprises`,
        email,
        phone,
        partnerType,
        referralCode: generatedCode,
        referralUrl: `https://repsi.app/?ref=${generatedCode}`,
        status: "pending",
        tier: "Standard Partner",
        commissionRate: 20,
        clicks: 0,
        signups: 0,
        paidCustomers: 0,
        revenueGenerated: 0,
        commissionEarned: 0,
        pendingCommission: 0,
        paidCommission: 0,
        joinedAt: new Date().toISOString().split("T")[0],
      };

      const existing = getStoredPartners();
      saveStoredPartners([newPartner, ...existing]);

      setLoading(false);
      setSubmitted(true);
    }, 600);
  };

  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] font-sans antialiased flex flex-col">
      <MarketingNav />

      {/* Hero Section */}
      <section className="relative pt-32 pb-20 px-4 sm:px-6 lg:px-8 overflow-hidden border-b border-[var(--border)]">

        <div className="max-w-4xl mx-auto text-center space-y-6">
          <FadeIn>

            <h1 className="text-4xl sm:text-5xl lg:text-6xl font-bold text-[var(--text)] leading-tight">
              Partner with Repsi. <br className="hidden sm:inline" />
              <span>
                Earn 20% Recurring Commission
              </span>
            </h1>

            <p className="text-base sm:text-lg text-[var(--text-secondary)] max-w-2xl mx-auto">
              Help gyms, studios, and fitness facilities upgrade to a modern operating system. Earn predictable, monthly commissions for every business you introduce.
            </p>

            <div className="pt-4 flex flex-wrap items-center justify-center gap-4">
              <button
                onClick={() => setOpenModal(true)}
                className="px-6 py-3 rounded-xl bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] font-bold text-sm transition-all flex items-center gap-2 cursor-pointer"
              >
                <span>Apply as a Partner</span>
                <ArrowRight className="w-4 h-4" />
              </button>

              <Link
                href="/partners/portal"
                className="px-6 py-3 rounded-xl bg-[var(--surface)] border border-[var(--border)] hover:bg-[var(--teal-soft)] text-[var(--text)] font-semibold text-sm transition-all flex items-center gap-2"
              >
                <span>Partner Portal Demo</span>
                <ChevronRight className="w-4 h-4 text-[var(--primary-dark)]" />
              </Link>
            </div>
          </FadeIn>
        </div>
      </section>

      {/* 5-Step How It Works */}
      <section className="py-20 px-4 sm:px-6 lg:px-8 max-w-6xl mx-auto w-full space-y-12">
        <div className="text-center space-y-2">
          <h2 className="text-2xl sm:text-3xl font-bold text-[var(--text)]">How the Partner Program Works</h2>
          <p className="text-sm sm:text-sm text-[var(--text-secondary)]">
            A seamless, transparent attribution and payout engine built for growth leaders.
          </p>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-4">
          {[
            { step: "01", title: "Apply Online", desc: "Submit your basic profile and partner type in under 2 minutes." },
            { step: "02", title: "Get Approved", desc: "Admin reviews & activates your partner dashboard within 24h." },
            { step: "03", title: "Share Link / Code", desc: "Give gyms your dual attribution link (repsi.app/?ref=CODE) or promo code." },
            { step: "04", title: "Gyms Subscribe", desc: "Gyms onboard and choose a Starter, Pro, or Business plan." },
            { step: "05", title: "Earn Payouts", desc: "Receive automated monthly commissions directly into your UPI or bank." },
          ].map((item, i) => (
            <div
              key={i}
              className="p-5 rounded-2xl border border-[var(--border)] bg-[var(--surface)] relative overflow-hidden space-y-2 flex flex-col justify-between"
            >
              <div>
                <span className="text-2xl font-bold text-[var(--primary-dark)]/40 font-mono block mb-1">
                  {item.step}
                </span>
                <h3 className="text-sm font-bold text-[var(--text)]">{item.title}</h3>
                <p className="text-xs text-[var(--text-secondary)] mt-1 leading-relaxed">{item.desc}</p>
              </div>
              <div className="w-full h-1 rounded-full bg-[var(--primary-soft)] mt-3" />
            </div>
          ))}
        </div>
      </section>

      {/* Commission Structure Cards */}
      <section className="py-16 px-4 sm:px-6 lg:px-8 max-w-6xl mx-auto w-full space-y-10 border-t border-[var(--border)]">
        <div className="text-center space-y-2">
          <span className="text-xs font-bold text-[var(--primary-dark)]">
            Revenue Share Structure
          </span>
          <h2 className="text-2xl sm:text-3xl font-bold text-[var(--text)]">
            Generous, Uncapped Commission Tiers
          </h2>
          <p className="text-sm sm:text-sm text-[var(--text-secondary)] max-w-xl mx-auto">
            You earn on every gym you bring. There is no upper limit.
          </p>
        </div>

        <div className="mx-auto max-w-2xl border border-[var(--border)] p-7 text-center">
          <p className="font-display text-6xl font-bold text-[var(--text)]">20%</p>
          <p className="mt-3 text-[var(--text-secondary)]">of what the gym pays REPSI, whichever extras it picks.</p>
          <p className="mt-4 border-t border-[var(--border)] pt-4 text-sm text-[var(--text-secondary)]">
            For example, a gym on Basic with CRM pays ₹3,876 a year, so you earn ₹775.
          </p>
        </div>
      </section>

      {/* Who Can Become a Partner */}
      <section className="py-16 px-4 sm:px-6 lg:px-8 max-w-6xl mx-auto w-full space-y-10">
        <div className="text-center space-y-2">
          <h2 className="text-2xl sm:text-3xl font-bold text-[var(--text)]">Who is this Program For?</h2>
          <p className="text-sm sm:text-sm text-[var(--text-secondary)]">
            If you already have relationships with gym owners, Repsi turns your network into recurring income.
          </p>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          {PARTNER_CATEGORIES.map((cat, i) => {
            const Icon = cat.icon;
            return (
              <div
                key={i}
                className="p-6 rounded-2xl border border-[var(--border)] bg-[var(--surface)] hover:bg-[var(--teal-soft)] transition-all space-y-3"
              >
                <div className="w-10 h-10 rounded-xl bg-[var(--primary-soft)] border border-transparent flex items-center justify-center text-[var(--primary-dark)]">
                  <Icon className="w-5 h-5" />
                </div>
                <h3 className="text-base font-bold text-[var(--text)]">{cat.title}</h3>
                <p className="text-xs text-[var(--text-secondary)] leading-relaxed">{cat.desc}</p>
              </div>
            );
          })}
        </div>
      </section>

      {/* Dual Attribution Explainer */}
      <section className="py-16 px-4 sm:px-6 lg:px-8 max-w-6xl mx-auto w-full">
        <div className="p-8 sm:p-10 rounded-3xl border border-[var(--border)] bg-[var(--surface)] grid grid-cols-1 lg:grid-cols-12 gap-8 items-center">
          <div className="lg:col-span-7 space-y-4">
            <span className="px-3 py-1 rounded-lg bg-[var(--primary-soft)] text-[var(--primary-dark)] text-xs font-bold">
              Zero Lost Referrals
            </span>
            <h2 className="text-2xl sm:text-3xl font-bold text-[var(--text)]">
              Dual Attribution: Both a Link & a Custom Promo Code
            </h2>
            <p className="text-sm sm:text-sm text-[var(--text-secondary)] leading-relaxed">
              We provide you with a unique referral URL (<code className="text-[var(--primary-dark)] bg-[var(--surface)] px-1.5 py-0.5 rounded">repsi.app/?ref=YOURCODE</code>) with 30-day cookie persistence. If a client switches devices or visits later, your custom promo code ensures you still get 100% of the commission upon checkout.
            </p>
            <div className="flex items-center gap-3 pt-2 text-xs text-[var(--primary-dark)] font-semibold">
              <ShieldCheck className="w-4 h-4" />
              <span>Immutable first-touch attribution locks to your account.</span>
            </div>
          </div>

          <div className="lg:col-span-5 bg-[var(--surface)] border border-[var(--border)] rounded-2xl p-6 font-mono text-xs space-y-4 ">
            <div className="text-[var(--text)]0 text-xs pb-2 border-b border-[var(--border)] flex items-center justify-between">
              <span>ATTRIBUTION ENGINE</span>
              <span className="text-[var(--primary-dark)]">ACTIVE</span>
            </div>
            <div className="space-y-1">
              <span className="text-[var(--text)]0 text-xs">REFERRAL LINK</span>
              <div className="p-2.5 rounded-lg bg-[var(--surface)] text-[var(--primary-dark)] text-xs truncate">
                https://repsi.app/?ref=FITNESS50
              </div>
            </div>
            <div className="space-y-1">
              <span className="text-[var(--text)]0 text-xs">FALLBACK PROMO CODE</span>
              <div className="p-2.5 rounded-lg bg-[var(--surface)] text-[var(--text)] text-xs font-bold">
                FITNESS50
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* FAQs */}
      <section className="py-16 px-4 sm:px-6 lg:px-8 max-w-4xl mx-auto w-full space-y-8">
        <div className="text-center space-y-2">
          <h2 className="text-2xl sm:text-3xl font-bold text-[var(--text)]">Frequently Asked Questions</h2>
          <p className="text-sm sm:text-sm text-[var(--text-secondary)]">Everything you need to know about the Repsi Partner Program.</p>
        </div>

        <div className="space-y-4">
          {FAQS.map((faq, i) => (
            <div key={i} className="p-5 rounded-2xl border border-[var(--border)] bg-[var(--surface)] space-y-2">
              <h3 className="text-sm font-bold text-[var(--text)] flex items-center gap-2">
                <HelpCircle className="w-4 h-4 text-[var(--primary-dark)] shrink-0" />
                <span>{faq.q}</span>
              </h3>
              <p className="text-xs text-[var(--text-secondary)] leading-relaxed pl-6">{faq.a}</p>
            </div>
          ))}
        </div>
      </section>

      {/* CTA Final */}
      <section className="py-16 px-4 sm:px-6 lg:px-8 max-w-5xl mx-auto w-full text-center space-y-6">
        <div className="p-10 rounded-3xl border border-transparent bg-[var(--surface)] space-y-4">
          <h2 className="text-3xl sm:text-4xl font-bold text-[var(--text)]">
            Ready to become a Repsi Partner?
          </h2>
          <p className="text-sm sm:text-sm text-[var(--text-secondary)] max-w-xl mx-auto">
            Join consultants and fitness professionals across India earning reliable monthly commissions.
          </p>
          <div className="pt-2 flex justify-center gap-4">
            <button
              onClick={() => setOpenModal(true)}
              className="px-6 py-3 rounded-xl bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] font-bold text-sm transition-all flex items-center gap-2 cursor-pointer"
            >
              <span>Apply Now</span>
              <ArrowRight className="w-4 h-4" />
            </button>
          </div>
        </div>
      </section>

      {/* Application Modal */}
      {openModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 ">
          <div className="bg-[var(--surface)] border border-[var(--border)] rounded-2xl max-w-lg w-full p-6 sm:p-8 space-y-5 relative">
            <div className="flex items-center justify-between border-b border-[var(--border)] pb-3">
              <h3 className="text-lg font-bold text-[var(--text)]">Apply for Partner Program</h3>
              <button
                onClick={() => {
                  setOpenModal(false);
                  setSubmitted(false);
                }}
                className="text-[var(--text)]0 hover:text-[var(--text-secondary)] text-sm font-bold"
              >
                ✕
              </button>
            </div>

            {submitted ? (
              <div className="text-center py-6 space-y-3">
                <div className="w-12 h-12 rounded-full bg-[var(--primary-soft)] text-[var(--primary-dark)] flex items-center justify-center mx-auto">
                  <CheckCircle2 className="w-6 h-6" />
                </div>
                <h4 className="text-lg font-bold text-[var(--text)]">Application Received!</h4>
                <p className="text-xs text-[var(--text-secondary)]">
                  Thanks for applying, {name}! Our team will review your partner profile and email your activated referral link and partner portal access within 24 hours.
                </p>
                <div className="pt-3">
                  <Link
                    href="/partners/portal"
                    className="inline-block px-4 py-2 rounded-lg bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] text-xs font-bold"
                  >
                    Preview Partner Portal Dashboard
                  </Link>
                </div>
              </div>
            ) : (
              <form onSubmit={handleApply} className="space-y-4">
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div className="space-y-1">
                    <label className="text-xs font-semibold text-[var(--text-secondary)]">Your Full Name *</label>
                    <input
                      type="text"
                      required
                      value={name}
                      onChange={(e) => setName(e.target.value)}
                      placeholder="Vikram Malhotra"
                      className="w-full h-9 px-3 bg-[var(--surface)] border border-[var(--border)] rounded-lg text-xs text-[var(--text)] placeholder:text-[var(--text-secondary)] focus:outline-none focus:ring-1 focus:ring-[var(--ring)]"
                    />
                  </div>
                  <div className="space-y-1">
                    <label className="text-xs font-semibold text-[var(--text-secondary)]">Company / Brand Name</label>
                    <input
                      type="text"
                      value={company}
                      onChange={(e) => setCompany(e.target.value)}
                      placeholder="ABC Fitness Consulting"
                      className="w-full h-9 px-3 bg-[var(--surface)] border border-[var(--border)] rounded-lg text-xs text-[var(--text)] placeholder:text-[var(--text-secondary)] focus:outline-none focus:ring-1 focus:ring-[var(--ring)]"
                    />
                  </div>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div className="space-y-1">
                    <label className="text-xs font-semibold text-[var(--text-secondary)]">Email Address *</label>
                    <input
                      type="email"
                      required
                      value={email}
                      onChange={(e) => setEmail(e.target.value)}
                      placeholder="vikram@example.com"
                      className="w-full h-9 px-3 bg-[var(--surface)] border border-[var(--border)] rounded-lg text-xs text-[var(--text)] placeholder:text-[var(--text-secondary)] focus:outline-none focus:ring-1 focus:ring-[var(--ring)]"
                    />
                  </div>
                  <div className="space-y-1">
                    <label className="text-xs font-semibold text-[var(--text-secondary)]">Phone / WhatsApp *</label>
                    <input
                      type="tel"
                      required
                      value={phone}
                      onChange={(e) => setPhone(e.target.value)}
                      placeholder="+91 98450 12345"
                      className="w-full h-9 px-3 bg-[var(--surface)] border border-[var(--border)] rounded-lg text-xs text-[var(--text)] placeholder:text-[var(--text-secondary)] focus:outline-none focus:ring-1 focus:ring-[var(--ring)]"
                    />
                  </div>
                </div>

                <div className="space-y-1">
                  <label className="text-xs font-semibold text-[var(--text-secondary)]">Primary Partner Category</label>
                  <select
                    value={partnerType}
                    onChange={(e) => setPartnerType(e.target.value as any)}
                    className="w-full h-9 px-3 bg-[var(--surface)] border border-[var(--border)] rounded-lg text-xs text-[var(--text)] focus:outline-none focus:ring-1 focus:ring-[var(--ring)]"
                  >
                    <option value="Gym Consultant">Gym Consultant</option>
                    <option value="Fitness Equipment Dealer">Fitness Equipment Dealer</option>
                    <option value="Personal Trainer">Personal Trainer</option>
                    <option value="Gym Setup Company">Gym Setup Company</option>
                    <option value="Fitness Influencer">Fitness Influencer</option>
                    <option value="Digital Agency">Digital Agency</option>
                    <option value="Community / Association">Community / Association</option>
                  </select>
                </div>

                <div className="space-y-1">
                  <label className="text-xs font-semibold text-[var(--text-secondary)]">Preferred Referral Code (Optional)</label>
                  <input
                    type="text"
                    value={preferredCode}
                    onChange={(e) => setPreferredCode(e.target.value.toUpperCase())}
                    placeholder="e.g. ABC50 or FITPRO"
                    className="w-full h-9 px-3 bg-[var(--surface)] border border-[var(--border)] rounded-lg text-xs text-[var(--text)] placeholder:text-[var(--text-secondary)] focus:outline-none focus:ring-1 focus:ring-[var(--ring)]"
                  />
                  <p className="text-xs text-[var(--text)]0">Your referral link will be: repsi.app/?ref={preferredCode || "CODE"}</p>
                </div>

                <div className="pt-2">
                  <button
                    type="submit"
                    disabled={loading}
                    className="w-full h-10 rounded-lg bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] font-bold text-xs transition-all flex items-center justify-center gap-2 cursor-pointer"
                  >
                    {loading ? "Submitting Application..." : "Submit Partner Application"}
                  </button>
                </div>
              </form>
            )}
          </div>
        </div>
      )}

      <MarketingFooter />
    </div>
  );
}
