import en from "./locales/en.json";
import type { LanguageCode } from "./languages";

export type { LanguageCode, LanguageMeta } from "./languages";
export { SUPPORTED_LANGUAGES } from "./languages";

/** English is the source catalogue; every other locale is checked against its keys (scripts/check-i18n.mjs). */
export type TranslationKey = keyof typeof en;

export const englishCatalogue: Record<string, string> = en;

/**
 * Loaded catalogues. Only English ships in the main bundle; the others (several hundred KB together)
 * are fetched the first time a visitor uses that language.
 */
export const translations: Partial<Record<LanguageCode, Record<string, string>>> = { en };

type CatalogueModule = Record<string, string> | { default: Record<string, string> };

const loaders: Record<Exclude<LanguageCode, "en">, () => Promise<CatalogueModule>> = {
  ta: () => import("./locales/ta.json"),
  ml: () => import("./locales/ml.json"),
  hi: () => import("./locales/hi.json"),
};

/** Makes `code`'s catalogue available to `translate`. Resolves at once when it is already loaded. */
export async function loadTranslations(code: LanguageCode): Promise<void> {
  if (translations[code] || code === "en") return;
  const mod = await loaders[code]();
  // Bundlers differ on whether a JSON module has a `default` export; accept both shapes.
  translations[code] = (typeof mod.default === "object" ? mod.default : mod) as Record<string, string>;
}
