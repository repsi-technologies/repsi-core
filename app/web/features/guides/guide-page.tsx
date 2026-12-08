import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { GUIDES, type GuideRole } from "@/lib/guides-data";
import { RoleGuide } from "./role-guide";

/** Shared shell for /owner, /trainer and /user. */
export function GuidePage({ role }: { role: GuideRole }) {
  return (
    <div className="flex min-h-screen flex-col bg-[var(--background)] font-sans text-[var(--text)] antialiased">
      <div className="contents print:hidden">
        <MarketingNav />
      </div>
      <div className="flex-1">
        <RoleGuide guide={GUIDES[role]} />
      </div>
      <div className="contents print:hidden">
        <MarketingFooter />
      </div>
    </div>
  );
}
