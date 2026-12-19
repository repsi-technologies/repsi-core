import { Badge } from "@/components/ui/badge";
import type { ApiPaymentLabel } from "@/lib/api";
import { formatCurrency } from "@/lib/utils";

/** "Paid", "Due ₹500", "Expired". The API decides the status; nothing shows when the viewer may not see payments. */
export function PaymentBadge({ payment, className }: { payment?: ApiPaymentLabel | null; className?: string }) {
  if (!payment) return null;
  const due = payment.amount_due > 0;
  const [variant, text] = (
    {
      paid: ["active", "Paid"],
      due: [payment.overdue ? "expired" : "expiring", due ? `Due ${formatCurrency(payment.amount_due)}` : "Due"],
      expired: ["expired", due ? `Expired, due ${formatCurrency(payment.amount_due)}` : "Expired"],
      no_plan: ["default", "No plan"],
      exempt: ["frozen", "No fee"],
    } as const
  )[payment.status];
  return <Badge variant={variant} className={className}>{text}</Badge>;
}
