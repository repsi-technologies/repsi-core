"use client";

import { useEffect, useState } from "react";
import { preload } from "react-dom";
import { useReducedMotion } from "framer-motion";

import { useTranslation } from "@/lib/i18n";
import { cn } from "@/lib/utils";

/** The one orange button on a screen, and the quiet one next to it. */
export const CTA =
  "inline-flex h-14 items-center justify-center rounded-lg bg-[var(--accent)] px-7 text-[17px] font-bold text-[var(--accent-foreground)] transition-colors hover:bg-[var(--accent-hover)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--brand-text)]";
export const CTA_QUIET =
  "inline-flex h-14 items-center justify-center rounded-lg border border-[var(--border-strong)] bg-[var(--surface)] px-7 text-[17px] font-bold text-[var(--text)] transition-colors hover:bg-[var(--surface-hover)] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--ring)]";
/** Page width and side padding, the same on every public page. */
export const WRAP = "mx-auto max-w-[1200px] px-5 sm:px-6";
export const H2 = "text-[clamp(2rem,4vw,3.25rem)]";

/** "Start free trial". Signing up happens in the app, so this is a plain link. */
export function TrialButton({ label, onClick, className = "" }: { label: string; onClick?: () => void; className?: string }) {
  return <a href="/signup" onClick={onClick} className={cn(CTA, className)}>{label}</a>;
}

const PHOTO = "/images/gym/hero-floor";
const photo = (avif: string) => `image-set(url("${avif}") type("image/avif"), url("${PHOTO}.webp") type("image/webp"))`;
/** The photo for globals.css: small screens, large screens, and a 24 px blur (part of the page) that shows until either arrives. */
const PHOTOS = {
  "--photo-small": photo(`${PHOTO}-small.avif`),
  "--photo-large": photo(`${PHOTO}.avif`),
  "--photo-blur": `url("data:image/webp;base64,UklGRtQAAABXRUJQVlA4IMgAAABwBQCdASoYACAAPu1qrlCppaQiqAqpMB2JYgCw7A6/1GLQhQ9Ik2lyfOeVD1AGPWXUkT4AAP7w3r7EGaVeVYunDWx+0HdCfk1va7vtmwpKXxLqBV/RiZt5Ck8qI408bzZj4jw0I9wnHqtWsY3+2aiJ+x+ZKvjG0wGPU2L73yJunTy9aqI3/gqpl60HW2UzX4Kgm8Aogd8XlmyxtyhY9tNR+L5DhOG8pU2oCD5ijN/ofX1+UBXe/JkNptUVjPIbjzq90qFxmiAAAA==")`,
} as React.CSSProperties;
// One made-up day at a studio, 6 am to 11 pm: [people inside, check-ins so far, payments so far].
const DAY: [number, number, number][] = [
  [8, 8, 0], [11, 17, 2], [12, 27, 3], [11, 35, 6], [9, 41, 8], [8, 46, 9], [9, 51, 11], [12, 59, 12], [18, 70, 13],
  [30, 92, 15], [38, 114, 18], [46, 139, 22], [50, 163, 27], [48, 181, 31], [44, 194, 33], [36, 201, 34], [26, 205, 34], [17, 206, 34],
];
const PEAK = Math.max(...DAY.map(([inside]) => inside));
const BUSIEST = DAY.findIndex(([inside]) => inside === PEAK);
const TOUR = [1, 6, 11, BUSIEST]; // where the marker stops by itself, once, when the page opens
const PLACES = ["studio", "gym", "yoga", "pilates", "club"] as const;
const PLACE_NAMES = { studio: "fitness studio", gym: "gym", yoga: "yoga studio", pilates: "Pilates studio", club: "sports club" };

/**
 * The photo is the chart: one strip of it per hour, as tall as the number of people inside. The headline
 * sits in the space above the quiet hours. Dragging (or the arrow keys) moves through the day.
 */
