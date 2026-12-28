/** Content is simply there. Sections no longer slide in as you scroll: each page has one moving moment at most. */
export function FadeIn({ children, className }: { children: React.ReactNode; delay?: number; direction?: "up" | "down" | "left" | "right" | "none"; className?: string }) {
  return <div className={className}>{children}</div>;
}
