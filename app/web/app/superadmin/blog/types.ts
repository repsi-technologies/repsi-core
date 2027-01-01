export type Post = {
  id: string; slug: string; title: string; summary: string; body: string; category: string; tags: string[]; cover_url: string | null;
  author_name: string; status: "draft" | "published"; state: "draft" | "scheduled" | "published"; published_at: string | null;
  seo_title: string | null; seo_description: string | null; views: number; read_minutes: number; created_at: string; updated_at: string;
};
