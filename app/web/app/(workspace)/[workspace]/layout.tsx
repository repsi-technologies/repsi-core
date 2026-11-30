import type { Metadata } from "next";
import { AppShell } from "@/components/layout/app-shell";
import { AuthGuard } from "@/components/layout/auth-guard";

export const metadata: Metadata = {
  title: {
    default: "Workspace",
    template: "%s | Repsi",
  },
  robots: { index: false, follow: false },
};

export default async function WorkspaceLayout({
  children,
  params,
}: {
  children: React.ReactNode;
  params: Promise<{ workspace: string }>;
}) {
  await params;
  return (
    <AuthGuard>
      <AppShell>{children}</AppShell>
    </AuthGuard>
  );
}
