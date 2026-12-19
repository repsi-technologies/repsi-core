"use client";

import { useState, useEffect } from "react";
import { CreditCard, Plus, ArrowUpRight, Search, CheckCircle2, Download, Banknote, Smartphone, DollarSign, ShieldCheck, QrCode } from "lucide-react";
import { PaymentSettingsTab } from "../settings/payment-settings-tab";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { repsiApi, ApiPayment, ApiMember } from "@/lib/api";
import { financeApi } from "@/lib/operations-api";
import { PaymentVerificationQueue } from "./payment-verification-queue";
import { useTranslation, richText } from "@/lib/i18n";

const inr = (n: number) => `₹${n.toLocaleString("en-IN")}`;

export function PaymentsClient() {
  const { t } = useTranslation();
  const [payments, setPayments] = useState<ApiPayment[]>([]);
  const [members, setMembers] = useState<ApiMember[]>([]);
  const [modalOpen, setModalOpen] = useState(false);
  const [search, setSearch] = useState("");

  // Form State
  const [selectedMemberId, setSelectedMemberId] = useState("");
  const [amount, setAmount] = useState("");
  const [method, setMethod] = useState<"upi" | "card" | "cash">("upi");
  const [isProcessing, setIsProcessing] = useState(false);
  const [paymentError, setPaymentError] = useState("");

  const [viewTab, setViewTab] = useState<"ledger" | "verification" | "settings">("ledger");
  // Deep links from the dashboard: ?tab=verification | settings
  useEffect(() => {
    const tab = new URLSearchParams(window.location.search).get("tab");
    if (tab === "verification" || tab === "settings") setViewTab(tab);
  }, []);
  const [pendingCount, setPendingCount] = useState(0);
  const [dues, setDues] = useState<Awaited<ReturnType<typeof financeApi.dues>> | null>(null);
  const [summary, setSummary] = useState<Awaited<ReturnType<typeof financeApi.summary>> | null>(null);
  const loadDues = () => {
    financeApi.dues().then(setDues).catch(() => setDues(null));
    financeApi.summary().then(setSummary).catch(() => setSummary(null));
  };

  useEffect(() => {
    repsiApi.getPayments().then(setPayments);
    repsiApi.getMembers().then(setMembers);
    loadDues();

    const updatePending = () => {
      repsiApi.getPaymentSubmissions("pending_review")
        .then((subs) => setPendingCount(subs.length))
        .catch(() => {});
    };
    updatePending();

    const handleUpdate = () => {
      repsiApi.getPayments().then(setPayments);
      loadDues();
      updatePending();
    };
    window.addEventListener("repsi_storage_update", handleUpdate);
    return () => window.removeEventListener("repsi_storage_update", handleUpdate);
  }, []);

  const owedBy = (memberId: string) =>
    Math.round((dues?.items ?? []).filter((d) => d.member_id === memberId).reduce((sum, d) => sum + d.balance, 0) * 100) / 100;

  const pickMember = (memberId: string) => {
    setSelectedMemberId(memberId);
    setAmount(owedBy(memberId) ? String(owedBy(memberId)) : "");
  };

  const overdueMembers = new Set((dues?.items ?? []).filter((d) => d.days_overdue > 0).map((d) => d.member_id)).size;

  const handleRecordPayment = async (e: React.FormEvent) => {
    e.preventDefault();
    setPaymentError("");
    const mem = members.find((m) => m.id === selectedMemberId);
    const numericAmount = parseFloat(amount);
    if (!mem || !(numericAmount > 0)) {
      setPaymentError("Choose a member and enter the amount you received.");
      return;
    }
    setIsProcessing(true);
    try {
      await repsiApi.recordPayment({ memberId: mem.id, memberName: mem.name, amount: numericAmount, method });
      setModalOpen(false);
      setPayments(await repsiApi.getPayments());
      loadDues();
    } catch (err) {
      setPaymentError(err instanceof Error ? err.message : "Could not record the payment.");
    } finally {
      setIsProcessing(false);
    }
  };

  const filteredPayments = payments.filter(
    (p) => p.memberName.toLowerCase().includes(search.toLowerCase())
  );

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold text-[var(--text)] tracking-tight">{t("nav.payments")}</h1>
          <p className="text-sm text-[var(--text-muted)] mt-1">
            Record what members pay, see what they owe and check payment proofs.
          </p>
        </div>
        <Button size="sm" onClick={() => { setPaymentError(""); pickMember(""); setModalOpen(true); }}>
          {richText(t("payments.plusrecord_collect_payment"), { plus: <Plus className="h-4 w-4 mr-1" /> })}</Button>
      </div>

      {/* Navigation Sub-Tabs */}
      <div className="flex items-center gap-2 border-b border-[var(--border)] pb-2">
        <button
          onClick={() => setViewTab("ledger")}
          className={`flex items-center gap-2 px-3.5 py-2 rounded-lg text-xs font-semibold transition-all ${
            viewTab === "ledger"
              ? "bg-[var(--surface-hover)] text-[var(--text)] border border-[var(--border)] shadow-xs"
              : "text-[var(--text-muted)] hover:text-[var(--text)]"
          }`}
        >
          <CreditCard className="w-3.5 h-3.5" />
          <span>Payments</span>
        </button>

        <button
          onClick={() => setViewTab("verification")}
          className={`flex items-center gap-2 px-3.5 py-2 rounded-lg text-xs font-semibold transition-all ${
            viewTab === "verification"
              ? "bg-[var(--surface-hover)] text-[var(--text)] border border-[var(--border)] shadow-xs"
              : "text-[var(--text-muted)] hover:text-[var(--text)]"
          }`}
        >
          <ShieldCheck className="w-3.5 h-3.5 text-[var(--info-foreground)]" />
          <span>{t("payments.manual_receipt_verification_queue")}</span>
          {pendingCount > 0 && (
            <span className="px-1.5 py-0.2 rounded-lg text-[10px] font-bold bg-[var(--info)] text-[var(--text-inverse)]">
              {pendingCount}
            </span>
          )}
        </button>

        <button
          onClick={() => setViewTab("settings")}
          className={`flex items-center gap-2 px-3.5 py-2 rounded-lg text-xs font-semibold transition-all ${
            viewTab === "settings"
              ? "bg-[var(--surface-hover)] text-[var(--text)] border border-[var(--border)] shadow-xs"
              : "text-[var(--text-muted)] hover:text-[var(--text)]"
          }`}
        >
          <QrCode className="w-3.5 h-3.5 text-emerald-500" />
          <span>QR, UPI & Bank Setup</span>
        </button>
      </div>

      {viewTab === "verification" ? (
        <PaymentVerificationQueue />
      ) : viewTab === "settings" ? (
        <div className="space-y-4">
          <div className="rounded-xl bg-emerald-500/10 border border-emerald-500/20 p-4 text-xs text-emerald-800 dark:text-emerald-200 flex items-center justify-between">
            <div className="flex items-center gap-2.5">
              <QrCode className="w-5 h-5 flex-shrink-0 text-emerald-600 dark:text-emerald-400" />
              <span>
                <strong>Owner Payment Methods:</strong> Upload your Gym QR code, configure your business UPI ID, and enter your bank transfer details. Members will see these instructions in their payment portal to transfer funds and submit payment receipts.
              </span>
            </div>
          </div>
          <PaymentSettingsTab />
        </div>
      ) : (
        <>
          {/* Metrics Row */}
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
            {[
              { label: "Collected this month", value: summary ? inr(summary.monthly_revenue) : "—", note: summary ? new Date().toLocaleDateString("en-IN", { month: "long", year: "numeric" }) : "Not available" },
              { label: t("pay.pendingDues"), value: dues ? inr(dues.total) : "—", note: dues ? `${overdueMembers} ${overdueMembers === 1 ? "member" : "members"} overdue` : "Not available", alert: overdueMembers > 0 },
              { label: "Proofs waiting for you", value: String(pendingCount), note: pendingCount ? "Open the review queue to approve them" : "Nothing to review" },
            ].map((m) => (
              <div key={m.label} className="border border-[var(--border)] bg-[var(--surface)] p-5">
                <span className="text-sm text-[var(--text-secondary)]">{m.label}</span>
                <p className="font-display mt-1 text-4xl tabular-nums text-[var(--text)]">{m.value}</p>
                <span className={`text-xs ${m.alert ? "font-semibold text-[var(--error-foreground)]" : "text-[var(--text-muted)]"}`}>{m.note}</span>
              </div>
            ))}
          </div>

      {/* Record / Collect Payment Modal */}
      {modalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60 p-4 backdrop-blur-sm">
          <form onSubmit={handleRecordPayment} className="w-full max-w-md rounded-2xl border border-[var(--border)] bg-[var(--surface)] p-6 space-y-4 shadow-2xl">
            <div className="flex items-center justify-between">
              <h3 className="font-bold text-lg text-[var(--text)]">{t("payments.record_collect_payment")}</h3>
              <button type="button" onClick={() => setModalOpen(false)} aria-label="Close modal" className="text-xs text-[var(--text-muted)] hover:text-[var(--text)]">
                ✕
              </button>
            </div>

            {paymentError && (
              <div className="p-3 rounded-xl border border-rose-500/20 bg-rose-500/10 text-xs font-semibold text-rose-600">
                {paymentError}
              </div>
            )}

            <div className="space-y-1.5">
              <label htmlFor="pay-member" className="text-xs font-semibold text-[var(--text-secondary)]">{t("payments.select_member")}</label>
              <select
                value={selectedMemberId}
                required
                id="pay-member"
                onChange={(e) => pickMember(e.target.value)}
                className="w-full px-3.5 py-2.5 rounded-xl border border-[var(--border)] bg-[var(--background)] text-sm text-[var(--text)] focus:outline-none focus:border-[var(--ring)]"
              >
                <option value="" disabled>Choose a member</option>
                {members.map((m) => (
                  <option key={m.id} value={m.id}>
                    {m.name} ({m.phone}){owedBy(m.id) ? ` · owes ${inr(owedBy(m.id))}` : ""}
                  </option>
                ))}
              </select>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1.5">
                <label htmlFor="pay-amount" className="text-xs font-semibold text-[var(--text-secondary)]">{t("payments.amount")}</label>
                <input
                  id="pay-amount"
                  type="number"
                  min="1"
                  step="0.01"
                  required
                  value={amount}
                  onChange={(e) => setAmount(e.target.value)}
                  className="w-full px-3.5 py-2 rounded-xl border border-[var(--border)] bg-[var(--background)] text-sm font-semibold focus:outline-none focus:border-[var(--ring)]"
                />
              </div>

              <div className="space-y-1.5">
                <label htmlFor="pay-method" className="text-xs font-semibold text-[var(--text-secondary)]">{t("payments.payment_method")}</label>
                <select
                  id="pay-method"
                  value={method}
                  onChange={(e) => setMethod(e.target.value as typeof method)}
                  className="w-full px-3.5 py-2 rounded-xl border border-[var(--border)] bg-[var(--background)] text-sm font-semibold text-[var(--primary-dark)] focus:outline-none focus:border-[var(--ring)]"
                >
                  <option value="upi">{t("payments.direct_upi_transfer")}</option>
                  <option value="card">{t("payments.credit_debit_card")}</option>
                  <option value="cash">{t("payments.cash_register")}</option>
                </select>
              </div>
            </div>

            <div className="pt-2 flex justify-end gap-2">
              <Button type="button" variant="outline" size="sm" onClick={() => setModalOpen(false)}>
                {t("common.cancel")}
              </Button>
              <Button type="submit" size="sm" disabled={isProcessing}>
                {isProcessing ? t("common.saving", "Saving…") : t("payments.confirm_save")}
              </Button>
            </div>
          </form>
        </div>
      )}

      {/* Transactions Table */}
      <div className="rounded-lg border border-[var(--border)] bg-[var(--surface)] p-6 space-y-4">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
          <h2 className="text-base font-bold text-[var(--text)]">{t("payments.recent_transactions")}</h2>
          <div className="relative">
            <input
              type="text"
              placeholder="Search by member"
              aria-label="Search payments by member"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              className="pl-8 pr-3 py-1.5 rounded-lg border border-[var(--border)] bg-[var(--background)] text-xs text-[var(--text)] focus:outline-none w-52"
            />
            <Search className="w-3.5 h-3.5 text-[var(--text-muted)] absolute left-2.5 top-2" />
          </div>
        </div>

        <div className="overflow-x-auto rounded-xl border border-[var(--border)]">
          <table className="w-full text-left border-collapse text-xs">
            <thead>
              <tr className="border-b border-[var(--border)] bg-[var(--surface-hover)] text-[var(--text-muted)] font-semibold uppercase tracking-wider">
                <th className="p-3.5">{t("pay.member")}</th>
                <th className="p-3.5">{t("common.amount")}</th>
                <th className="p-3.5">{t("pay.method")}</th>
                <th className="p-3.5">{t("common.date")}</th>
                <th className="p-3.5">{t("common.status")}</th>
                <th className="p-3.5 text-right">{t("pay.receipt")}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[var(--border)]">
              {filteredPayments.length === 0 && (
                <tr><td colSpan={6} className="p-8 text-center text-sm text-[var(--text-muted)]">{search ? "No payments match your search." : "No payments yet. Record the first one above."}</td></tr>
              )}
              {filteredPayments.map((p) => (
                <tr key={p.id} className="hover:bg-[var(--surface-hover)]/50 transition-colors">
                  <td className="p-3.5 font-bold text-[var(--text)]">{p.memberName}</td>
                  <td className="p-3.5 font-mono font-bold text-[var(--primary-dark)]">
                    ₹{p.amount.toLocaleString("en-IN")}
                  </td>
                  <td className="p-3.5 capitalize">
                    <span className="inline-flex items-center gap-1 text-[var(--text-secondary)]">
                      {p.method === "upi" ? <Smartphone className="w-3 h-3 text-[var(--primary-dark)]" /> : <CreditCard className="w-3 h-3 text-[var(--info-foreground)]" />}
                      {p.method.toUpperCase()}
                    </span>
                  </td>
                  <td className="p-3.5 text-[var(--text-muted)]">{p.date}</td>
                  <td className="p-3.5">
                    {p.status === "success" ? (
                      <span className="inline-flex items-center gap-1 bg-[var(--success-soft)] px-2 py-0.5 text-xs font-semibold text-[var(--success-foreground)]"><CheckCircle2 className="h-3 w-3" aria-hidden />Paid</span>
                    ) : (
                      <span className="inline-flex bg-[var(--surface-secondary)] px-2 py-0.5 text-xs font-semibold capitalize text-[var(--text-secondary)]">{p.status}</span>
                    )}
                  </td>
                  <td className="p-3.5 text-right">
                    <button
                      type="button"
                      aria-label={`Download receipt for ${p.memberName}`}
                      onClick={() => financeApi.downloadReceipt(p.id, (p as any).receipt_number).catch(() => {})}
                      className="text-[var(--text-muted)] hover:text-[var(--text)] p-1"
                    >
                      <Download className="w-3.5 h-3.5" aria-hidden />
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
        </>
      )}
    </div>
  );
}
