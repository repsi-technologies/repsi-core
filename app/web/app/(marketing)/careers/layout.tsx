import { constructMetadata } from "@/lib/seo";

export const metadata = constructMetadata({
  title: "Careers",
  description: "Tell us about yourself if you'd like to build software for gyms and studios with Repsi.",
  path: "/careers",
});

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
