import { IndependentAuthGuard } from "@/features/independent/independent-auth-guard";
import { IndependentShell } from "@/features/independent/independent-shell";

export default function IndependentLayout({ children }: { children: React.ReactNode }) {
  return (
    <IndependentAuthGuard>
      <IndependentShell>{children}</IndependentShell>
    </IndependentAuthGuard>
  );
}
