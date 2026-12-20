"use client";

import { useTranslation } from "@/lib/i18n";

const ITEMS = ["QR check-in", "UPI, cash and card", "WhatsApp reminders", "Class bookings", "Workout and diet plans", "Day close and reports"];

/** A moving line of what's inside. Pauses on hover and stands still when the visitor prefers less motion. */
export function FeatureStrip() {
  const { t } = useTranslation();
  const items = ITEMS.map((text, i) => t(`home.strip_${i + 1}`, text));
  return (
    <div className="on-ink overflow-hidden bg-[#111111] py-5 text-white">
      <p className="sr-only">{items.join(", ")}</p>
      <div aria-hidden className="strip-track flex w-max">
        {[0, 1, 2, 3].map((copy) => (
          <div key={copy} className="flex shrink-0">
            {items.map((item) => (
              <span key={item} className="flex items-center whitespace-nowrap font-display text-2xl font-semibold">
                <span className="mx-7 h-5 w-1.5 -skew-x-[20deg] bg-[#FF5A1F]" />
                {item}
              </span>
            ))}
          </div>
        ))}
      </div>
    </div>
  );
}
