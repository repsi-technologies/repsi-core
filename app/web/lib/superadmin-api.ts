/**
 * Typed client for the super admin control center. Every call goes to the real API with the signed-in
 * admin's token; the server decides what is allowed, so a 403 is shown to the admin, never hidden.
 */
import { API_BASE } from "@/lib/api-base";
import { getAuthCookie, refreshAccessToken } from "@/lib/auth";

export class SaError extends Error {
  status: number;
  headers: Headers;
  constructor(message: string, status: number, headers: Headers) {
    super(message);
    this.status = status;
    this.headers = headers;
  }
}

function token(): string | null {
  if (typeof window === "undefined") return null;
  return localStorage.getItem("repsi_auth_token") || getAuthCookie();
}

function detailToMessage(detail: unknown, fallback: string): string {
  if (typeof detail === "string") return detail;
  if (Array.isArray(detail)) {
    return detail
      .map((d) => {
        const loc = Array.isArray(d?.loc) ? d.loc.filter((x: string) => x !== "body").join(".") : "";
        return `${loc ? loc + ": " : ""}${d?.msg ?? "invalid"}`;
      })
      .join("; ");
  }
  if (detail && typeof detail === "object") {
    const o = detail as { message?: string; error?: string };
    return o.message || o.error || fallback;
  }
  return fallback;
}

export type SaResult<T> = { data: T; total: number | null; headers: Headers };

function qs(params?: Record<string, string | number | boolean | null | undefined>): string {
  if (!params) return "";
  const p = new URLSearchParams();
  for (const [k, v] of Object.entries(params)) {
    if (v === undefined || v === null || v === "" || v === "all") continue;
    p.set(k, String(v));
  }
  const s = p.toString();
  return s ? `?${s}` : "";
}

async function request<T>(method: string, path: string, body?: unknown, params?: Record<string, string | number | boolean | null | undefined>): Promise<SaResult<T>> {
  const form = body instanceof FormData; // the browser sets a form's own content type
  const send = () => {
    const t = token();
    return fetch(`${API_BASE}${path}${qs(params)}`, {
      method,
      headers: { ...(body !== undefined && !form ? { "Content-Type": "application/json" } : {}), ...(t ? { Authorization: `Bearer ${t}` } : {}) },
      body: form ? body : body !== undefined ? JSON.stringify(body) : undefined,
      cache: "no-store",
    });
  };
  let res = await send();
  // An expired access token is renewed once with the refresh token, like the rest of the web app.
  if (res.status === 401 && (await refreshAccessToken())) res = await send();
  if (res.status === 401 && typeof window !== "undefined" && !path.includes("/auth/login")) {
    // The shell sends the admin to sign in again, then back to this page.
    window.dispatchEvent(new CustomEvent("repsi:auth_expired"));
  }
  if (!res.ok) {
    let msg = `Request failed (${res.status})`;
    try {
      const j = await res.json();
      msg = detailToMessage(j?.detail, msg);
    } catch {
      /* non-JSON error body */
    }
    throw new SaError(msg, res.status, res.headers);
  }
  const total = res.headers.get("x-total-count");
  const data = res.status === 204 ? (null as T) : ((await res.json()) as T);
  return { data, total: total ? Number(total) : null, headers: res.headers };
}

export const sa = {
  get: async <T = any>(path: string, params?: Record<string, string | number | boolean | null | undefined>) => (await request<T>("GET", path, undefined, params)).data,
  page: <T = any>(path: string, params?: Record<string, string | number | boolean | null | undefined>) => request<T[]>("GET", path, undefined, params),
  post: async <T = any>(path: string, body: unknown = {}) => (await request<T>("POST", path, body)).data,
  put: async <T = any>(path: string, body: unknown = {}) => (await request<T>("PUT", path, body)).data,
  patch: async <T = any>(path: string, body: unknown = {}) => (await request<T>("PATCH", path, body)).data,
  del: async <T = any>(path: string, body?: unknown) => (await request<T>("DELETE", path, body)).data,
  upload: async <T = any>(path: string, file: File) => {
    const form = new FormData();
    form.append("file", file);
    return (await request<T>("POST", path, form)).data;
  },
  /** Downloads a CSV/Excel export through the authenticated API and saves it. */
  async download(path: string, params: Record<string, string | number | boolean | null | undefined>, filename: string) {
    const t = token();
    const res = await fetch(`${API_BASE}${path}${qs(params)}`, { headers: t ? { Authorization: `Bearer ${t}` } : {}, cache: "no-store" });
    if (!res.ok) {
      let msg = `Export failed (${res.status})`;
      try {
        msg = detailToMessage((await res.json())?.detail, msg);
      } catch {
        /* ignore */
      }
      throw new SaError(msg, res.status, res.headers);
    }
    const url = URL.createObjectURL(await res.blob());
    const a = document.createElement("a");
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
  },
};

export type AdminMe = { id: string; name: string; email: string; is_root: boolean; permissions: string[]; two_factor_enabled: boolean };
