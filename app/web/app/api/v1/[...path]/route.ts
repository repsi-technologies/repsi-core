import { NextRequest, NextResponse } from "next/server";

// Local development talks to a local API unless REMOTE_API_URL says otherwise, so a dev
// machine never writes to production by accident.
const REMOTE_API_BASE =
  process.env.REMOTE_API_URL ||
  (process.env.NODE_ENV === "production" ? "https://api.repsi.app/api/v1" : "http://127.0.0.1:8000/api/v1");

async function proxyRequest(
  req: NextRequest,
  props: { params: Promise<{ path: string[] }> }
) {
  const { path } = await props.params;
  const pathStr = Array.isArray(path) ? path.join("/") : (path || "");
  const search = req.nextUrl.search;
  const targetUrl = `${REMOTE_API_BASE}/${pathStr}${search}`;

  const headers = new Headers(req.headers);
  headers.set("host", new URL(REMOTE_API_BASE).host);
  headers.set("origin", "https://repsi.app");
  headers.set("referer", "https://repsi.app/");

  // Remove client host/length/encoding headers that should be renegotiated by fetch
  headers.delete("content-length");
  headers.delete("connection");
  headers.delete("accept-encoding");

  const body =
    req.method !== "GET" && req.method !== "HEAD"
      ? await req.arrayBuffer()
      : undefined;

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 15000);

  try {
    // Next drops trailing slashes, so FastAPI answers 307/308 to add them back. Follow those
    // ourselves with a fresh copy of the body: fetch's own redirect handling cannot re-send an
    // ArrayBuffer it has already consumed ("detached ArrayBuffer").
    let url = targetUrl;
    let res: Response;
    for (let hop = 0; ; hop++) {
      res = await fetch(url, {
        method: req.method,
        headers,
        body: body ? body.slice(0) : undefined,
        cache: "no-store",
        redirect: "manual",
        signal: controller.signal,
      });
      const location = res.headers.get("location");
      if (hop < 3 && (res.status === 307 || res.status === 308) && location) {
        const next = new URL(location, url);
        if (next.origin === new URL(REMOTE_API_BASE).origin) {
          url = next.toString();
          continue;
        }
      }
      break;
    }

    const responseHeaders = new Headers(res.headers);
    responseHeaders.delete("content-encoding");
    responseHeaders.delete("content-length");
    responseHeaders.delete("transfer-encoding");
    responseHeaders.delete("connection");
    responseHeaders.set("Access-Control-Allow-Origin", "*");
    responseHeaders.set("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, PATCH, OPTIONS");
    responseHeaders.set("Access-Control-Allow-Headers", "*");

    return new NextResponse(res.body, {
      status: res.status,
      statusText: res.statusText,
      headers: responseHeaders,
    });
  } catch (err: any) {
    if (err?.name === "AbortError") {
      return NextResponse.json(
        { detail: "The server took too long to respond. Please try again." },
        { status: 504 }
      );
    }
    console.error("API Proxy error to", targetUrl, err);
    return NextResponse.json(
      { detail: `API Proxy failed: ${err.message}` },
      { status: 502 }
    );
  } finally {
    clearTimeout(timeout);
  }
}

export const GET = proxyRequest;
export const POST = proxyRequest;
export const PUT = proxyRequest;
export const DELETE = proxyRequest;
export const PATCH = proxyRequest;

export async function OPTIONS() {
  return new NextResponse(null, {
    status: 200,
    headers: {
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, PATCH, OPTIONS",
      "Access-Control-Allow-Headers": "*",
    },
  });
}
