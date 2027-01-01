"use client";

import { use, useCallback, useEffect, useMemo, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { ArrowLeft, Bold, ExternalLink, Heading2, ImagePlus, Italic, Link2, List, ListOrdered, Quote, Trash2, Upload } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Cover } from "@/components/blog/cover";
import { Markdown } from "@/components/blog/markdown";
import { sa } from "@/lib/superadmin-api";
import { Badge, Card, ConfirmDialog, ErrorBlock, Field, SkeletonRows, Spinner, TextArea, TextInput, Toggle, fmtDateTime, fmtNum, toDate, useAdmin, useAsync, useToast } from "@/components/superadmin/kit";
import type { Post } from "../types";

type Draft = {
  title: string; slug: string; summary: string; body: string; category: string; tags: string; cover_url: string; author_name: string;
  seo_title: string; seo_description: string; later: boolean; when: string;
};
const BLANK: Draft = { title: "", slug: "", summary: "", body: "", category: "Gym business", tags: "", cover_url: "", author_name: "Repsi", seo_title: "", seo_description: "", later: false, when: "" };
const PICTURES = "image/png,image/jpeg,image/webp";

/** An API time as the value of a datetime-local box, in this computer's time zone. */
const toLocal = (iso: string | null) => {
  const d = toDate(iso);
  return d ? new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 16) : "";
};
const toDraft = (p: Post): Draft => ({
  title: p.title, slug: p.slug, summary: p.summary, body: p.body, category: p.category, tags: p.tags.join(", "), cover_url: p.cover_url ?? "",
  author_name: p.author_name, seo_title: p.seo_title ?? "", seo_description: p.seo_description ?? "",
  later: p.state === "scheduled", when: p.state === "scheduled" ? toLocal(p.published_at) : "",
});

export default function PostPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = use(params);
  const posts = useAsync(() => sa.get<Post[]>("/superadmin/blog"), []);
  const post = posts.data?.find((p) => p.id === id) ?? null;
  const categories = useMemo(() => Array.from(new Set((posts.data ?? []).map((p) => p.category))).sort(), [posts.data]);
  if (posts.error) return <ErrorBlock message={posts.error} onRetry={posts.reload} />;
  if (!posts.data) return <SkeletonRows rows={8} />;
  if (!post && id !== "new") return <ErrorBlock message="This post no longer exists." />;
  return <Editor key={id} initial={post} categories={categories} />;
}

