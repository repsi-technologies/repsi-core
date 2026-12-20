"use client";

import Image from "next/image";

import { Reveal } from "@/components/ui/reveal";
import { useTranslation } from "@/lib/i18n";

const AUDIENCES = [
  { id: "gyms", photo: "/images/gym/kettlebells.webp", at: "object-[50%_30%]", title: "Gyms", text: "Check-in at the door, renewals before they lapse, and dues you can see." },
  { id: "studios", photo: "/images/gym/studio-class.webp", at: "object-[38%_50%]", title: "Yoga and fitness studios", text: "Class timings, bookings and waiting lists your members manage on their phones." },
  { id: "trainers", photo: "/images/gym/arm-curl.webp", at: "object-[50%_25%]", title: "Personal trainers", text: "Workout and diet plans for each client, with progress they can follow." },
] as const;

/** Who REPSI is for. */
export function AudienceSection() {
  const { t } = useTranslation();
  return (
    <section className="border-t border-[#E0E0E0] bg-white py-20 sm:py-24">
      <div className="mx-auto max-w-[1240px] px-5 sm:px-8">
        <h2 className="max-w-3xl text-[clamp(2.25rem,4.2vw,3.25rem)] text-[#111111]">{t("home.audience_title", "Made for the way Indian gyms run")}</h2>
        <p className="mt-4 max-w-2xl text-lg text-[#444444]">
          {t("home.audience_text", "Cash, UPI and card in one place. Reminders on WhatsApp. English, Tamil, Malayalam and Hindi.")}
        </p>
        <ul className="mt-10 grid gap-x-6 gap-y-10 md:grid-cols-3">
          {AUDIENCES.map((a, i) => (
            <li key={a.id}>
              <Reveal delay={i * 0.08} className="group">
              <div className="relative aspect-[4/3] overflow-hidden bg-[#EDEDED] md:aspect-[4/5]">
                <Image src={a.photo} alt="" fill sizes="(min-width: 768px) 390px, 100vw" className={`object-cover transition-transform duration-700 ease-out group-hover:scale-105 motion-reduce:transition-none ${a.at}`} />
              </div>
              <h3 className="mt-5 text-xl font-semibold text-[#111111]">{t(`home.audience_${a.id}`, a.title)}</h3>
              <p className="mt-1.5 text-[#444444]">{t(`home.audience_${a.id}_text`, a.text)}</p>
              </Reveal>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
