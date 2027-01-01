"use client";

import { useMemo, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { ExternalLink, Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Cover } from "@/components/blog/cover";
import { sa } from "@/lib/superadmin-api";
import { Badge, DataTable, EmptyBlock, FilterBar, PageHeader, Tabs, TextInput, fmtDateTime, fmtNum, timeAgo, useAdmin, useAsync, type Tone } from "@/components/superadmin/kit";
import type { Post } from "./types";

const STATE: Record<Post["state"], { label: string; tone: Tone }> = {
  published: { label: "Live", tone: "success" }, scheduled: { label: "Scheduled", tone: "info" }, draft: { label: "Draft", tone: "warning" },
};
type Filter = "all" | Post["state"];

export default function BlogAdminPage() {
  const { can } = useAdmin();
  const router = useRouter();
  const posts = useAsync(() => sa.get<Post[]>("/superadmin/blog"), []);
  const [tab, setTab] = useState<Filter>("all");
  const [q, setQ] = useState("");
  const all = useMemo(() => posts.data ?? [], [posts.data]);
  const count = (s: Post["state"]) => all.filter((p) => p.state === s).length;
  const rows = useMemo(() => {
    const words = q.trim().toLowerCase();
    return all.filter((p) => (tab === "all" || p.state === tab) && (!words || `${p.title} ${p.category} ${p.tags.join(" ")}`.toLowerCase().includes(words)));
  }, [all, tab, q]);
  const write = can("content.write") && <Button size="sm" asChild><Link href="/superadmin/blog/new"><Plus /> Write a post</Link></Button>;

  return (
    <div>
      <PageHeader title="Blog" description="Posts you publish here show on repsi.app/blog straight away."
        actions={<><Button size="sm" variant="outline" asChild><a href="/blog" target="_blank" rel="noopener">Open the blog <ExternalLink /></a></Button>{write}</>} />
      {posts.data?.length === 0 ? (
        <EmptyBlock title="No posts yet" description="Write the first one. It stays a draft until you publish it." action={write || undefined} />
      ) : (
        <>
          <Tabs value={tab} onChange={setTab} tabs={[{ id: "all", label: "All", badge: all.length }, { id: "published", label: "Live", badge: count("published") }, { id: "scheduled", label: "Scheduled", badge: count("scheduled") }, { id: "draft", label: "Drafts", badge: count("draft") }]} />
          <FilterBar><TextInput type="search" aria-label="Search posts" placeholder="Search posts" value={q} onChange={(e) => setQ(e.target.value)} className="sm:w-72" /></FilterBar>
          <DataTable rows={posts.data && rows} loading={posts.loading} error={posts.error} onRetry={posts.reload} empty={{ title: "No posts match" }} onRowClick={(p) => router.push(`/superadmin/blog/${p.id}`)}
            columns={[
              { key: "title", header: "Post", render: (p: Post) => (
                <div className="flex items-center gap-3">
                  {p.cover_url ? <Cover url={p.cover_url} title={p.title} className="h-10 w-16 shrink-0 rounded-md" /> : <div className="h-10 w-16 shrink-0 rounded-md bg-[var(--primary-soft)]" />}
                  <div className="min-w-0"><Link href={`/superadmin/blog/${p.id}`} onClick={(e) => e.stopPropagation()} className="line-clamp-1 font-medium hover:underline">{p.title}</Link><div className="text-xs text-[var(--text-muted)]">{p.category}</div></div>
                </div>) },
              { key: "state", header: "Status", render: (p: Post) => <Badge tone={STATE[p.state].tone}>{STATE[p.state].label}</Badge> },
              { key: "published_at", header: "Goes live", hideBelow: "md", render: (p: Post) => (p.state === "draft" ? "–" : fmtDateTime(p.published_at)) },
              { key: "views", header: "Reads", hideBelow: "sm", className: "tabular-nums", render: (p: Post) => fmtNum(p.views) },
              { key: "updated_at", header: "Edited", hideBelow: "lg", render: (p: Post) => timeAgo(p.updated_at) },
            ]} />
        </>
      )}
    </div>
  );
}