function Editor({ initial, categories }: { initial: Post | null; categories: string[] }) {
  const { can } = useAdmin();
  const toast = useToast();
  const router = useRouter();
  const [post, setPost] = useState(initial);
  const [d, setD] = useState<Draft>(() => (initial ? toDraft(initial) : BLANK));
  const [saved, setSaved] = useState(d);
  const [busy, setBusy] = useState<"draft" | "live" | null>(null);
  const [error, setError] = useState("");
  const [ask, setAsk] = useState<"down" | "delete" | null>(null);
  const [view, setView] = useState<"write" | "preview">("write");
  const dirty = JSON.stringify(d) !== JSON.stringify(saved);
  const set = <K extends keyof Draft>(key: K, value: Draft[K]) => setD((x) => ({ ...x, [key]: value }));
  const canWrite = can("content.write");
  const live = post?.state === "published";

  useEffect(() => {
    if (!dirty) return;
    const warn = (e: BeforeUnloadEvent) => e.preventDefault();
    window.addEventListener("beforeunload", warn);
    return () => window.removeEventListener("beforeunload", warn);
  }, [dirty]);

  const save = useCallback(async (status: "draft" | "published") => {
    setError("");
    if (d.title.trim().length < 3) return setError("Give the post a title first.");
    if (status === "published" && d.later && !d.when) return setError("Choose the day and time it should go live.");
    const waiting = post?.published_at && (toDate(post.published_at)?.getTime() ?? 0) > Date.now();
    const published_at = d.later && d.when ? new Date(d.when).toISOString() : status === "published" && (waiting || !post?.published_at) ? new Date().toISOString() : null;
    setBusy(status === "draft" ? "draft" : "live");
    try {
      const body = {
        ...d, later: undefined, when: undefined, status, published_at, slug: d.slug.trim() || null, cover_url: d.cover_url || null,
        tags: d.tags.split(","), seo_title: d.seo_title || null, seo_description: d.seo_description || null,
      };
      const out = post ? await sa.put<Post>(`/superadmin/blog/${post.id}`, body) : await sa.post<Post>("/superadmin/blog", body);
      setPost(out);
      const next = toDraft(out);
      setD(next);
      setSaved(next);
      if (!post) window.history.replaceState(null, "", `/superadmin/blog/${out.id}`); // keeps the editor as it is
      toast.success(out.state === "published" ? "It's live on repsi.app" : out.state === "scheduled" ? `Goes live ${fmtDateTime(out.published_at)}` : "Draft saved");
    } catch (e) {
      setError(e instanceof Error ? e.message : "Could not save");
    } finally {
      setBusy(null);
    }
  }, [d, post, toast]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "s") {
        e.preventDefault();
        if (canWrite && !busy) void save(post?.status ?? "draft");
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [save, post, busy, canWrite]);

  const leave = () => { if (!dirty || window.confirm("Leave without saving your changes?")) router.push("/superadmin/blog"); };
  const address = d.slug || d.title.toLowerCase().normalize("NFKD").replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "") || "your-post";

  return (
    <fieldset disabled={!canWrite} className="min-w-0">
      <div className="sticky -top-4 z-20 -mx-4 -mt-4 mb-5 flex flex-wrap items-center gap-2 border-b border-[var(--border)] bg-[var(--surface)] px-4 py-3 sm:-top-6 sm:-mx-6 sm:-mt-6 sm:px-6 lg:-top-8 lg:-mx-8 lg:-mt-8 lg:px-8">
        <button type="button" onClick={leave} className="inline-flex items-center gap-1.5 text-sm font-medium text-[var(--text-secondary)] hover:text-[var(--text)]"><ArrowLeft className="h-4 w-4" /> Blog</button>
        <Badge tone={live ? "success" : post?.state === "scheduled" ? "info" : "warning"}>{live ? "Live" : post?.state === "scheduled" ? "Scheduled" : "Draft"}</Badge>
        <span className="text-xs text-[var(--text-muted)]" aria-live="polite">{dirty ? "Not saved yet" : post ? "Saved" : ""}</span>
        <div className="ml-auto flex flex-wrap items-center gap-2">
          {live && <Button size="sm" variant="outline" asChild><a href={`/blog/${post.slug}`} target="_blank" rel="noopener">View <ExternalLink /></a></Button>}
          {canWrite && (post?.status === "published" ? (
            <>
              <Button size="sm" variant="outline" onClick={() => setAsk("down")}>{live ? "Take down" : "Cancel schedule"}</Button>
              <Button size="sm" loading={busy === "live"} disabled={!dirty || !!busy} onClick={() => save("published")}>Save changes</Button>
            </>
          ) : (
            <>
              <Button size="sm" variant="outline" loading={busy === "draft"} disabled={!dirty || !!busy} onClick={() => save("draft")}>Save draft</Button>
              <Button size="sm" loading={busy === "live"} disabled={!!busy} onClick={() => save("published")}>{d.later ? "Schedule" : "Publish"}</Button>
            </>
          ))}
        </div>
      </div>
      {error && <p role="alert" className="mb-4 rounded-lg bg-[var(--error-soft)] p-3 text-sm text-[var(--error)]">{error}</p>}

      <div className="grid gap-5 xl:grid-cols-[minmax(0,1fr)_320px]">
        <div className="min-w-0 space-y-3">
          <input aria-label="Title" value={d.title} maxLength={160} onChange={(e) => set("title", e.target.value)} placeholder="Title"
            className="w-full border-0 bg-transparent px-0 text-3xl font-bold text-[var(--text)] placeholder:text-[var(--text-muted)] focus:outline-none" />
          <Body value={d.body} onChange={(v) => set("body", v)} view={view} setView={setView} />
        </div>

        <div className="space-y-4">
          <Card title="When">
            <div className="flex items-center justify-between gap-3 text-sm"><span>Publish later</span><Toggle label="Publish later" checked={d.later} disabled={!canWrite || live} onChange={(v) => set("later", v)} /></div>
            {d.later && <Field label="Goes live" className="mt-3" hint="In your own time zone."><TextInput type="datetime-local" value={d.when} onChange={(e) => set("when", e.target.value)} /></Field>}
            {post?.published_at && live && <p className="mt-2 text-xs text-[var(--text-muted)]">Live since {fmtDateTime(post.published_at)} · {fmtNum(post.views)} reads</p>}
          </Card>
          <Card title="Cover picture"><CoverPicker url={d.cover_url} title={d.title || "Your post"} onChange={(v) => set("cover_url", v)} /></Card>
          <Card title="About the post">
            <div className="space-y-3">
              <Field label="Summary" hint={`Shown in the list and when shared. ${d.summary.length}/400`}><TextArea value={d.summary} maxLength={400} onChange={(e) => set("summary", e.target.value)} /></Field>
              <Field label="Topic"><TextInput list="blog-topics" value={d.category} maxLength={60} onChange={(e) => set("category", e.target.value)} /></Field>
              <datalist id="blog-topics">{categories.map((c) => <option key={c} value={c} />)}</datalist>
              <Field label="Tags" hint="Separate with commas."><TextInput value={d.tags} onChange={(e) => set("tags", e.target.value)} /></Field>
              <Field label="Written by"><TextInput value={d.author_name} maxLength={120} onChange={(e) => set("author_name", e.target.value)} /></Field>
            </div>
          </Card>
          <Card title="On Google">
            <div className="mb-3 rounded-lg border border-[var(--border)] p-3">
              <p className="truncate text-xs text-[var(--text-muted)]">repsi.app › blog › {address}</p>
              <p className="line-clamp-1 text-base font-medium text-[var(--info)]">{d.seo_title || d.title || "Your title"}</p>
              <p className="line-clamp-2 text-xs text-[var(--text-secondary)]">{d.seo_description || d.summary || "Your summary"}</p>
            </div>
            <div className="space-y-3">
              <Field label="Web address" hint={live ? "Changing it breaks links people already shared." : "Left empty, it's made from the title."}><TextInput value={d.slug} maxLength={120} placeholder={address} onChange={(e) => set("slug", e.target.value.toLowerCase().replace(/\s+/g, "-"))} /></Field>
              <Field label="Title on Google (optional)"><TextInput value={d.seo_title} maxLength={160} onChange={(e) => set("seo_title", e.target.value)} /></Field>
              <Field label="Text on Google (optional)"><TextArea value={d.seo_description} maxLength={320} className="min-h-[64px]" onChange={(e) => set("seo_description", e.target.value)} /></Field>
            </div>
          </Card>
          {post && post.status === "draft" && canWrite && <Button variant="outline" size="sm" className="w-full text-[var(--error)]" onClick={() => setAsk("delete")}><Trash2 /> Delete this draft</Button>}
        </div>
      </div>

      <ConfirmDialog open={ask === "down"} onClose={() => setAsk(null)} title={live ? "Take this post down?" : "Cancel the schedule?"} confirmLabel={live ? "Take down" : "Cancel schedule"}
        description={live ? "It leaves repsi.app at once and becomes a draft, so you can publish it again." : "The post becomes a draft."} onConfirm={() => save("draft")} />
      <ConfirmDialog open={ask === "delete"} onClose={() => setAsk(null)} destructive title="Delete this draft?" confirmLabel="Delete" description="This can't be undone."
        onConfirm={async () => { await sa.del(`/superadmin/blog/${post!.id}`); toast.success("Draft deleted"); router.push("/superadmin/blog"); }} />
    </fieldset>
  );
}

