"use client";

import { useState, useEffect, useMemo } from "react";
import Link from "next/link";
import { Search, Clock, ArrowRight, BookOpen, Tag } from "lucide-react";
import { MarketingNav } from "@/components/marketing/marketing-nav";
import { MarketingFooter } from "@/components/marketing/marketing-footer";
import { FadeIn } from "@/components/ui/fade-in";
import { getStoredBlogs, BlogPost } from "@/lib/content-growth-store";

const TOPIC_CLUSTERS = [
  "All Topics",
  "Gym Management Software",
  "Gym Growth",
  "WhatsApp Automation",
  "Software & Tech",
  "Automation",
  "Member Retention"
];

export default function BlogIndexPage() {
  const [blogs, setBlogs] = useState<BlogPost[]>([]);
  const [selectedCategory, setSelectedCategory] = useState("All Topics");
  const [searchQuery, setSearchQuery] = useState("");

  useEffect(() => {
    const list = getStoredBlogs().filter((b) => b.status === "published");
    setBlogs(list);
  }, []);

  const filteredBlogs = useMemo(() => {
    return blogs.filter((post) => {
      const matchCategory =
        selectedCategory === "All Topics" ||
        post.category.toLowerCase() === selectedCategory.toLowerCase() ||
        post.tags.some((t) => t.toLowerCase().includes(selectedCategory.toLowerCase()));
      
      const matchSearch =
        !searchQuery ||
        post.title.toLowerCase().includes(searchQuery.toLowerCase()) ||
        post.summary.toLowerCase().includes(searchQuery.toLowerCase()) ||
        post.tags.some((t) => t.toLowerCase().includes(searchQuery.toLowerCase()));

      return matchCategory && matchSearch;
    });
  }, [blogs, selectedCategory, searchQuery]);

  const featuredPost = blogs[0];
  const remainingPosts = selectedCategory === "All Topics" && !searchQuery
    ? filteredBlogs.slice(1)
    : filteredBlogs;

  return (
    <div className="min-h-screen bg-[var(--background)] text-[var(--text)] font-sans antialiased flex flex-col">
      <MarketingNav />

      {/* Hero Header */}
      <section className="relative pt-32 pb-16 px-4 sm:px-6 lg:px-8 overflow-hidden border-b border-[var(--border)]">
        {/* Ambient background glow */}

        <div className="max-w-6xl mx-auto text-center space-y-4">
          <FadeIn>
            <h1 className="text-4xl sm:text-5xl lg:text-6xl font-bold text-[var(--text)] max-w-3xl mx-auto leading-tight">
              The <span>Repsi Blog</span> for Fitness Leaders
            </h1>
            <p className="text-base sm:text-lg text-[var(--text-secondary)] max-w-2xl mx-auto pt-2">
              Data-backed growth strategies, WhatsApp automation playbooks, and modern software tactics to scale your gym profitably.
            </p>
          </FadeIn>

          {/* Search bar */}
          <div className="pt-6 max-w-xl mx-auto">
            <div className="relative">
              <Search className="absolute left-4 top-1/2 -translate-y-1/2 w-4 h-4 text-[var(--text)]0" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search topic clusters: WhatsApp, Retention, Software, UPI..."
                className="w-full h-12 pl-11 pr-4 bg-[var(--surface)] border border-[var(--border)] rounded-xl text-sm text-[var(--text)] placeholder:text-[var(--text-secondary)] focus:outline-none focus:ring-2 focus:ring-[var(--ring)]/50 focus:border-transparent transition-all"
              />
              {searchQuery && (
                <button
                  onClick={() => setSearchQuery("")}
                  className="absolute right-3.5 top-1/2 -translate-y-1/2 text-xs text-[var(--text)]0 hover:text-[var(--text-secondary)] px-1.5 py-0.5"
                >
                  Clear
                </button>
              )}
            </div>
          </div>

          {/* Topic Cluster Pills */}
          <div className="flex items-center justify-center flex-wrap gap-2 pt-4">
            {TOPIC_CLUSTERS.map((topic) => {
              const active = selectedCategory.toLowerCase() === topic.toLowerCase();
              return (
                <button
                  key={topic}
                  onClick={() => setSelectedCategory(topic)}
                  className={`px-3.5 py-1.5 rounded-lg text-xs font-semibold transition-all cursor-pointer ${
                    active
                      ? "bg-[var(--primary)] text-[var(--primary-foreground)] "
                      : "bg-[var(--surface)] text-[var(--text-secondary)] border border-[var(--border)] hover:bg-[var(--teal-soft)] hover:text-[var(--text)]"
                  }`}
                >
                  {topic}
                </button>
              );
            })}
          </div>
        </div>
      </section>

      {/* Main Content Area */}
      <main className="flex-1 max-w-6xl mx-auto w-full px-4 sm:px-6 lg:px-8 py-12 space-y-14">
        {/* Featured Post (Only show on default filter) */}
        {selectedCategory === "All Topics" && !searchQuery && featuredPost && (
          <section className="space-y-4">
            <div className="flex items-center gap-2 text-xs font-bold text-[var(--primary-dark)]">
              <span className="w-2 h-2 rounded-full bg-[var(--primary)] animate-pulse" />
              <span>Featured Publication</span>
            </div>

            <Link
              href={`/blog/${featuredPost.slug}`}
              className="group block relative rounded-2xl border border-[var(--border)] bg-[var(--surface)] overflow-hidden hover:border-transparent transition-all duration-300 hover:shadow-[var(--primary)]/10"
            >
              <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-center">
                <div className="lg:col-span-7 p-6 sm:p-8 lg:p-10 space-y-4">
                  <div className="flex items-center gap-3">
                    <span className="px-3 py-1 rounded-md bg-[var(--primary-soft)] text-[var(--primary-dark)] text-xs font-bold uppercase">
                      {featuredPost.category}
                    </span>
                    <span className="flex items-center gap-1.5 text-xs text-[var(--text-secondary)]">
                      <Clock className="w-3.5 h-3.5" />
                      {featuredPost.readTime}
                    </span>
                  </div>

                  <h2 className="text-2xl sm:text-3xl font-bold text-[var(--text)] group-hover:text-[var(--primary-dark)] transition-colors leading-snug">
                    {featuredPost.title}
                  </h2>

                  <p className="text-sm sm:text-base text-[var(--text-secondary)] line-clamp-3 leading-relaxed">
                    {featuredPost.summary}
                  </p>

                  <div className="pt-4 flex items-center justify-between border-t border-[var(--border)]">
                    <div className="flex items-center gap-3">
                      <div className="w-8 h-8 rounded-full overflow-hidden bg-[var(--teal-soft)] border border-[var(--border)]">
                        <img
                          src={featuredPost.author.avatar}
                          alt={featuredPost.author.name}
                          className="w-full h-full object-cover"
                        />
                      </div>
                      <div>
                        <div className="text-xs font-semibold text-[var(--text)]">{featuredPost.author.name}</div>
                        <div className="text-xs text-[var(--text)]0">{featuredPost.publishDate}</div>
                      </div>
                    </div>

                    <div className="inline-flex items-center gap-1.5 text-xs font-bold text-[var(--primary-dark)] group-hover:translate-x-1 transition-transform">
                      <span>Read Article</span>
                      <ArrowRight className="w-4 h-4" />
                    </div>
                  </div>
                </div>

                <div className="lg:col-span-5 h-64 sm:h-80 lg:h-full relative overflow-hidden">
                  <img
                    src={featuredPost.featuredImage}
                    alt={featuredPost.title}
                    className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-500"
                  />
                  <div className="absolute inset-0 bg-[var(--surface)] lg:bg-[var(--surface)] " />
                </div>
              </div>
            </Link>
          </section>
        )}

        {/* Blog Posts Grid */}
        <section className="space-y-6">
          <div className="flex items-center justify-between border-b border-[var(--border)] pb-3">
            <h3 className="text-lg font-bold text-[var(--text)] flex items-center gap-2">
              <BookOpen className="w-5 h-5 text-[var(--primary-dark)]" />
              <span>Articles & Guides ({filteredBlogs.length})</span>
            </h3>
            <span className="text-xs text-[var(--text)]0">Updated weekly</span>
          </div>

          {filteredBlogs.length === 0 ? (
            <div className="text-center py-16 bg-[var(--surface)] rounded-2xl border border-[var(--border)] p-8">
              <p className="text-[var(--text-secondary)] text-sm">No articles matched your filter.</p>
              <button
                onClick={() => {
                  setSelectedCategory("All Topics");
                  setSearchQuery("");
                }}
                className="mt-4 px-4 py-2 rounded-lg bg-[var(--primary)] text-[var(--primary-foreground)] text-xs font-semibold hover:bg-[var(--primary-hover)]"
              >
                Reset Filters
              </button>
            </div>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
              {remainingPosts.map((post) => (
                <Link
                  key={post.id}
                  href={`/blog/${post.slug}`}
                  className="group flex flex-col rounded-xl border border-[var(--border)] bg-[var(--surface)] hover:bg-[var(--teal-soft)] hover:border-transparent transition-all duration-200 overflow-hidden hover:shadow-[var(--primary)]/5"
                >
                  <div className="h-48 w-full relative overflow-hidden bg-[var(--teal-soft)]">
                    <img
                      src={post.featuredImage}
                      alt={post.title}
                      className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-300"
                    />
                    <div className="absolute top-3 left-3">
                      <span className="px-2.5 py-1 rounded-md bg-black/70 text-[var(--primary-dark)] border border-[var(--border)] text-xs font-bold">
                        {post.category}
                      </span>
                    </div>
                  </div>

                  <div className="p-5 flex-1 flex flex-col justify-between space-y-4">
                    <div className="space-y-2">
                      <div className="flex items-center gap-2 text-xs text-[var(--text-secondary)]">
                        <span>{post.publishDate}</span>
                        <span>•</span>
                        <span className="flex items-center gap-1">
                          <Clock className="w-3 h-3 text-[var(--text)]0" />
                          {post.readTime}
                        </span>
                      </div>

                      <h4 className="text-base font-bold text-[var(--text)] group-hover:text-[var(--primary-dark)] transition-colors leading-snug line-clamp-2">
                        {post.title}
                      </h4>

                      <p className="text-xs text-[var(--text-secondary)] line-clamp-2 leading-relaxed">
                        {post.summary}
                      </p>
                    </div>

                    <div className="pt-3 border-t border-[var(--border)] flex items-center justify-between text-xs">
                      <div className="flex items-center gap-2">
                        <Tag className="w-3 h-3 text-[var(--primary-dark)]/70" />
                        <span className="text-xs text-[var(--text-secondary)]">{post.tags[0]}</span>
                      </div>
                      <span className="text-[var(--primary-dark)] font-semibold group-hover:translate-x-0.5 transition-transform inline-flex items-center gap-1">
                        Read
                      </span>
                    </div>
                  </div>
                </Link>
              ))}
            </div>
          )}
        </section>

        {/* CTA Growth Box */}
        <section className="rounded-2xl border border-transparent bg-[var(--surface)] p-8 sm:p-10 relative overflow-hidden">
          <div className="max-w-2xl space-y-3 relative z-10">
            <span className="px-3 py-1 rounded-lg bg-[var(--primary-soft)] text-[var(--primary-dark)] text-xs font-bold">
              Supercharge Your Gym Operations
            </span>
            <h3 className="text-2xl sm:text-3xl font-bold text-[var(--text)]">
              Ready to automate attendance, billing, and member renewals?
            </h3>
            <p className="text-sm text-[var(--text-secondary)]">
              Try Repsi with your own gym for 14 days. No card needed.
            </p>
            <div className="pt-2 flex flex-wrap gap-4">
              <Link
                href="/signup"
                className="inline-flex items-center gap-2 px-5 py-2.5 rounded-lg bg-[var(--primary)] hover:bg-[var(--primary-hover)] text-[var(--primary-foreground)] font-bold text-xs transition-all"
              >
                <span>Start with Repsi</span>
                <ArrowRight className="w-3.5 h-3.5" />
              </Link>
              <Link
                href="/partners"
                className="inline-flex items-center gap-2 px-5 py-2.5 rounded-lg bg-[var(--teal-soft)] hover:bg-[var(--teal-soft)] text-[var(--text)] font-semibold text-xs border border-[var(--border)] transition-all"
              >
                <span>Join Partner Program</span>
              </Link>
            </div>
          </div>
        </section>
      </main>

      <MarketingFooter />
    </div>
  );
}
