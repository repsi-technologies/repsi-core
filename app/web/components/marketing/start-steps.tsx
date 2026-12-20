"use client";

import { Reveal } from "@/components/ui/reveal";
import { useTranslation } from "@/lib/i18n";

const STEPS = [
  { title: "Create your gym", text: "Sign up with Google and add your plans and prices." },
  { title: "Bring your members", text: "Upload your Excel or CSV list, or add people with just a name and mobile number." },
  { title: "Open the doors", text: "Put the QR code at the entrance. Members check in and you see who has paid." },
];

export function StartSteps() {
  const { t } = useTranslation();
  return (
    <section id="how-it-works" className="scroll-mt-20 bg-white py-20 sm:py-28">
      <div className="mx-auto max-w-[1240px] px-5 sm:px-8">
        <h2 className="text-[clamp(2.25rem,4.2vw,3.25rem)] text-[#111111]">{t("home.steps_title", "Set up in an afternoon")}</h2>
        <ol className="mt-10 grid gap-10 md:grid-cols-3 md:gap-12">
          {STEPS.map((s, i) => (
            <li key={s.title}>
              <Reveal delay={i * 0.1} className="border-t-2 border-[#FF5A1F] pt-5">
              <span className="font-display text-4xl font-bold leading-none text-[var(--brand-text)]">{i + 1}</span>
              <h3 className="mt-4 text-xl font-semibold text-[#111111]">{t(`home.step${i + 1}_title`, s.title)}</h3>
              <p className="mt-2 text-[#444444]">{t(`home.step${i + 1}_text`, s.text)}</p>
              </Reveal>
            </li>
          ))}
        </ol>
      </div>
    </section>
  );
}
