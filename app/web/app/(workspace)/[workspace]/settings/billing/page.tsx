"use client";

import Link from "next/link";
import { useParams } from "next/navigation";
import { ChevronLeft } from "lucide-react";

import { BillingOverview } from "@/components/pay/billing-overview";

export default function SubscriptionBillingPage() {
  const { workspace } = useParams<{ workspace: string }>();
  return (
    <div className="mx-auto max-w-6xl p-4 md:p-8">
      <Link href={`/${workspace}/settings`} className="inline-flex items-center gap-1 text-sm text-[var(--text-secondary)] hover:text-[var(--text)]">
        <ChevronLeft className="size-4" aria-hidden /> Settings
      </Link>
      <h1 className="mt-2 text-3xl font-bold text-[var(--text)]">Plan and billing</h1>
      <p className="mt-1 text-sm text-[var(--text-secondary)]">What your gym pays REPSI. Fees from your members are under Payments.</p>
      <BillingOverview />
    </div>
  );
}
