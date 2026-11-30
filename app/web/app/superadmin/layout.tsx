import type { Metadata } from "next";
import { SuperAdminShell } from "./superadmin-shell";

export const metadata: Metadata = {
  title: {
    default: "SuperAdmin",
    template: "%s | SuperAdmin · Repsi",
  },
  robots: { index: false, follow: false },
};

export default function SuperAdminLayout({ children }: { children: React.ReactNode }) {
  return <SuperAdminShell>{children}</SuperAdminShell>;
}