type Tool = { label: string; icon: React.ComponentType<{ className?: string }>; run: (selected: string) => { text: string; from: number; to: number } };
const wrap = (mark: string, sample: string) => (s: string) => ({ text: `${mark}${s || sample}${mark}`, from: mark.length, to: mark.length + (s || sample).length });
const lines = (mark: (n: number) => string, sample: string) => (s: string) => {
  const text = (s || sample).split("\n").map((l, n) => mark(n) + l).join("\n");
  return { text, from: s ? 0 : mark(0).length, to: text.length };
};
const TOOLS: Tool[] = [
  { label: "Heading", icon: Heading2, run: lines(() => "## ", "Heading") },
  { label: "Bold", icon: Bold, run: wrap("**", "bold text") },
  { label: "Italic", icon: Italic, run: wrap("*", "italic text") },
  { label: "List", icon: List, run: lines(() => "- ", "First point") },
  { label: "Numbered list", icon: ListOrdered, run: lines((n) => `${n + 1}. `, "First step") },
  { label: "Quote", icon: Quote, run: lines(() => "> ", "Quote") },
  { label: "Link", icon: Link2, run: (s) => ({ text: `[${s || "link text"}](https://)`, from: (s || "link text").length + 3, to: (s || "link text").length + 11 }) },
];

