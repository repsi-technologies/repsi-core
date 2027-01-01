import { redirect } from "next/navigation";

/** The old dashboard. Home replaced it; old links and bookmarks still arrive here. */
export default function OldDashboardPage() {
  redirect("/superadmin/overview");
}
