import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import { ContactBand } from "@/components/contact-band";

export const metadata: Metadata = {
  title: "What we do",
  description: "We build fitness software for India, look after it once it’s in use, and are planning hardware that plugs into it.",
  alternates: { canonical: "/what-we-do" },
};

const WORK = [
  ["Software for fitness businesses", "Repsi is our first product. We design it, build it and keep improving it once people are using it."],
  ["Apps for people who train alone", "Runs, walks, steps, food and workouts, wherever you train. Your own record stays yours when you join or leave a gym."],
  ["Hardware that plugs in", "A door device, a cycling app and a small GPS tracker are planned. Each will use the account you already have."],
];

const RULES = [
  ["Short steps", "If a task at the front desk takes five taps, we look for a way to make it two."],
  ["Ordinary phones", "We build for the Android phone you already own, not the newest one."],
  ["Your language", "Repsi speaks English, Tamil, Malayalam and Hindi."],
  ["Honest numbers", "If a phone can’t count steps, we say so. We never fill the gap with a guess."],
];

export default function WhatWeDo() {
  return (
    <>
      <section className="wrap hero small">
        <h1>We build the tools fitness runs on</h1>
        <p>Many fitness businesses still run on a register, a spreadsheet and somebody’s memory. We’re replacing those, one job at a time.</p>
      </section>
      <section className="wrap split">
        <Image className="pill-photo" src="/images/arm-curl.webp" alt="A man doing an arm curl on a bench in a gym" width={900} height={1200} priority />
        <dl className="work">
          {WORK.map(([t, d]) => (
            <div key={t}>
              <dt>{t}</dt>
              <dd>{d}</dd>
            </div>
          ))}
        </dl>
      </section>
      <section className="rules">
        <div className="wrap">
          <h2>How we decide what’s good enough</h2>
          <dl>
            {RULES.map(([t, d]) => (
              <div key={t}>
                <dt>{t}</dt>
                <dd>{d}</dd>
              </div>
            ))}
          </dl>
          <p><Link href="/products">See the products</Link></p>
        </div>
      </section>
      <ContactBand />
    </>
  );
}
