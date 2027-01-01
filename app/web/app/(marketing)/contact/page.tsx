"use client";

import { useState } from "react";
import Link from "next/link";

import { CTA, CTA_QUIET, WRAP } from "@/components/marketing/home-hero";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { countPress } from "@/components/marketing/site-counter";
import { useTranslation } from "@/lib/i18n";

const FIELD = "mt-1.5 w-full rounded-lg border border-[var(--border-strong)] bg-[var(--background)] px-4 py-3 text-base outline-none focus:border-[var(--ring)] focus:ring-2 focus:ring-[var(--ring)]";
const SIZES = ["Under 50 members", "50 to 150 members", "150 to 500 members", "More than 500 members", "I'm a trainer without a gym"];

/**
 * Nothing is sent from this page: the buttons open the visitor's own WhatsApp or email with the message
 * written, and they press send there. So we never say "we got it" when we have not.
 */
export default function ContactPage() {
  const { t } = useTranslation();
  const [name, setName] = useState("");
  const [gym, setGym] = useState("");
  const [size, setSize] = useState(SIZES[0]);
  const [message, setMessage] = useState("");
  const text = [`Hi Repsi, I'm ${name.trim() || "…"}${gym.trim() ? ` from ${gym.trim()}` : ""}.`, size + ".", message.trim()].filter(Boolean).join("\n");
  const send = (e: React.FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    const byEmail = ((e.nativeEvent as SubmitEvent).submitter as HTMLButtonElement | null)?.value === "email";
    countPress("contact"); // a form, so the link counter doesn't see it
    if (byEmail) window.location.href = `mailto:contact@repsi.app?subject=${encodeURIComponent("Question about Repsi")}&body=${encodeURIComponent(text)}`;
    else window.open(`https://wa.me/918667783321?text=${encodeURIComponent(text)}`, "_blank", "noopener");
  };

  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)]">
      <MarketingNav />
      <main className={`${WRAP} grid gap-12 pb-24 pt-10 sm:pt-16 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.2fr)] lg:gap-20`}>
        <div>
          <h1 className="text-[clamp(2.75rem,6vw,4.5rem)]">{t("marketing_contact.hero_title", "Let's talk about your fitness business.")}</h1>
          <p className="mt-5 max-w-md text-lg">{t("marketing_contact.hero_subtitle", "Want a demo, help moving your members, or a price for many branches? Write to us.")}</p>
          <dl className="mt-10 grid gap-5">
            <div><dt className="text-[var(--text-secondary)]">WhatsApp or phone</dt><dd className="font-display text-2xl"><a href="https://wa.me/918667783321" target="_blank" rel="noreferrer" className="hover:underline">+91 86677 83321</a></dd></div>
            <div><dt className="text-[var(--text-secondary)]">Email</dt><dd className="font-display text-2xl"><a href="mailto:contact@repsi.app" className="hover:underline">contact@repsi.app</a></dd></div>
            <div><dt className="text-[var(--text-secondary)]">When we answer</dt><dd>Monday to Saturday, 6 am to 10 pm</dd></div>
            <div><dt className="text-[var(--text-secondary)]">Where we are</dt><dd>Gandhimanagar, Peelamedu, Coimbatore</dd></div>
          </dl>
        </div>
        <form onSubmit={send} className="rounded-xl bg-[var(--surface)] p-6 sm:p-9">
          <h2 className="text-3xl">Write to us</h2>
          <div className="mt-6 grid gap-5">
            <label className="font-semibold">Your name<input required autoComplete="name" value={name} onChange={(e) => setName(e.target.value)} className={FIELD} /></label>
            <label className="font-semibold">Gym or studio name<input autoComplete="organization" value={gym} onChange={(e) => setGym(e.target.value)} className={FIELD} /></label>
            <label className="font-semibold">How big are you?
              <select value={size} onChange={(e) => setSize(e.target.value)} className={FIELD}>{SIZES.map((s) => <option key={s}>{s}</option>)}</select>
            </label>
            <label className="font-semibold">What do you need?<textarea rows={4} value={message} onChange={(e) => setMessage(e.target.value)} className={FIELD} /></label>
          </div>
          <div className="mt-7 flex flex-wrap gap-3">
            <button type="submit" value="whatsapp" className={CTA}>Send on WhatsApp</button>
            <button type="submit" value="email" className={CTA_QUIET}>Send by email</button>
          </div>
          <p className="mt-4 text-[15px] text-[var(--text-secondary)]">
            This opens your WhatsApp or email with the message written. No need to wait for us: <Link href="/signup" className="font-semibold text-[var(--brand-text)] underline underline-offset-4">start a free trial</Link> now.
          </p>
        </form>
      </main>
      <MarketingFooter />
    </div>
  );
}
