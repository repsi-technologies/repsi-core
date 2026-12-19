import { type ClassValue, clsx } from "clsx";
import { twMerge } from "tailwind-merge";

/**
 * Merges Tailwind CSS class names, resolving conflicts intelligently.
 * Drop-in replacement for `classnames` / `clsx` that handles Tailwind specificity.
 */
export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

/**
 * Formats a number as Indian currency (INR).
 * e.g. 482500 → "₹4,82,500"
 */
const LOCALES: Record<string, string> = { en: "en-IN", ta: "ta-IN", ml: "ml-IN", hi: "hi-IN" };

/** Intl locale for the active UI language (set on <html lang> by lib/i18n), Latin digits; en-IN by default. */
export function appLocale(): string {
  if (typeof document === "undefined") return "en-IN";
  return `${LOCALES[document.documentElement.lang] || "en-IN"}-u-nu-latn`;
}

export function formatCurrency(value: number): string {
  return new Intl.NumberFormat(appLocale(), {
    style: "currency",
    currency: "INR",
    maximumFractionDigits: 0,
  }).format(value);
}

/**
 * Formats a number with Indian-style comma grouping.
 * e.g. 1284 → "1,284"
 */
export function formatNumber(value: number): string {
  return new Intl.NumberFormat(appLocale()).format(value);
}

/**
 * A time sent by the API. The server stores UTC and some endpoints leave the zone off
 * ("2026-10-24T07:15:00"), which browsers would read as local time. Date-only values are unchanged.
 */
export function apiDate(value: Date | string): Date {
  if (typeof value !== "string") return new Date(value);
  const noZone = value.length > 10 && value.includes("T") && !/(Z|[+-]\d{2}:?\d{2})$/i.test(value);
  return new Date(noZone ? `${value}Z` : value);
}

/**
 * Formats a Date or ISO string to a short date string.
 * e.g. "13 Sep 2026"
 */
export function formatDate(date: Date | string): string {
  return new Intl.DateTimeFormat(appLocale(), {
    day: "numeric",
    month: "short",
    year: "numeric",
  }).format(apiDate(date));
}

/**
 * Formats a Date or ISO string to a relative time string.
 * e.g. "2 hours ago", "yesterday"
 */
export function formatRelativeTime(date: Date | string): string {
  const now = new Date();
  const target = apiDate(date);
  const diffMs = now.getTime() - target.getTime();
  const diffSeconds = Math.floor(diffMs / 1000);
  const diffMinutes = Math.floor(diffSeconds / 60);
  const diffHours = Math.floor(diffMinutes / 60);
  const diffDays = Math.floor(diffHours / 24);

  if (diffSeconds < 60) return "just now";
  if (diffMinutes < 60) return `${diffMinutes}m ago`;
  if (diffHours < 24) return `${diffHours}h ago`;
  if (diffDays === 1) return "yesterday";
  if (diffDays < 7) return `${diffDays}d ago`;
  return formatDate(date);
}

/**
 * Clamps a number between min and max.
 */
export function clamp(value: number, min: number, max: number): number {
  return Math.min(Math.max(value, min), max);
}

/**
 * Returns initials from a full name (max 2 characters).
 * e.g. "Ravi Kumar" → "RK", "Priya" → "P"
 */
export function getInitials(name: string): string {
  return name
    .split(" ")
    .map((n) => n[0])
    .join("")
    .toUpperCase()
    .slice(0, 2);
}
