"use client";

import { BlogMessage } from "@/components/blog/message";

export default function PostError() {
  return <BlogMessage title="We couldn't load this post just now" text="Please refresh in a minute, or look through the other posts." action={{ label: "See all posts", href: "/blog" }} />;
}
