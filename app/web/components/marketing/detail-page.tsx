import Image from "next/image";
import Link from "next/link";
import { Check } from "lucide-react";

import { FinalCtaSection } from "@/components/marketing/final-cta-section";
import { FaqList } from "@/components/marketing/home-faq-section";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { cn } from "@/lib/utils";

// Same strings as in home-hero.tsx, which is a client file: server pages can't read constants from it.
const WRAP = "mx-auto max-w-[1200px] px-5 sm:px-6";
const H2 = "text-[clamp(2rem,3.6vw,2.875rem)]";
const BUTTON = "inline-flex h-14 items-center justify-center rounded-full px-7 text-[17px] font-bold transition-colors";

export const GYM_PHOTOS = {
  owner: { src: "/images/gym/kettlebells.webp", at: "50% 30%" },
  trainer: { src: "/images/gym/arm-curl.webp", at: "50% 25%" },
  member: { src: "/images/gym/dumbbell.webp", at: "50% 20%" },
  studio: { src: "/images/gym/studio-class.webp", at: "50% 58%" },
  yoga: { src: "/images/gym/yoga.webp", at: "50% 50%" },
} as const;

export type GymPhoto = keyof typeof GYM_PHOTOS;

export interface DetailSection {
  title: string;
  text: string;
  points?: string[];
  /** A picture of the real product, from public/images/product. */
  shot?: "checkin" | "members" | "payments" | "reports";
}

/** The shared layout for one feature, city, comparison or kind of business. */
export function DetailPage({ title, intro, photo, crumbs, sections = [], includes, children, faq = [] }: {
  title: string;
  intro: string;
  photo: GymPhoto;
  crumbs?: { label: string; href: string };
  sections?: DetailSection[];
  includes?: { title: string; items: string[] };
  /** Anything special to the page, between the sections and the questions. */
  children?: React.ReactNode;
  faq?: { question: string; answer: string }[];
}) {
  const p = GYM_PHOTOS[photo];
  const shown = sections.filter((s) => s.shot);
  const plain = sections.filter((s) => !s.shot);
  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)]">
      <MarketingNav />
      <main>
        <section className={`${WRAP} grid items-center gap-x-16 gap-y-10 pt-8 sm:pt-12 lg:grid-cols-[minmax(0,1.25fr)_minmax(0,1fr)]`}>
          <div>
            {crumbs && <Link href={crumbs.href} className="mb-4 inline-block font-semibold text-[var(--brand-text)] underline underline-offset-4">{crumbs.label}</Link>}
            <h1 className="text-[clamp(2.5rem,5.6vw,4.5rem)]">{title}</h1>
            <p className="mt-5 max-w-xl text-[19px] leading-normal">{intro}</p>
            <div className="mt-7 flex flex-wrap gap-3">
              <Link href="/signup" className={cn(BUTTON, "bg-[var(--accent)] text-[var(--accent-foreground)] hover:bg-[var(--accent-hover)]")}>Start free trial</Link>
              <Link href="/pricing" className={cn(BUTTON, "bg-[var(--teal-soft)] hover:bg-[var(--border)]")}>See prices</Link>
            </div>
          </div>
          <div className="relative h-[300px] overflow-hidden rounded-full bg-[var(--primary)] sm:h-[440px]">
            <Image src={p.src} alt="" fill priority sizes="(min-width: 1024px) 520px, 94vw" className="object-cover" style={{ objectPosition: p.at }} />
          </div>
        </section>

        {shown.map((s, i) => (
          <section key={s.title} className={`${WRAP} grid items-center gap-10 pt-24 sm:pt-32 lg:grid-cols-2 lg:gap-16`}>
            <div className={cn(i % 2 === 1 && "lg:order-2")}>
              <h2 className={H2}>{s.title}</h2>
              <p className="mt-4 text-lg">{s.text}</p>
              <Points items={s.points} />
            </div>
            <div className="overflow-hidden rounded-[28px] bg-[var(--primary)] pl-5 pt-5 sm:rounded-[40px] sm:pl-8 sm:pt-8">
              <Image src={`/images/product/${s.shot}.webp`} alt={`${s.title} in Repsi, with a demo gym's data`} width={1800} height={1125} sizes="(min-width: 1024px) 580px, 94vw" className="h-auto w-full rounded-tl-[18px]" />
            </div>
          </section>
        ))}

        {plain.length > 0 && (
          <section className={`${WRAP} grid gap-x-16 gap-y-12 pt-24 sm:pt-32 md:grid-cols-2`}>
            {plain.map((s) => (
              <div key={s.title}>
                <h2 className="text-[clamp(1.625rem,2.4vw,2rem)]">{s.title}</h2>
                <p className="mt-3 text-lg text-[var(--text-secondary)]">{s.text}</p>
                <Points items={s.points} />
              </div>
            ))}
          </section>
        )}

        {includes && (
          <section className={`${WRAP} pt-24 sm:pt-32`}>
            <div className="rounded-[36px] bg-[var(--teal-soft)] p-7 sm:rounded-[48px] sm:p-12">
              <h2 className={H2}>{includes.title}</h2>
              <Points items={includes.items} wide />
            </div>
          </section>
        )}

        {children}

        {faq.length > 0 && (
          <section className={`${WRAP} pt-24 sm:pt-32`}>
            <div className="mx-auto max-w-3xl">
              <h2 className={cn(H2, "mb-8")}>Common questions</h2>
              <FaqList items={faq.map((f) => ({ q: f.question, a: f.answer }))} />
            </div>
          </section>
        )}
        <div className="h-24 sm:h-32" />
        <FinalCtaSection />
      </main>
      <MarketingFooter />
    </div>
  );
}

function Points({ items, wide }: { items?: string[]; wide?: boolean }) {
  if (!items?.length) return null;
  return (
    <ul className={cn("mt-6 grid gap-3 text-[17px]", wide && "gap-x-12 sm:grid-cols-2")}>
      {items.map((p) => (
        <li key={p} className="flex gap-3">
          <Check className="mt-1 size-5 shrink-0 text-[var(--brand-text)]" strokeWidth={3} aria-hidden />
          {p}
        </li>
      ))}
    </ul>
  );
}
