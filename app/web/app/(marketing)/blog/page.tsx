import Link from "next/link";
import { ArrowRight, Clock, Search } from "lucide-react";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { Cover } from "@/components/blog/cover";
import { byline, getPosts, type BlogCard, type BlogList } from "@/lib/blog";

const PAGE_SIZE = 24;
type Query = { category?: string | string[]; q?: string | string[]; page?: string | string[] };
const one = (v?: string | string[]) => (Array.isArray(v) ? v[0] : v)?.trim().slice(0, 100) || "";

function href(category: string, q: string, page = 1) {
  const p = new URLSearchParams();
  if (category) p.set("category", category);
  if (q) p.set("q", q);
  if (page > 1) p.set("page", String(page));
  const s = p.toString();
  return s ? `/blog?${s}` : "/blog";
}

const Meta = ({ post }: { post: BlogCard }) => (
  <p className="flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-[var(--text-secondary)]">
    <span>{byline(post)}</span>
    <span className="inline-flex items-center gap-1"><Clock className="h-3.5 w-3.5" /> {post.read_minutes} min read</span>
  </p>
);

export default async function BlogIndexPage({ searchParams }: { searchParams: Promise<Query> }) {
  const query = await searchParams;
  const category = one(query.category);
  const q = one(query.q);
  const page = Math.min(Math.max(1, parseInt(one(query.page), 10) || 1), 1000);

  let list: BlogList | null = null;
  try {
    list = await getPosts({ page: String(page), page_size: String(PAGE_SIZE), ...(category && { category }), ...(q && { search: q }) });
  } catch {
    /* shown below */
  }
  const filtered = !!(category || q);
  const posts = list?.items ?? [];
  const [lead, ...others] = posts;
  const showLead = !filtered && page === 1 && !!lead;
  const pages = Math.ceil((list?.total ?? 0) / PAGE_SIZE);

  return (
    <div className="flex min-h-screen flex-col bg-[var(--background)] font-sans text-[var(--text)] antialiased">
      <MarketingNav />

      <section className="border-b border-[var(--border)] px-4 pb-10 pt-14 sm:pt-20 sm:px-6 lg:px-8">
        <div className="mx-auto max-w-6xl space-y-4 text-center">
          <h1 className="text-4xl font-bold leading-tight sm:text-5xl lg:text-6xl">The Repsi Blog</h1>
          <p className="mx-auto max-w-2xl text-base text-[var(--text-secondary)] sm:text-lg">
            Practical guides on running a gym or studio, keeping members, and training well.
          </p>
          {(filtered || posts.length > 0) && (
            <>
              <form action="/blog" role="search" className="relative mx-auto max-w-xl pt-4">
                <Search className="absolute left-4 top-[calc(50%+0.5rem)] h-4 w-4 -translate-y-1/2 text-[var(--text-secondary)]" />
                {category && <input type="hidden" name="category" value={category} />}
                <input type="search" name="q" defaultValue={q} aria-label="Search the blog" placeholder="Search the blog" maxLength={100}
                  className="h-12 w-full rounded-xl border border-[var(--border)] bg-[var(--surface)] pl-11 pr-4 text-base placeholder:text-[var(--text-secondary)] focus:outline-none focus:ring-2 focus:ring-[var(--ring)]" />
              </form>
              {(list?.categories.length ?? 0) > 1 && (
                <nav aria-label="Topics" className="flex flex-wrap items-center justify-center gap-2 pt-2">
                  {["", ...list!.categories].map((c) => (
                    <Link key={c || "all"} href={href(c, q)} aria-current={c === category ? "page" : undefined}
                      className={`inline-flex min-h-10 items-center rounded-lg px-4 text-sm font-semibold ${c === category ? "bg-[var(--primary)] text-[var(--primary-foreground)]" : "border border-[var(--border)] bg-[var(--surface)] text-[var(--text-secondary)] hover:text-[var(--text)]"}`}>
                      {c || "All topics"}
                    </Link>
                  ))}
                </nav>
              )}
            </>
          )}
        </div>
      </section>

      <main className="mx-auto w-full max-w-6xl flex-1 space-y-12 px-4 py-12 sm:px-6 lg:px-8">
        {!posts.length && (
          <div className="rounded-2xl border border-[var(--border)] bg-[var(--surface)] px-6 py-16 text-center">
            <p className="text-lg font-semibold">
              {!list ? "We couldn't load the posts just now" : filtered ? "Nothing matches that" : "New guides are on the way"}
            </p>
            <p className="mt-1 text-sm text-[var(--text-secondary)]">
              {!list ? "Please try again in a minute." : filtered ? "Try another word, or look through every post." : "Until then, the guides show how each part of Repsi works."}
            </p>
            <Link href={!list || filtered ? "/blog" : "/guides"} className="mt-5 inline-flex min-h-11 items-center rounded-lg bg-[var(--primary)] px-5 text-sm font-bold text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)]">
              {!list ? "Try again" : filtered ? "See all posts" : "Open the guides"}
            </Link>
          </div>
        )}

        {showLead && (
          <Link href={`/blog/${lead.slug}`} className="group grid overflow-hidden rounded-2xl border border-[var(--border)] bg-[var(--surface)] lg:grid-cols-12">
            <div className="order-2 space-y-4 p-6 sm:p-8 lg:order-1 lg:col-span-7 lg:p-10">
              <p className="text-sm font-bold text-[var(--primary-dark)]">{lead.category}</p>
              <h2 className="text-2xl font-bold leading-snug group-hover:text-[var(--primary-dark)] sm:text-3xl">{lead.title}</h2>
              <p className="line-clamp-3 text-base leading-relaxed text-[var(--text-secondary)]">{lead.summary}</p>
              <Meta post={lead} />
            </div>
            <Cover url={lead.cover_url} title={lead.title} className="order-1 h-56 w-full sm:h-72 lg:order-2 lg:col-span-5 lg:h-full" />
          </Link>
        )}

        {(showLead ? others : posts).length > 0 && (
          <div className="grid grid-cols-1 gap-6 md:grid-cols-2 lg:grid-cols-3">
            {(showLead ? others : posts).map((post) => (
              <Link key={post.slug} href={`/blog/${post.slug}`} className="group flex flex-col overflow-hidden rounded-xl border border-[var(--border)] bg-[var(--surface)]">
                <Cover url={post.cover_url} title={post.title} className="h-48 w-full" />
                <div className="flex flex-1 flex-col gap-2 p-5">
                  <p className="text-xs font-bold text-[var(--primary-dark)]">{post.category}</p>
                  <h2 className="line-clamp-2 text-lg font-bold leading-snug group-hover:text-[var(--primary-dark)]">{post.title}</h2>
                  <p className="line-clamp-2 flex-1 text-sm leading-relaxed text-[var(--text-secondary)]">{post.summary}</p>
                  <Meta post={post} />
                </div>
              </Link>
            ))}
          </div>
        )}

        {pages > 1 && (
          <nav aria-label="Pages" className="flex items-center justify-center gap-4 text-sm">
            {page > 1 && <Link href={href(category, q, page - 1)} className="font-semibold text-[var(--primary-dark)]">Newer posts</Link>}
            <span className="text-[var(--text-secondary)]">Page {page} of {pages}</span>
            {page < pages && <Link href={href(category, q, page + 1)} className="font-semibold text-[var(--primary-dark)]">Older posts</Link>}
          </nav>
        )}

        <section className="rounded-2xl border border-[var(--border)] bg-[var(--surface)] p-8 sm:p-10">
          <h2 className="max-w-2xl text-2xl font-bold sm:text-3xl">Run attendance, payments and renewals in one place</h2>
          <p className="mt-2 text-sm text-[var(--text-secondary)]">Try Repsi with your own gym for 14 days. No card needed.</p>
          <Link href="/signup" className="mt-5 inline-flex min-h-11 items-center gap-2 rounded-lg bg-[var(--primary)] px-5 text-sm font-bold text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)]">
            Start with Repsi <ArrowRight className="h-4 w-4" />
          </Link>
        </section>
      </main>

      <MarketingFooter />
    </div>
  );
}
