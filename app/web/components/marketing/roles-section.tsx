"use client";

import Image from "next/image";
import Link from "next/link";

import { H2, WRAP } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

const ROLES = [
  { id: "owner", href: "/owner", title: "Owners and staff", text: "Members, payments, classes and staff, from the desk or from home." },
  { id: "trainer", href: "/trainer", title: "Trainers", text: "Today's clients, their plans and what they did last time." },
  { id: "member", href: "/user", title: "Members", text: "Check in, book a class, follow every set and see each payment." },
  { id: "personal", href: "/signup?mode=independent", title: "Anyone training alone", text: "A workout log, runs, steps and food, without joining a gym." },
] as const;

/** Four real screens standing on the bottom edge of a black band. On a phone you swipe through them. */
export function RolesSection() {
  const { t } = useTranslation();
  return (
    <section aria-labelledby="roles-title" className="on-ink mt-20 overflow-hidden bg-[#0A0A0A] pt-16 text-white sm:mt-28 sm:pt-24">
      <div className={WRAP}>
        <h2 id="roles-title" className={`${H2} max-w-[760px]`}>{t("home.roles_title", "One app for owners, trainers and members")}</h2>
      </div>
      <ul className="mx-auto mt-10 flex max-w-[1200px] snap-x snap-mandatory scroll-px-5 gap-5 overflow-x-auto px-5 sm:scroll-px-6 sm:px-6 lg:grid lg:grid-cols-4 lg:gap-6">
        {ROLES.map((r) => (
          <li key={r.id} className="flex w-[74vw] max-w-[300px] shrink-0 snap-start flex-col justify-between lg:w-auto lg:max-w-none">
            <div>
              <h3 className="text-xl"><Link href={r.href} prefetch={r.id !== "personal" && undefined} className="underline-offset-4 hover:underline">{t(`home.role_${r.id}`, r.title)}</Link></h3>
              <p className="mt-1.5 text-[17px] text-[#C4C4C4]">{t(`home.role_${r.id}_text`, r.text)}</p>
            </div>
            <div className="relative mt-7 aspect-[390/600] overflow-hidden rounded-t-[22px] border-x-[6px] border-t-[6px] border-[#333333] bg-[#121212]">
              <Image src={`/images/product/phone-${r.id}.webp`} alt="" fill sizes="(min-width: 1024px) 270px, 74vw" className="object-cover object-top" />
            </div>
          </li>
        ))}
      </ul>
    </section>
  );
}
