import { cache } from "react";
import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { ArrowRight, ChevronRight, Clock } from "lucide-react";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { JsonLd } from "@/components/seo/json-ld";
import { Cover } from "@/components/blog/cover";
import { Markdown } from "@/components/blog/markdown";
import { CountView, ShareButton } from "@/components/blog/reader";
import { byline, getPost } from "@/lib/blog";
import { pictureUrl } from "@/lib/blog-format";
import { constructMetadata, SITE_URL } from "@/lib/seo";

type Props = { params: Promise<{ slug: string }> };
const load = cache(getPost); // the page and its metadata share one request

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const post = await load((await params).slug);
  if (!post) return { title: "Post not found", robots: { index: false } };
  return constructMetadata({
    title: post.seo_title || post.title,
    description: post.seo_description || post.summary,
    keywords: post.tags,
    path: `/blog/${post.slug}`,
    ogType: "article",
    ...(post.cover_url && { image: pictureUrl(post.cover_url) }),
  });
}

export default async function BlogPostPage({ params }: Props) {
  const post = await load((await params).slug);
  if (!post) notFound();

  return (
    <div className="flex min-h-screen flex-col bg-[var(--background)] font-sans text-[var(--text)] antialiased">
      <JsonLd
        data={{
          "@context": "https://schema.org",
          "@type": "BlogPosting",
          headline: post.title,
          description: post.seo_description || post.summary,
          ...(post.cover_url && { image: pictureUrl(post.cover_url) }),
          datePublished: post.published_at,
          dateModified: post.updated_at > post.published_at ? post.updated_at : post.published_at,
          author: { "@type": post.author_name === "Repsi" ? "Organization" : "Person", name: post.author_name },
          publisher: { "@type": "Organization", name: "Repsi", logo: { "@type": "ImageObject", url: `${SITE_URL}/icon.png` } },
          mainEntityOfPage: `${SITE_URL}/blog/${post.slug}`,
        }}
      />
      <CountView slug={post.slug} />
      <MarketingNav />

      <main className="mx-auto w-full max-w-3xl flex-1 space-y-8 px-4 pb-16 pt-10 sm:px-6">
        <header className="space-y-5">
          <nav aria-label="Breadcrumb" className="flex items-center gap-2 text-sm text-[var(--text-secondary)]">
            <Link href="/blog" className="hover:text-[var(--primary-dark)]">Blog</Link>
            <ChevronRight className="h-4 w-4" />
            <Link href={`/blog?category=${encodeURIComponent(post.category)}`} className="truncate hover:text-[var(--primary-dark)]">{post.category}</Link>
          </nav>
          <h1 className="text-3xl font-bold leading-tight sm:text-4xl lg:text-5xl">{post.title}</h1>
          {post.summary && <p className="text-lg leading-relaxed text-[var(--text-secondary)]">{post.summary}</p>}
          <div className="flex flex-wrap items-center justify-between gap-4 border-t border-[var(--border)] pt-4">
            <p className="flex flex-wrap items-center gap-x-3 gap-y-1 text-sm text-[var(--text-secondary)]">
              <span>{byline(post)}</span>
              <span className="inline-flex items-center gap-1"><Clock className="h-4 w-4" /> {post.read_minutes} min read</span>
            </p>
            <ShareButton title={post.title} />
          </div>
        </header>

        {post.cover_url && <Cover url={post.cover_url} title={post.title} className="aspect-[16/9] w-full rounded-2xl border border-[var(--border)]" />}

        <article className="break-words"><Markdown text={post.body} /></article>

        {post.tags.length > 0 && (
          <ul aria-label="Tags" className="flex flex-wrap gap-2">
            {post.tags.map((t) => <li key={t} className="rounded-lg border border-[var(--border)] bg-[var(--surface)] px-3 py-1 text-sm text-[var(--text-secondary)]">{t}</li>)}
          </ul>
        )}

        <section className="rounded-2xl border border-[var(--border)] bg-[var(--surface)] p-6 sm:p-8">
          <h2 className="text-xl font-bold sm:text-2xl">Run your gym or studio with Repsi</h2>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">Free for 14 days. No card needed.</p>
          <Link href="/signup" className="mt-4 inline-flex min-h-11 items-center gap-2 rounded-lg bg-[var(--primary)] px-5 text-sm font-bold text-[var(--primary-foreground)] hover:bg-[var(--primary-hover)]">
            Start with Repsi <ArrowRight className="h-4 w-4" />
          </Link>
        </section>

        {post.related.length > 0 && (
          <section className="space-y-4 border-t border-[var(--border)] pt-8">
            <h2 className="text-xl font-bold">Read next</h2>
            <div className="grid gap-4 sm:grid-cols-3">
              {post.related.map((r) => (
                <Link key={r.slug} href={`/blog/${r.slug}`} className="group overflow-hidden rounded-xl border border-[var(--border)] bg-[var(--surface)]">
                  <Cover url={r.cover_url} title={r.title} className="h-32 w-full" />
                  <div className="space-y-1 p-4">
                    <p className="text-xs font-bold text-[var(--primary-dark)]">{r.category}</p>
                    <h3 className="line-clamp-3 text-sm font-bold group-hover:text-[var(--primary-dark)]">{r.title}</h3>
                  </div>
                </Link>
              ))}
            </div>
          </section>
        )}
      </main>

      <MarketingFooter />
    </div>
  );
}
