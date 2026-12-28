"use client";

import { useState, useEffect } from "react";
import Link from "next/link";
import {
  Copy,
  Check,
  TrendingUp,
  DollarSign,
  Users,
  Award,
  ExternalLink,
  ShieldCheck,
  Sparkles,
  Download,
  Clock,
  CheckCircle2,
  AlertCircle,
  HelpCircle,
  Share2
} from "lucide-react";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import {
  getStoredPartners,
  getStoredReferrals,
  PartnerAccount,
  ReferralRecord
} from "@/lib/content-growth-store";

export default function PartnerPortalPage() {
  const [partners, setPartners] = useState<PartnerAccount[]>([]);
  const [selectedPartnerId, setSelectedPartnerId] = useState<string>("");
  const [referrals, setReferrals] = useState<ReferralRecord[]>([]);
  const [copiedLink, setCopiedLink] = useState(false);
  const [copiedCode, setCopiedCode] = useState(false);
  const [copiedTemplate, setCopiedTemplate] = useState<string | null>(null);

  useEffect(() => {
    const list = getStoredPartners();
    setPartners(list);
    if (list.length > 0) {
      setSelectedPartnerId(list[0].id);
    }
    setReferrals(getStoredReferrals());
  }, []);

  const currentPartner = partners.find((p) => p.id === selectedPartnerId) || partners[0];

  const partnerReferrals = referrals.filter(
    (r) => r.partnerId === currentPartner?.id || r.partnerCode === currentPartner?.referralCode
  );

  const handleCopyLink = () => {
    if (!currentPartner) return;
    navigator.clipboard.writeText(currentPartner.referralUrl);
    setCopiedLink(true);
    setTimeout(() => setCopiedLink(false), 2000);
  };

  const handleCopyCode = () => {
    if (!currentPartner) return;
    navigator.clipboard.writeText(currentPartner.referralCode);
    setCopiedCode(true);
    setTimeout(() => setCopiedCode(false), 2000);
  };

  const handleCopyTemplateText = (id: string, text: string) => {
    navigator.clipboard.writeText(text);
    setCopiedTemplate(id);
    setTimeout(() => setCopiedTemplate(null), 2000);
  };

  const getStatusBadge = (status: ReferralRecord["status"]) => {
    switch (status) {
      case "paid":
        return <span className="px-2.5 py-0.5 rounded-lg bg-[var(--primary-soft)] text-[var(--primary-dark)] text-xs font-bold">Paid</span>;
      case "payable":
        return <span className="px-2.5 py-0.5 rounded-lg bg-blue-500/20 text-blue-300 text-xs font-bold">Payable</span>;
      case "confirmed":
        return <span className="px-2.5 py-0.5 rounded-lg bg-[var(--success-soft)] text-[var(--success-foreground)] text-xs font-bold">Confirmed</span>;
      case "pending":
        return <span className="px-2.5 py-0.5 rounded-lg bg-amber-500/20 text-amber-300 text-xs font-bold">Pending (Hold)</span>;
      case "cancelled":
        return <span className="px-2.5 py-0.5 rounded-lg bg-rose-500/20 text-rose-300 text-xs font-bold">Cancelled / Refunded</span>;
    }
  };

  if (!currentPartner) {
    return (
      <div className="min-h-screen bg-[var(--background)] text-[var(--text)] flex flex-col justify-between">
        <MarketingNav />
        <div className="text-center py-40">
          <p className="text-[var(--text-secondary)]">Loading Partner Dashboard...</p>
        </div>
        <MarketingFooter />
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] font-sans antialiased flex flex-col">
      <MarketingNav />

      {/* Top Bar Header */}
      <section className="pt-28 pb-8 px-4 sm:px-6 lg:px-8 border-b border-[var(--border)] bg-[var(--surface)]">
        <div className="max-w-7xl mx-auto flex flex-col md:flex-row md:items-center justify-between gap-4">
          <div className="space-y-1">
            <div className="flex items-center gap-2">
              <span className="px-2.5 py-0.5 rounded bg-[var(--primary-soft)] text-[var(--primary-dark)] text-xs font-bold uppercase">
                {currentPartner.tier}
              </span>
              <span className="text-xs text-[var(--text-secondary)]">Partner ID: {currentPartner.id}</span>
            </div>
            <h1 className="text-2xl sm:text-3xl font-bold text-[var(--text)] flex items-center gap-2">
              <span>Partner Dashboard:</span>
              <span className="text-[var(--primary-dark)]">{currentPartner.company}</span>
            </h1>
            <p className="text-xs text-[var(--text-secondary)]">
              Logged in as <span className="text-[var(--text)] font-medium">{currentPartner.name}</span> ({currentPartner.email})
            </p>
          </div>

          {/* Switch Demo Partner Selector */}
          <div className="flex items-center gap-3 bg-[var(--surface)] border border-[var(--border)] rounded-xl p-2">
            <span className="text-xs text-[var(--text-secondary)] pl-2">Switch Profile:</span>
            <select
              value={selectedPartnerId}
              onChange={(e) => setSelectedPartnerId(e.target.value)}
              className="bg-[var(--surface)] border border-[var(--border)] rounded-lg text-xs text-[var(--text)] px-3 py-1.5 focus:outline-none focus:ring-1 focus:ring-[var(--ring)]"
            >
              {partners.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.company} ({p.referralCode})
                </option>
              ))}
            </select>
          </div>
        </div>
      </section>

      {/* Main Dashboard Grid */}
      <main className="max-w-7xl mx-auto w-full px-4 sm:px-6 lg:px-8 py-8 space-y-8 flex-1">
        {/* Referral Link & Code Action Card */}
        <section className="p-6 sm:p-7 rounded-2xl border border-transparent bg-[var(--surface)] space-y-4">
          <div className="flex items-center justify-between flex-wrap gap-2">
            <div>
              <h2 className="text-lg font-bold text-[var(--text)] flex items-center gap-2">
                <Sparkles className="w-4 h-4 text-[var(--primary-dark)]" />
                <span>Your Unique Referral Attribution Assets</span>
              </h2>
              <p className="text-xs text-[var(--text-secondary)]">
                Share either your URL or custom coupon code with gym and studio owners. Commissions are locked on first purchase.
              </p>
            </div>
            <div className="text-xs font-bold text-[var(--primary-dark)] bg-[var(--primary-soft)] px-3 py-1 rounded-lg border border-transparent">
              Commission Rate: {currentPartner.commissionRate}%
            </div>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-12 gap-4 pt-2">
            {/* Referral URL Box */}
            <div className="md:col-span-8 bg-[var(--surface)] border border-[var(--border)] rounded-xl p-3.5 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
              <div className="space-y-0.5 truncate">
                <span className="text-xs font-bold text-[var(--text)]0">Referral Link</span>
                <div className="text-sm sm:text-sm font-mono text-[var(--primary-dark)] truncate">
                  {currentPartner.referralUrl}
                </div>
              </div>
              <button
                onClick={handleCopyLink}
                className="shrink-0 px-4 py-2 rounded-lg bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] text-xs font-bold transition-all flex items-center justify-center gap-1.5 cursor-pointer "
              >
                {copiedLink ? <Check className="w-3.5 h-3.5" /> : <Copy className="w-3.5 h-3.5" />}
                <span>{copiedLink ? "Copied Link!" : "Copy Link"}</span>
              </button>
            </div>

            {/* Referral Code Box */}
            <div className="md:col-span-4 bg-[var(--surface)] border border-[var(--border)] rounded-xl p-3.5 flex items-center justify-between gap-3">
              <div className="space-y-0.5">
                <span className="text-xs font-bold text-[var(--text)]0">Promo Code</span>
                <div className="text-sm font-bold text-[var(--text)]">
                  {currentPartner.referralCode}
                </div>
              </div>
              <button
                onClick={handleCopyCode}
                className="px-3.5 py-2 rounded-lg bg-[var(--teal-soft)] hover:bg-[var(--teal-soft)] text-[var(--text)] text-xs font-semibold transition-all flex items-center gap-1.5 cursor-pointer border border-[var(--border)]"
              >
                {copiedCode ? <Check className="w-3.5 h-3.5 text-[var(--primary-dark)]" /> : <Copy className="w-3.5 h-3.5" />}
                <span>{copiedCode ? "Copied!" : "Copy Code"}</span>
              </button>
            </div>
          </div>
        </section>

        {/* 4 Metric Summary Cards */}
        <section className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <div className="p-5 rounded-2xl border border-[var(--border)] bg-[var(--surface)] space-y-2">
            <span className="text-xs font-medium text-[var(--text-secondary)]">Total Referrals / Clicks</span>
            <div className="flex items-baseline justify-between">
              <div className="text-2xl sm:text-3xl font-bold text-[var(--text)] font-mono">{currentPartner.signups}</div>
              <span className="text-xs text-[var(--text)]0">{currentPartner.clicks} clicks</span>
            </div>
            <div className="text-xs text-[var(--text-secondary)] flex items-center gap-1">
              <span>Conversion Rate:</span>
              <span className="text-[var(--primary-dark)] font-bold">
                {currentPartner.clicks > 0
                  ? ((currentPartner.signups / currentPartner.clicks) * 100).toFixed(1) + "%"
                  : "0%"}
              </span>
            </div>
          </div>

          <div className="p-5 rounded-2xl border border-[var(--border)] bg-[var(--surface)] space-y-2">
            <span className="text-xs font-medium text-[var(--text-secondary)]">Paid Gym Conversions</span>
            <div className="text-2xl sm:text-3xl font-bold text-[var(--text)] font-mono">
              {currentPartner.paidCustomers}
            </div>
            <div className="text-xs text-[var(--text-secondary)] flex items-center gap-1">
              <span>Gross Revenue:</span>
              <span className="text-[var(--text)] font-semibold">₹{currentPartner.revenueGenerated.toLocaleString()}</span>
            </div>
          </div>

          <div className="p-5 rounded-2xl border border-amber-500/30 bg-amber-950/20 space-y-2">
            <span className="text-xs font-medium text-amber-300">Pending Commission</span>
            <div className="text-2xl sm:text-3xl font-bold text-amber-400 font-mono">
              ₹{currentPartner.pendingCommission.toLocaleString()}
            </div>
            <div className="text-xs text-amber-300/70">In 14-day clearance hold</div>
          </div>

          <div className="p-5 rounded-2xl border border-transparent bg-[var(--primary-soft)] space-y-2">
            <span className="text-xs font-medium text-[var(--primary-dark)]">Paid Commissions</span>
            <div className="text-2xl sm:text-3xl font-bold text-[var(--primary-dark)] font-mono">
              ₹{currentPartner.paidCommission.toLocaleString()}
            </div>
            <div className="text-xs text-[var(--primary-dark)]/70">
              Payout Method: {currentPartner.payoutUpiOrBank || "UPI (Primary)"}
            </div>
          </div>
        </section>

        {/* Recent Referrals Log Table */}
        <section className="rounded-2xl border border-[var(--border)] bg-[var(--surface)] overflow-hidden space-y-4">
          <div className="p-5 border-b border-[var(--border)] flex items-center justify-between flex-wrap gap-2">
            <div>
              <h3 className="text-base font-bold text-[var(--text)] flex items-center gap-2">
                <Users className="w-4 h-4 text-[var(--primary-dark)]" />
                <span>Recent Gym Referrals & Commission Ledger</span>
              </h3>
              <p className="text-xs text-[var(--text-secondary)]">
                Track status transitions: Pending → Confirmed → Payable → Paid
              </p>
            </div>
            <span className="text-xs text-[var(--text-secondary)] bg-[var(--teal-soft)] px-2.5 py-1 rounded-md font-mono">
              {partnerReferrals.length} Total Orders
            </span>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="bg-[var(--surface)] text-[var(--text-secondary)] border-b border-[var(--border)] font-semibold text-xs">
                <tr>
                  <th className="p-3.5 pl-5">Gym / Customer</th>
                  <th className="p-3.5">Plan Tier</th>
                  <th className="p-3.5">Order Value</th>
                  <th className="p-3.5">Your Commission</th>
                  <th className="p-3.5">Purchase Date</th>
                  <th className="p-3.5 pr-5">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[var(--border)] text-[var(--text)]">
                {partnerReferrals.length === 0 ? (
                  <tr>
                    <td colSpan={6} className="p-8 text-center text-[var(--text)]0">
                      No referrals logged yet for this partner code. Share your link to start earning!
                    </td>
                  </tr>
                ) : (
                  partnerReferrals.map((ref) => (
                    <tr key={ref.id} className="hover:bg-[var(--teal-soft)] transition-colors">
                      <td className="p-3.5 pl-5 font-semibold text-[var(--text)]">
                        <div>{ref.gymName}</div>
                        <div className="text-xs text-[var(--text)]0 font-mono">{ref.customerEmail}</div>
                      </td>
                      <td className="p-3.5">
                        <span className="px-2 py-0.5 rounded bg-[var(--teal-soft)] text-[var(--text-secondary)] font-semibold text-xs">
                          {ref.planName}
                        </span>
                      </td>
                      <td className="p-3.5 font-mono text-[var(--text-secondary)]">
                        ₹{ref.planAmount.toLocaleString()}
                      </td>
                      <td className="p-3.5 font-mono font-bold text-[var(--primary-dark)]">
                        ₹{ref.commissionAmount.toFixed(2)}
                      </td>
                      <td className="p-3.5 text-[var(--text-secondary)] font-mono text-xs">
                        {ref.purchaseDate}
                      </td>
                      <td className="p-3.5 pr-5">
                        {getStatusBadge(ref.status)}
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </section>

        {/* Marketing Materials & Copy-Paste Scripts */}
        <section className="space-y-4">
          <div className="border-b border-[var(--border)] pb-2">
            <h3 className="text-base font-bold text-[var(--text)] flex items-center gap-2">
              <Share2 className="w-4 h-4 text-[var(--primary-dark)]" />
              <span>Partner Marketing Kit & Ready-to-Use Scripts</span>
            </h3>
            <p className="text-xs text-[var(--text-secondary)]">
              Copy and paste pre-tested messages to send to gym and studio owners over WhatsApp or email.
            </p>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            {/* Script 1: WhatsApp Intro */}
            <div className="p-5 rounded-2xl border border-[var(--border)] bg-[var(--surface)] space-y-3">
              <div className="flex items-center justify-between">
                <span className="text-xs font-bold text-[var(--primary-dark)]">WhatsApp Script (For Gym Owners)</span>
                <button
                  onClick={() =>
                    handleCopyTemplateText(
                      "script1",
                      `Hey! If you're looking to automate your gym's QR attendance, UPI payments, and WhatsApp renewal reminders, check out Repsi (https://repsi.app/?ref=${currentPartner.referralCode}). You can use code ${currentPartner.referralCode} for exclusive onboarding perks.`
                    )
                  }
                  className="px-2.5 py-1 rounded bg-[var(--teal-soft)] hover:bg-[var(--teal-soft)] text-xs font-semibold text-[var(--text-secondary)] flex items-center gap-1 cursor-pointer"
                >
                  {copiedTemplate === "script1" ? <Check className="w-3 h-3 text-[var(--primary-dark)]" /> : <Copy className="w-3 h-3" />}
                  <span>{copiedTemplate === "script1" ? "Copied!" : "Copy Script"}</span>
                </button>
              </div>
              <p className="text-xs text-[var(--text-secondary)] font-mono bg-[var(--surface)] p-3 rounded-lg leading-relaxed">
                "Hey! If you're looking to automate your gym's QR attendance, UPI payments, and WhatsApp renewal reminders, check out Repsi (https://repsi.app/?ref={currentPartner.referralCode}). You can use code {currentPartner.referralCode} for exclusive onboarding perks."
              </p>
            </div>

            {/* Script 2: Pitch for Multi-branch / New Gym setups */}
            <div className="p-5 rounded-2xl border border-[var(--border)] bg-[var(--surface)] space-y-3">
              <div className="flex items-center justify-between">
                <span className="text-xs font-bold text-[var(--primary-dark)]">Gym Setup & Equipment Dealers Pitch</span>
                <button
                  onClick={() =>
                    handleCopyTemplateText(
                      "script2",
                      `Hi team, as you finalize your fitness club setup, we recommend Repsi as your management software (repsi.app/?ref=${currentPartner.referralCode}). It handles multi-branch attendance, member billing, and trainer apps out of the box.`
                    )
                  }
                  className="px-2.5 py-1 rounded bg-[var(--teal-soft)] hover:bg-[var(--teal-soft)] text-xs font-semibold text-[var(--text-secondary)] flex items-center gap-1 cursor-pointer"
                >
                  {copiedTemplate === "script2" ? <Check className="w-3 h-3 text-[var(--success)]" /> : <Copy className="w-3 h-3" />}
                  <span>{copiedTemplate === "script2" ? "Copied!" : "Copy Script"}</span>
                </button>
              </div>
              <p className="text-xs text-[var(--text-secondary)] font-mono bg-[var(--surface)] p-3 rounded-lg leading-relaxed">
                "Hi team, as you finalize your fitness club setup, we recommend Repsi as your management software (repsi.app/?ref={currentPartner.referralCode}). It handles multi-branch attendance, member billing, and trainer apps out of the box."
              </p>
            </div>
          </div>
        </section>
      </main>

      <MarketingFooter />
    </div>
  );
}
