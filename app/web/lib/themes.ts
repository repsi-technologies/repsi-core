/**
 * REPSI colour themes. Each id is also the class next-themes puts on <html>;
 * `dark` marks themes that should switch Tailwind's `dark:` variant on
 * (see the @custom-variant in globals.css).
 */
export const THEMES = [
  { id: "light", label: "Light", dark: false, swatch: ["#F5F5F5", "#111111", "#FF5A1F"] },
  { id: "gray", label: "Gray", dark: false, swatch: ["#DEDEDE", "#111111", "#FF5A1F"] },
  { id: "dark", label: "Dark", dark: true, swatch: ["#191919", "#FFFFFF", "#FF5A1F"] },
  { id: "midnight", label: "Midnight", dark: true, swatch: ["#000000", "#FFFFFF", "#FF5A1F"] },
] as const;

export type ThemeId = (typeof THEMES)[number]["id"];

export const THEME_IDS: string[] = THEMES.map((t) => t.id);

export const DARK_THEME_IDS: string[] = THEMES.filter((t) => t.dark).map((t) => t.id);

/** True when the resolved next-themes value renders on a dark background. */
export function isDarkTheme(theme: string | undefined | null): boolean {
  return Boolean(theme && DARK_THEME_IDS.includes(theme));
}
