"use client";

import Image from "next/image";
import Link from "next/link";

import { H2, WRAP } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

const PEOPLE = [
  { id: "owners", href: "/solutions/gyms", photo: "/images/gym/kettlebells.webp", at: "50% 30%", title: "Gym owners", text: "Members, money, staff and branches in one place." },
  { id: "solo", href: "/solutions/personal-trainers", photo: "/images/gym/arm-curl.webp", at: "50% 25%", title: "Trainers without a gym", text: "Clients, plans, video calls and fees in your own space." },
  { id: "members", href: "/user", photo: "/images/gym/dumbbell.webp", at: "50% 20%", title: "Members", text: "Check in, follow the plan, see every payment." },
  { id: "own", href: "/signup?mode=independent", photo: "/images/gym/yoga.webp", at: "50% 50%", title: "On your own", text: "Runs, workouts, steps and food. Free, no gym needed." },
] as const;

/** Who Repsi is for. */
export function AudienceSection() {
  const { t } = useTranslation();
  return (
    <section id="personal" className={`${WRAP} scroll-mt-20 pt-24 sm:pt-32`}>
      <h2 className={`${H2} max-w-[700px]`}>{t("home.people_title", "One app, whichever side of the bar you're on")}</h2>
      <ul className="mt-9 grid gap-x-6 gap-y-9 sm:grid-cols-2 lg:grid-cols-4">
        {PEOPLE.map((p) => (
          <li key={p.id}>
            <Link href={p.href} prefetch={p.id !== "own" && undefined} className="group block rounded-[28px]">
              <span className="relative block h-[300px] overflow-hidden rounded-full bg-[var(--teal-soft)]">
                <Image src={p.photo} alt="" fill sizes="(min-width: 1024px) 280px, (min-width: 640px) 50vw, 100vw" className="object-cover" style={{ objectPosition: p.at }} />
              </span>
              <h3 className="mt-5 text-2xl group-hover:underline group-hover:underline-offset-4">{t(`home.people_${p.id}`, p.title)}</h3>
              <p className="mt-1.5 text-[17px] text-[var(--text-secondary)]">{t(`home.people_${p.id}_text`, p.text)}</p>
            </Link>
          </li>
        ))}
      </ul>
    </section>
  );
}