function Body({ value, onChange, view, setView }: { value: string; onChange: (v: string) => void; view: "write" | "preview"; setView: (v: "write" | "preview") => void }) {
  const ref = useRef<HTMLTextAreaElement>(null);
  /** Puts text where the cursor is, in a way the browser's own undo (Ctrl+Z) can take back. */
  const put = (text: string, from?: number, to?: number) => {
    const el = ref.current;
    if (!el) return;
    el.focus();
    const at = el.selectionStart;
    const select = () => { if (from !== undefined) el.setSelectionRange(at + from, at + (to ?? from)); };
    // Selected at once, so the next key already replaces the sample text. The fallback has to wait for React.
    if (document.execCommand("insertText", false, text)) return select();
    onChange(value.slice(0, at) + text + value.slice(el.selectionEnd));
    requestAnimationFrame(select);
  };
  const picture = useUpload((url, name) => put(`\n\n![${name}](${url})\n\n`));
  const use = (tool: Tool) => {
    const el = ref.current;
    if (!el) return;
    const out = tool.run(el.value.slice(el.selectionStart, el.selectionEnd));
    put(out.text, out.from, out.to);
  };
  const words = value.trim() ? value.trim().split(/\s+/).length : 0;
  const tab = (v: "write" | "preview", label: string) => (
    <button type="button" aria-pressed={view === v} onClick={() => setView(v)} className={`min-h-8 rounded-md px-3 text-xs font-medium ${view === v ? "bg-[var(--surface)] text-[var(--text)] shadow-sm" : "text-[var(--text-secondary)]"}`}>{label}</button>
  );
  return (
    <div className="overflow-hidden rounded-lg border border-[var(--border)]">
      <div className="flex flex-wrap items-center gap-1 border-b border-[var(--border)] bg-[var(--surface-secondary)] p-1.5">
        {view === "write" && (
          <>
            {TOOLS.map((t) => <button key={t.label} type="button" title={t.label} aria-label={t.label} onMouseDown={(e) => e.preventDefault()} onClick={() => use(t)} className="rounded-md p-2 text-[var(--text-secondary)] hover:bg-[var(--surface)] hover:text-[var(--text)]"><t.icon className="h-4 w-4" /></button>)}
            <button type="button" title="Picture" aria-label="Picture" disabled={picture.busy} onClick={picture.choose} className="rounded-md p-2 text-[var(--text-secondary)] hover:bg-[var(--surface)] hover:text-[var(--text)]">{picture.busy ? <Spinner /> : <ImagePlus className="h-4 w-4" />}</button>
            {picture.input}
          </>
        )}
        <div className="ml-auto flex rounded-lg bg-[var(--surface-tertiary,var(--border))] p-0.5">{tab("write", "Write")}{tab("preview", "Preview")}</div>
      </div>
      {view === "write"
        ? <textarea ref={ref} aria-label="Post" value={value} maxLength={100000} onChange={(e) => onChange(e.target.value)} placeholder="Write here. Leave an empty line between paragraphs."
            className="block min-h-[60vh] w-full resize-y bg-[var(--surface)] p-4 text-base leading-relaxed text-[var(--text)] placeholder:text-[var(--text-muted)] focus:outline-none" />
        : <div className="min-h-[60vh] bg-[var(--surface)] p-4 sm:p-6">{value.trim() ? <Markdown text={value} /> : <p className="text-sm text-[var(--text-muted)]">Nothing written yet.</p>}</div>}
      <p className="border-t border-[var(--border)] px-4 py-2 text-xs text-[var(--text-muted)]">{fmtNum(words)} words · {Math.max(1, Math.round(words / 200))} min read</p>
    </div>
  );
}

function CoverPicker({ url, title, onChange }: { url: string; title: string; onChange: (url: string) => void }) {
  const up = useUpload(onChange);
  return (
    <div className="space-y-3">
      <Cover url={url || null} title={title} className="aspect-[16/9] w-full rounded-lg" />
      <div className="flex gap-2">
        <Button type="button" size="sm" variant="outline" loading={up.busy} onClick={up.choose}><Upload /> {url ? "Change" : "Upload"}</Button>
        {url && <Button type="button" size="sm" variant="outline" onClick={() => onChange("")}>Remove</Button>}
      </div>
      {up.input}
      <p className="text-xs text-[var(--text-muted)]">PNG, JPG or WebP, up to 5 MB. Without one, the title is shown on orange.</p>
    </div>
  );
}

function useUpload(done: (url: string, name: string) => void) {
  const toast = useToast();
  const ref = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const pick = async (file?: File) => {
    if (!file) return;
    if (file.size > 5 * 1024 * 1024) return toast.error("The picture must be 5 MB or smaller.");
    setBusy(true);
    try {
      done((await sa.upload<{ url: string }>("/superadmin/blog/images", file)).url, file.name.replace(/\.\w+$/, "").replace(/[-_[\]()]+/g, " ").trim());
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Could not upload the picture");
    } finally {
      setBusy(false);
      if (ref.current) ref.current.value = "";
    }
  };
  return { busy, choose: () => ref.current?.click(), input: <input ref={ref} type="file" accept={PICTURES} className="hidden" aria-label="Choose a picture" onChange={(e) => void pick(e.target.files?.[0])} /> };
}
