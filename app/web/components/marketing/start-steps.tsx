"use client";

import { H2, WRAP } from "@/components/marketing/home-hero";
import { useTranslation } from "@/lib/i18n";

const STEPS = [
  { title: "Add your business", text: "Sign up and add your plans and prices, in your own currency." },
  { title: "Bring your members", text: "Upload your Excel or CSV list, or add people with just a name and mobile number." },
  { title: "Open the doors", text: "Put the QR code at the entrance. Members check in and you see who has paid." },
];

export function StartSteps() {
  const { t } = useTranslation();
  return (
    <section id="how-it-works" className={`${WRAP} scroll-mt-20 pt-20 sm:pt-28`}>
      <h2 className={H2}>{t("home.steps_title", "Set up in an afternoon")}</h2>
      <ol className="mt-9 grid gap-x-6 md:grid-cols-3">
        {STEPS.map((s, i) => (
          <li key={s.title} className="grid grid-cols-[56px_minmax(0,1fr)] gap-x-4 border-t-[6px] border-[#0A0A0A] py-6 md:block md:first:border-[var(--accent)] max-md:first:border-[var(--accent)]">
            <span className="font-display text-5xl font-bold leading-none tabular-nums">{i + 1}</span>
            <div>
              <h3 className="text-2xl md:mt-8">{t(`home.step${i + 1}_title`, s.title)}</h3>
              <p className="mt-2 text-[17px] text-[var(--text-secondary)]">{t(`home.step${i + 1}_text`, s.text)}</p>
            </div>
          </li>
        ))}
      </ol>
    </section>
  );
}
