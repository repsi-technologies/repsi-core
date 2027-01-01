import { BlogMessage } from "@/components/blog/message";

export default function PostNotFound() {
  return <BlogMessage title="This post isn't here" text="It may have been moved or taken down." action={{ label: "See all posts", href: "/blog" }} />;
}
