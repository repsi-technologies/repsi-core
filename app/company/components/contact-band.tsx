import Link from "next/link";

export function ContactBand() {
  return (
    <section className="band">
      <div className="wrap band-row">
        <h2>Run a fitness business, or want to work with us?</h2>
        <Link href="/contact" className="button">Contact us</Link>
      </div>
    </section>
  );
}
