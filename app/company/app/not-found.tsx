import Link from "next/link";

export default function NotFound() {
  return (
    <section className="wrap hero small">
      <h1>That page isn’t here</h1>
      <p>The address may be old or mistyped. <Link href="/">Go to the home page</Link></p>
    </section>
  );
}
