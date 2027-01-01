/**
 * The small part of Markdown the blog editor offers: headings, lists, quotes, pictures, links, bold, italic.
 * It builds React elements, never HTML, so text in a post can't run as code.
 */
import React from "react";
import { pictureUrl } from "@/lib/blog-format";

const SAFE_LINK = /^(https?:\/\/|mailto:|tel:|\/(?!\/)|#)/i;
const SAFE_IMAGE = /^(https:\/\/|\/api\/v1\/blog\/images\/)/i;
// Picture, link, bold, italic (* or _ around words), code.
const INLINE = /!\[([^\]]*)\]\(([^\s)]+)\)|\[([^\]]+)\]\(([^\s)]+)\)|\*\*(.+?)\*\*|\*([^\s*](?:[^*]*[^\s*])?)\*|(?<!\w)_([^\s_](?:[^_]*[^\s_])?)_(?!\w)|`([^`]+)`/g;

export function inline(text: string): React.ReactNode[] {
  const out: React.ReactNode[] = [];
  let last = 0;
  for (const m of text.matchAll(INLINE)) {
    if (m.index > last) out.push(text.slice(last, m.index));
    last = m.index + m[0].length;
    const key = m.index;
    if (m[2] !== undefined) out.push(SAFE_IMAGE.test(m[2]) ? <Picture key={key} src={m[2]} alt={m[1]} /> : m[0]);
    else if (m[4] !== undefined) {
      const outside = /^https?:/i.test(m[4]);
      out.push(SAFE_LINK.test(m[4]) ? (
        <a key={key} href={m[4]} {...(outside ? { target: "_blank", rel: "noopener" } : {})} className="font-semibold text-[var(--primary-dark)] underline underline-offset-4">{inline(m[3])}</a>
      ) : m[0]);
    } else if (m[5] !== undefined) out.push(<strong key={key} className="font-semibold text-[var(--text)]">{inline(m[5])}</strong>);
    else if (m[8] !== undefined) out.push(<code key={key} className="rounded bg-[var(--surface-secondary)] px-1.5 py-0.5 text-[0.9em]">{m[8]}</code>);
    else out.push(<em key={key}>{inline(m[6] ?? m[7])}</em>);
  }
  if (last < text.length) out.push(text.slice(last));
  return out;
}

// eslint-disable-next-line @next/next/no-img-element
const Picture = ({ src, alt }: { src: string; alt: string }) => <img src={pictureUrl(src)} alt={alt} loading="lazy" className="my-2 w-full rounded-xl border border-[var(--border)]" />;

const START = /^(#{1,4}\s|>\s?|[-*+]\s|\d+[.)]\s|(-{3,}|\*{3,})$)/;
const BULLET = /^[-*+]\s+/;
const NUMBER = /^\d+[.)]\s+/;

export function Markdown({ text }: { text: string }) {
  const lines = text.replace(/\r\n?/g, "\n").split("\n").map((l) => l.trim());
  const blocks: React.ReactNode[] = [];
  let i = 0;
  const take = (test: (l: string) => boolean) => {
    const got: string[] = [];
    while (i < lines.length && lines[i] && test(lines[i])) got.push(lines[i++]);
    return got;
  };
  while (i < lines.length) {
    const line = lines[i];
    const key = i;
    if (!line) { i++; continue; }
    const heading = /^(#{1,4})\s+(.*)$/.exec(line);
    if (heading) {
      i++;
      // The page title is the only h1, so "#" and "##" both make a section heading.
      blocks.push(heading[1].length <= 2
        ? <h2 key={key} className="pt-4 text-2xl font-bold text-[var(--text)] sm:text-3xl">{inline(heading[2])}</h2>
        : <h3 key={key} className="pt-2 text-xl font-semibold text-[var(--text)]">{inline(heading[2])}</h3>);
    } else if (/^(-{3,}|\*{3,})$/.test(line)) {
      i++;
      blocks.push(<hr key={key} className="border-[var(--border)]" />);
    } else if (line.startsWith(">")) {
      const quote = take((l) => l.startsWith(">")).map((l) => l.replace(/^>\s?/, "")).join(" ");
      blocks.push(<blockquote key={key} className="border-l-4 border-[var(--primary)] pl-4 text-lg text-[var(--text)]">{inline(quote)}</blockquote>);
    } else if (BULLET.test(line)) {
      blocks.push(<ul key={key} className="list-disc space-y-2 pl-6">{take((l) => BULLET.test(l)).map((l, n) => <li key={n}>{inline(l.replace(BULLET, ""))}</li>)}</ul>);
    } else if (NUMBER.test(line)) {
      const start = parseInt(line, 10);
      blocks.push(<ol key={key} start={start} className="list-decimal space-y-2 pl-6">{take((l) => NUMBER.test(l)).map((l, n) => <li key={n}>{inline(l.replace(NUMBER, ""))}</li>)}</ol>);
    } else {
      i++;
      const rest = take((l) => !START.test(l));
      blocks.push(<p key={key}>{[line, ...rest].map((l, n) => <React.Fragment key={n}>{n > 0 && <br />}{inline(l)}</React.Fragment>)}</p>);
    }
  }
  return <div className="space-y-5 text-base leading-relaxed text-[var(--text-secondary)] sm:text-lg">{blocks}</div>;
}
