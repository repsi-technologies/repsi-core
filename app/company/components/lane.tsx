import type { Product } from "@/lib/site";

/** A running-track lane. The colour fills it when the product is out, and stops part way when it isn't. */
export function Lane({ product, as: Heading = "h3" }: { product: Product; as?: "h2" | "h3" }) {
  return (
    <div className="lane">
      <div className={`lane-fill tone-${product.tone}${product.available ? " is-full" : ""}`}>
        <Heading>{product.name}</Heading>
        <span>{product.kind}</span>
      </div>
    </div>
  );
}

export function Status({ product }: { product: Product }) {
  return <strong className="status">{product.available ? "Available now" : "Coming soon"}</strong>;
}
