/** Blog posts written in the control center (Super Admin → Blog), read from the API for the public pages. */
import { formatDate } from "@/lib/blog-format";

export type BlogCard = {
  slug: string; title: string; summary: string; category: string; tags: string[]; cover_url: string | null;
  author_name: string; published_at: string; updated_at: string; read_minutes: number;
};
export type BlogArticle = BlogCard & { body: string; seo_title: string | null; seo_description: string | null; related: BlogCard[] };
export type BlogList = { items: BlogCard[]; total: number; categories: string[] };

// The same choice as app/api/v1/[...path]/route.ts: a dev machine talks to its own API unless told otherwise.
const API =
  process.env.REMOTE_API_URL ||
  (process.env.NODE_ENV === "production" ? process.env.NEXT_PUBLIC_API_URL || "https://api.repsi.app/api/v1" : "http://127.0.0.1:8000/api/v1");

/** Not cached here, so a post shows (or goes) as soon as it is published or taken down. */
const read = (path: string) => fetch(`${API}${path}`, { cache: "no-store", signal: AbortSignal.timeout(8000) });

export async function getPosts(params: Record<string, string> = {}): Promise<BlogList> {
  const res = await read(`/blog/posts?${new URLSearchParams(params)}`);
  if (!res.ok) throw new Error(`Blog list failed (${res.status})`);
  return res.json();
}

/** null when there is no such post. Any other failure throws, so search engines don't take an outage for a deleted page. */
export async function getPost(slug: string): Promise<BlogArticle | null> {
  const res = await read(`/blog/posts/${encodeURIComponent(slug)}`);
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`Blog post failed (${res.status})`);
  return res.json();
}

export const byline = (p: BlogCard) => `${p.author_name} · ${formatDate(p.published_at)}`;