export function HomeHero() {
  const { t, currentLanguageMeta } = useTranslation();
  const still = useReducedMotion();
  const [at, setAt] = useState(BUSIEST);
  const [touring, setTouring] = useState(true);
  const [place, setPlace] = useState(0);
  preload(`${PHOTO}-small.avif`, { as: "image", type: "image/avif", media: "(max-width: 1023px)", fetchPriority: "high" });
  preload(`${PHOTO}.avif`, { as: "image", type: "image/avif", media: "(min-width: 1024px)", fetchPriority: "high" });

  // One pass through the day and the kinds of business, then everything rests.
  useEffect(() => {
    if (still || !touring) return;
    const stops = TOUR.map((hour, i) => setTimeout(() => setAt(hour), 1100 + i * 1900));
    return () => stops.forEach(clearTimeout);
  }, [still, touring]);
  useEffect(() => {
    if (still) return;
    const stops = [...PLACES.keys()].slice(1).concat(0).map((p, i) => setTimeout(() => setPlace(p), (i + 1) * 2400));
    return () => stops.forEach(clearTimeout);
  }, [still]);

  const [inside, visits, paid] = DAY[at];
  const hour = new Intl.DateTimeFormat(currentLanguageMeta.intlLocale, { hour: "numeric", hour12: true, timeZone: "UTC" })
    .format(new Date(Date.UTC(2026, 0, 1, at + 6)));
  const id = PLACES[place];

  return (
    <section className="hero-day on-ink relative overflow-hidden bg-[#0A0A0A] text-white">
      <div className={cn(WRAP, "hero-words pointer-events-none relative z-10")}>
        <h1 className="display-heading pointer-events-auto max-sm:min-h-[3lh] lg:min-h-[3lh] text-[clamp(2.75rem,5vw,4.5rem)] !leading-[1.02] lg:max-w-[52%] [&:lang(hi)]:!leading-[1.3] [&:lang(ml)]:!leading-[1.3] [&:lang(ta)]:!leading-[1.3]">
          <span className="sr-only">{t("home.hero_title", "One app to run your {place}", { place: t("home.place_studio", "fitness studio") })}</span>
          <span aria-hidden>
            {t("home.hero_title", "One app to run your {place}", { place: "\u0000" }).split("\u0000").map((part, i) => {
              // A comma right after the word stays on its line.
              const comma = i > 0 && part.startsWith(",") ? "," : "";
              // A word at the end gets its own line, so a longer or shorter one never moves the page.
              return <span key={i}>{i > 0 && <span key={id} className={cn("hero-place", !part && "!block")}>{t(`home.place_${id}`, PLACE_NAMES[id])}{comma}</span>}{part.slice(comma.length)}</span>;
            })}
          </span>
        </h1>
        <p className="pointer-events-auto mt-5 max-w-[30rem] text-[19px] leading-normal text-[#D6D6D6] lg:max-w-[42%]">
          {t("home.hero_lead", "Members, payments, classes and workouts in one place. Made for gyms, fitness studios and trainers, anywhere in the world.")}
        </p>
        <div className="pointer-events-auto mt-7 flex flex-wrap items-center gap-x-5 gap-y-3 lg:max-w-[46%]">
          <TrialButton label={t("home.start_trial", "Start free trial")} />
          <span className="text-[15px] text-[#C4C4C4]">{t("home.trial_note", "Free for 14 days. No card needed.")}</span>
        </div>
      </div>

      <div className="hero-chart" style={PHOTOS}>
        <div aria-hidden className="hero-bars">
          {DAY.map(([people], i) => (
            <span key={i} data-on={i === at} className="hero-bar"
              style={{ "--i": i, "--half": Math.floor(i / 2), "--h": `${(people / PEAK) * 100}%` } as React.CSSProperties}>
              <span className="hero-photo" />
            </span>
          ))}
        </div>
        <input type="range" min={0} max={DAY.length - 1} step={1} value={at} className="hero-range"
          aria-label={t("home.hero_range", "Move through the day")}
          aria-valuetext={t("home.hero_value", "{hour}: {inside} people inside", { hour, inside })}
          onPointerDown={() => setTouring(false)} onKeyDown={() => setTouring(false)}
          onChange={(e) => { setTouring(false); setAt(Number(e.target.value)); }}
          onPointerMove={(e) => {
            if (e.pointerType !== "mouse" || e.buttons) return;
            const box = e.currentTarget.getBoundingClientRect();
            setTouring(false);
            setAt(Math.min(DAY.length - 1, Math.max(0, Math.floor(((e.clientX - box.left) / box.width) * DAY.length))));
          }} />
      </div>

      <div className="relative z-10 border-t border-[#333333] bg-[#0A0A0A]">
        <dl className={cn(WRAP, "grid grid-cols-2 gap-x-6 gap-y-4 py-5 sm:grid-cols-4")}>
          {[
            [t("home.day_time", "An example day"), hour],
            [t("home.day_inside", "People inside"), inside],
            [t("home.day_visits", "Check-ins so far"), visits],
            [t("home.day_paid", "Payments taken"), paid],
          ].map(([name, value]) => (
            <div key={name} className="flex flex-col-reverse">
              <dt className="text-[15px] text-[#C4C4C4]">{name}</dt>
              <dd className="font-display text-[clamp(1.5rem,2.6vw,2.125rem)] leading-tight tabular-nums">{value}</dd>
            </div>
          ))}
        </dl>
      </div>
    </section>
  );
}
