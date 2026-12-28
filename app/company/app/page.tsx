import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import { ContactBand } from "@/components/contact-band";
import { Lane, Status } from "@/components/lane";
import { PRODUCTS, REPSI, SITE } from "@/lib/site";

export const metadata: Metadata = { alternates: { canonical: "/" } };

const organisation = {
  "@context": "https://schema.org",
  "@type": "Organization",
  name: "Repsi Technologies",
  url: SITE,
  logo: `${SITE}/icon.png`,
  brand: { "@type": "Brand", name: "Repsi", url: REPSI },
};

export default function Home() {
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(organisation) }} />
      <section className="wrap hero">
        <h1>Technology for people who move</h1>
        <p>
          We make software for gyms, fitness studios, trainers, runners and riders, with our own hardware on the way. We’re based in
          India and build for how fitness works here.
        </p>
      </section>
      <Image className="wide-photo" src="/images/studio-class.webp" alt="A class training together on mats in a bright studio" width={1600} height={1067} priority />

      <section className="wrap products">
        <h2>What we’re building</h2>
        <div className="lanes">
          {PRODUCTS.map((p) => (
            <article key={p.id} className="lane-row">
              <Lane product={p} />
              <div className="lane-text">
                <Status product={p} />
                <p>
                  {p.short}{" "}
                  {p.available ? <a href={REPSI}>Visit repsi.app</a> : <Link href={`/products#${p.id}`}>What we’re planning<span className="sr-only"> for {p.name}</span></Link>}
                </p>
              </div>
            </article>
          ))}
        </div>
      </section>

      <section className="wrap split">
        <Image className="pill-photo" src="/images/dumbbell.webp" alt="A man training with a dumbbell" width={900} height={1200} />
        <div>
          <h2>Made for a front desk at 6 am</h2>
          <p>
            There’s a queue, one phone and no patience. So we keep every step short, make it work on an ordinary Android
            phone, and support English, Tamil, Malayalam and Hindi.
          </p>
          <p>
            The software comes first. The hardware we’re planning will plug into it, so a studio or a rider only ever needs
            one account.
          </p>
          <p><Link href="/what-we-do">More about what we do</Link></p>
        </div>
      </section>
      <ContactBand />
    </>
  );
}
