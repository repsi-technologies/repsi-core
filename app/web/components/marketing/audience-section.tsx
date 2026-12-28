"use client";

import { useState } from "react";
import Image from "next/image";
import Link from "next/link";

import { H2, WRAP } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

const KINDS = [
  { id: "gyms", href: "/solutions/gyms", photo: "machine", at: "50% 30%", title: "Gyms", text: "Check-in at the door, plans, payments and staff, for one branch or many." },
  { id: "studios", href: "/solutions/studios", photo: "studio-class", at: "50% 50%", title: "Fitness studios", text: "Class timetables, bookings and waiting lists next to your members." },
  { id: "yoga", href: "/solutions/yoga", photo: "yoga", at: "50% 40%", title: "Yoga and Pilates", text: "Batches, class packs and reminders, with less desk work between sessions." },
  { id: "trainers", href: "/solutions/personal-trainers", photo: "two-dumbbells", at: "50% 20%", title: "Personal trainers", text: "Clients, sessions, plans and payments in your own space. No gym needed." },
  { id: "own", href: "/signup?mode=independent", photo: "wrist-wrap", at: "50% 20%", title: "Training on your own", text: "Workouts, runs, steps and food for yourself. Free." },
] as const;

/** One photo per kind of business. The one you point at opens up; on a phone they stack. */
export function AudienceSection() {
  const { t } = useTranslation();
  const [open, setOpen] = useState(0);
  return (
    <section id="personal" className={`${WRAP} scroll-mt-20 pt-20 sm:pt-28`}>
      <h2 className={`${H2} max-w-[760px]`}>{t("home.kinds_title", "Made for every kind of fitness business")}</h2>
      <ul className="mt-9 flex flex-col gap-2 lg:h-[520px] lg:flex-row">
        {KINDS.map((k, i) => (
          <li key={k.id} data-open={i === open} className="group/kind relative h-56 overflow-hidden rounded-xl bg-[#0A0A0A] transition-[flex-grow] duration-500 ease-[cubic-bezier(0.2,0.8,0.2,1)] lg:h-auto lg:w-0 lg:grow lg:data-[open=true]:grow-[3.2]">
            <Link href={k.href} prefetch={k.id !== "own" && undefined} onMouseEnter={() => setOpen(i)} onFocus={() => setOpen(i)}
              className="on-ink absolute inset-0 flex items-end text-white focus-visible:outline-3 focus-visible:-outline-offset-3 focus-visible:outline-[var(--accent)]">
              <Image src={`/images/gym/${k.photo}.webp`} alt="" fill sizes="(min-width: 1024px) 600px, 100vw" className="object-cover" style={{ objectPosition: k.at }} />
              <span aria-hidden className="absolute inset-0 bg-gradient-to-t from-black/90 via-black/35 to-black/10" />
              <span className="relative w-full p-5 lg:w-[400px] lg:shrink-0 lg:p-6">
                <h3 className="text-2xl lg:max-w-[116px] lg:text-xl lg:group-data-[open=true]/kind:max-w-none lg:group-data-[open=true]/kind:text-3xl lg:group-data-[open=false]/kind:[&:lang(ml)]:text-[15px] lg:group-data-[open=false]/kind:[&:lang(ta)]:text-[15px]">{t(`home.kind_${k.id}`, k.title)}</h3>
                <span className="mt-1.5 block text-[17px] text-[#E0E0E0] lg:hidden lg:group-data-[open=true]/kind:block">{t(`home.kind_${k.id}_text`, k.text)}</span>
              </span>
            </Link>
          </li>
        ))}
      </ul>
    </section>
  );
}
