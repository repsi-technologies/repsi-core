import Link from "next/link";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";

export function BlogMessage({ title, text, action }: { title: string; text: string; action: { label: string; href: string } }) {
  return (
    <div className="flex min-h-screen flex-col bg-[var(--background)] font-sans text-[var(--text)] antialiased">
      <MarketingNav />
      <main className="flex-1 px-4 pb-24 pt-24 text-center">
        <h1 className="text-3xl font-bold">{title}</h1>
        <p className="mt-2 text-[var(--text-secondary)]">{text}</p>
        <Link href={action.href} className="mt-6 inline-flex min-h-11 items-center rounded-lg bg-[var(--primary)] px-5 text-sm font-bold text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)]">{action.label}</Link>
      </main>
      <MarketingFooter />
    </div>
  );
}
