import type { Metadata } from "next";
import Image from "next/image";
import { ContactBand } from "@/components/contact-band";
import { Lane, Status } from "@/components/lane";
import { PRODUCTS, REPSI, mailto } from "@/lib/site";

export const metadata: Metadata = {
  title: "Products",
  description: "Repsi for gyms, fitness studios and trainers is available now. Repsi Track, Repsi Attendance and Repsi GPS are coming soon.",
  alternates: { canonical: "/products" },
};

export default function Products() {
  return (
    <>
      <section className="wrap hero small">
        <h1>One ready, three on the way</h1>
        <p>Repsi is out and working in the browser and on phones. The rest is planned, and we’ll say so here when each one is ready.</p>
      </section>
      <div className="wrap product-list">
        {PRODUCTS.map((p) => (
          <section key={p.id} id={p.id} className="product">
            <Lane product={p} as="h2" />
            <div className="product-text">
              <div>
                <Status product={p} />
                <p>{p.long}</p>
                {p.available ? (
                  <a className="button accent" href={REPSI}>Visit repsi.app</a>
                ) : (
                  <a className="button quiet" href={mailto(`Tell me when ${p.name} is ready`)}>
                    Tell me when it’s ready<span className="sr-only"> ({p.name})</span>
                  </a>
                )}
              </div>
              <div>
                <h3>{p.available ? "What it does" : "What we’re planning"}</h3>
                <ul>{p.points.map((x) => <li key={x}>{x}</li>)}</ul>
              </div>
            </div>
            {p.available && (
              <Image className="shot" src="/images/repsi-members.webp" alt="The members list in Repsi, showing each member’s plan and status" width={1800} height={1125} />
            )}
          </section>
        ))}
      </div>
      <ContactBand />
    </>
  );
}
