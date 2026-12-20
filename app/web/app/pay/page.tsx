"use client";

import { Suspense } from "react";
import { useSearchParams } from "next/navigation";

import { BillingOverview } from "@/components/pay/billing-overview";
import { PayLoading } from "@/components/pay/pay-ui";

function PayOverview() {
  const params = useSearchParams();
  return (
    <>
      <h1 className="mt-4 text-3xl font-semibold">Plan and billing</h1>
      <BillingOverview handoffToken={params.get("t")} />
    </>
  );
}

export default function PayPage() {
  return (
    <Suspense fallback={<PayLoading />}>
      <PayOverview />
    </Suspense>
  );
}
