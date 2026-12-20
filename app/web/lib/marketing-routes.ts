/** Public site pages (the app/(marketing) route group). They are always light, whatever theme the app uses. */
const SITE_PREFIXES = [
  "/about", "/blog", "/careers", "/changelog", "/cities", "/compare", "/contact", "/docs", "/download",
  "/downloads", "/features", "/gym-management-software-india", "/guides", "/help", "/how-it-works",
  "/integrations", "/partners", "/pricing", "/solutions", "/tour", "/use-cases",
];
// Also public, but the desktop app may open them: guides, and the legal pages linked from sign-in.
const OTHER_PUBLIC = ["/delete-account", "/owner", "/privacy", "/terms", "/trainer", "/user"];

export const LIGHT_ONLY_PREFIXES = [...SITE_PREFIXES, ...OTHER_PUBLIC];

const matches = (path: string, prefixes: string[]) => {
  const p = path.replace(/\/+$/, "") || "/";
  return p === "/" || prefixes.some((prefix) => p === prefix || p.startsWith(`${prefix}/`));
};

/** The pages the desktop app skips, because it opens on sign-in. */
export const isMarketingPath = (path: string) => matches(path, SITE_PREFIXES);
export const isLightOnlyPath = (path: string) => matches(path, LIGHT_ONLY_PREFIXES);
