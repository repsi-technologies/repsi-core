"use client";

import { H2, WRAP } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

const STEPS = [
  { title: "Create your gym", text: "Sign up with Google and add your plans and prices." },
  { title: "Bring your members", text: "Upload your Excel or CSV list, or add people with just a name and mobile number." },
  { title: "Open the doors", text: "Put the QR code at the entrance. Members check in and you see who has paid." },
];

export function StartSteps() {
  const { t } = useTranslation();
  return (
    <section id="how-it-works" className={`${WRAP} scroll-mt-20 pt-24 sm:pt-32`}>
      <h2 className={H2}>{t("home.steps_title", "Set up in an afternoon")}</h2>
      <ol className="mt-9 grid gap-4 md:grid-cols-3">
        {STEPS.map((s, i) => (
          <li key={s.title} className="rounded-[28px] bg-[var(--teal-soft)] p-7">
            <span className="grid size-12 place-items-center rounded-full bg-[var(--primary)] font-display text-2xl text-white">{i + 1}</span>
            <h3 className="mt-6 text-2xl">{t(`home.step${i + 1}_title`, s.title)}</h3>
            <p className="mt-2 text-[17px]">{t(`home.step${i + 1}_text`, s.text)}</p>
          </li>
        ))}
      </ol>
    </section>
  );
}
