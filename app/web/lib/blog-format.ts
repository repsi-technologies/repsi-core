import { API_BASE } from "@/lib/api-base";

/** The same text on the server and in the browser, whatever their time zones. */
export const formatDate = (iso: string) =>
  new Date(iso).toLocaleDateString("en-IN", { day: "numeric", month: "long", year: "numeric", timeZone: "Asia/Kolkata" });

/** Uploaded pictures are stored as an API path; anything else is already a full https address. */
export const pictureUrl = (url: string) => {
  // A page made by a server with its own API (local copies, tests) keeps the path: the site's own /api/v1 passes it on.
  if (!url.startsWith("/api/v1/") || (typeof window === "undefined" && process.env.REMOTE_API_URL)) return url;
  return `${API_BASE.replace(/\/api\/v1$/, "")}${url}`;
};
