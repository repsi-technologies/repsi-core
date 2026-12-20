"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useParams } from "next/navigation";

import { FLEX_CATALOG } from "@/lib/flex-plan";
import { isDesktopApp, saasBillingApi } from "@/lib/saas-billing";

// Tools with nothing to read until they are switched on.
const CLOSED = ["broadcasts", "ai_insights"];

/**
 * Shown above a tool the gym hasn't added to its plan. The API blocks changes there but still lets people read,
 * so the page stays visible. Renders nothing while billing is off, or for people who can't see billing.
 */
export function ExtraNotice({ code }: { code: string }) {
  const { workspace } = useParams<{ workspace: string }>();
  const [missing, setMissing] = useState(false);
  const extra = FLEX_CATALOG.addons.find((a) => a.code === code);

  useEffect(() => {
    let gone = false;
    void (async () => {
      try {
        if (!(await saasBillingApi.config()).enabled) return;
        const sub = await saasBillingApi.subscription();
        const feature = FLEX_CATALOG.addons.find((a) => a.code === code)?.features[0];
        if (!gone && feature) setMissing(!sub.features[feature]);
      } catch {
        // Staff can't read billing. If they try a change, the API explains why it was refused.
      }
    })();
    return () => { gone = true; };
  }, [code]);

  if (!missing || !extra) return null;
  return (
    <div role="status" className="mb-6 flex flex-wrap items-center justify-between gap-4 border border-[var(--border)] border-l-4 border-l-[var(--accent)] bg-[var(--surface)] p-4">
      <p className="text-sm text-[var(--text)]">
        <strong>{extra.name} isn&apos;t in your plan.</strong> {CLOSED.includes(code) ? "Add it to start using it." : "You can see what's already here, but not add or change anything."}
      </p>
      <Link
        href={isDesktopApp() ? `/${workspace}/settings/billing` : `/pay/subscribe?add=${code}`}
        className="inline-flex h-10 items-center bg-[var(--primary)] px-4 text-sm font-semibold text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)]"
      >
        Add it to your plan
      </Link>
    </div>
  );
}
