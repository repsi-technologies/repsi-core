import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { MarketingNav } from "@/components/marketing/marketing-nav";

/** Plain reading layout shared by the privacy policy and account deletion pages. */
export function LegalPage({ title, updated, intro, children }: {
  title: string;
  updated?: string;
  intro: React.ReactNode;
  children: React.ReactNode;
}) {
  return (
    <>
      <MarketingNav />
      <main className="bg-[var(--surface)] pb-20 pt-28 text-[var(--text)]">
        <article className="mx-auto max-w-[70ch] px-4 sm:px-6">
          <h1 className="font-heading text-4xl font-bold sm:text-5xl">{title}</h1>
          {updated && <p className="mt-2 text-sm text-[var(--text-secondary)]">Last updated: {updated}</p>}
          <p className="mt-6 text-lg leading-relaxed">{intro}</p>
          <div className="mt-10 space-y-10">{children}</div>
        </article>
      </main>
      <MarketingFooter />
    </>
  );
}

export function LegalSection({ id, title, children }: { id?: string; title: string; children: React.ReactNode }) {
  return (
    <section
      id={id}
      className="scroll-mt-28 space-y-3 leading-relaxed text-[var(--text-secondary)] [&_a]:font-semibold [&_a]:text-[var(--link)] [&_a]:underline [&_li]:pl-1 [&_ol]:list-decimal [&_ol]:space-y-2 [&_ol]:pl-5 [&_strong]:text-[var(--text)] [&_ul]:list-disc [&_ul]:space-y-2 [&_ul]:pl-5"
    >
      <h2 className="font-heading text-2xl font-bold text-[var(--text)]">{title}</h2>
      {children}
    </section>
  );
}
