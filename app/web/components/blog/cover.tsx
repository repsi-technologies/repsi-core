import { pictureUrl } from "@/lib/blog-format";

/** A post's picture, or its title on the brand orange (the same in both themes) when it has none. */
export function Cover({ url, title, className = "" }: { url: string | null; title: string; className?: string }) {
  if (!url)
    return (
      <div aria-hidden className={`flex items-end p-5 ${className}`} style={{ background: "#FF5A1F" }}>
        <span className="line-clamp-3 text-xl font-bold leading-tight" style={{ color: "#0A0A0A" }}>{title}</span>
      </div>
    );
  // eslint-disable-next-line @next/next/no-img-element
  return <img src={pictureUrl(url)} alt="" className={`object-cover ${className}`} />;
}
