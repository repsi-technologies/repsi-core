"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { Check, Delete, Hand, Loader2, LogOut, Maximize, TabletSmartphone } from "lucide-react";
import { API_BASE } from "@/lib/api-base";
import { cn, getInitials } from "@/lib/utils";

const KEY = "repsi_kiosk_token";
const DIGITS = ["1", "2", "3", "4", "5", "6", "7", "8", "9"];
/** How long a result stays up before the next person gets a clean screen. */
const RESET_MS = 5000;

interface KioskInfo { gym_name: string; logo_url?: string | null; kiosk_name: string; country_code: string; timezone?: string | null }
interface KioskResult {
  result: "checked_in" | "already_in" | "checked_out" | "not_in" | "see_front_desk";
  message: string; first_name?: string | null; photo_url?: string | null; time?: string | null;
}
type Screen = { kind: "pad" } | { kind: "result"; data: KioskResult } | { kind: "problem"; message: string };

class KioskError extends Error {
  constructor(message: string, readonly status: number) { super(message); }
}

async function kioskFetch<T>(token: string, path: string, body?: unknown): Promise<T> {
  let res: Response;
  try {
    res = await fetch(`${API_BASE}/kiosk${path}`, {
      method: body ? "POST" : "GET",
      headers: { "X-Kiosk-Token": token, ...(body ? { "Content-Type": "application/json" } : {}) },
      body: body ? JSON.stringify(body) : undefined,
      cache: "no-store",
    });
  } catch {
    throw new KioskError("No internet connection. Please see the front desk.", 0);
  }
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new KioskError(typeof data.detail === "string" ? data.detail : "Please see the front desk.", res.status);
  return data as T;
}

const ACCEPTED = new Set(["checked_in", "checked_out", "already_in"]);
const HEADLINE: Record<KioskResult["result"], string> = {
  checked_in: "Checked in", already_in: "Already in", checked_out: "Checked out", not_in: "Not checked in", see_front_desk: "See the front desk",
};

/** The tablet at the gym entrance: a member types their mobile number and is checked in. No staff login on the device. */
export function KioskScreen() {
  const [token, setToken] = useState<string | null | undefined>(undefined); // undefined = still reading this device
  const [info, setInfo] = useState<KioskInfo | null>(null);
  const [offline, setOffline] = useState<string | null>(null);
  const [digits, setDigits] = useState("");
  const [leaving, setLeaving] = useState(false);
  const [busy, setBusy] = useState(false);
  const [screen, setScreen] = useState<Screen>({ kind: "pad" });
  const [clock, setClock] = useState("");
  const inFlight = useRef(false);

  const forget = useCallback(() => {
    localStorage.removeItem(KEY);
    setToken(null);
    setInfo(null);
  }, []);

  // The key arrives in the #fragment, which browsers never send to a server; keep it and clean the address bar.
  useEffect(() => {
    const fromLink = window.location.hash.slice(1);
    if (fromLink) {
      localStorage.setItem(KEY, fromLink);
      history.replaceState(null, "", window.location.pathname);
    }
    setToken(fromLink || localStorage.getItem(KEY));
  }, []);

  useEffect(() => {
    if (!token) return;
    let stop = false;
    const load = () => kioskFetch<KioskInfo>(token, "")
      .then((d) => { if (!stop) { setInfo(d); setOffline(null); } })
      .catch((e: KioskError) => { if (stop) return; if (e.status === 401) forget(); else setOffline(e.message); });
    load();
    const timer = setInterval(load, 60_000); // notices a removed tablet, or the internet coming back
    return () => { stop = true; clearInterval(timer); };
  }, [token, forget]);

  useEffect(() => {
    const tick = () => setClock(new Date().toLocaleTimeString("en-IN", {
      hour: "numeric", minute: "2-digit", ...(info?.timezone ? { timeZone: info.timezone } : {}),
    }));
    tick();
    const timer = setInterval(tick, 10_000);
    return () => clearInterval(timer);
  }, [info?.timezone]);

  // Keep the screen awake while the page is showing, where the browser allows it.
  useEffect(() => {
    let lock: { release: () => Promise<void> } | null = null;
    const hold = async () => {
      if (document.visibilityState !== "visible") return;
      try { lock = await navigator.wakeLock?.request("screen"); } catch { /* battery saver: the tablet's own setting applies */ }
    };
    hold();
    document.addEventListener("visibilitychange", hold);
    return () => { document.removeEventListener("visibilitychange", hold); lock?.release().catch(() => {}); };
  }, []);

  const reset = useCallback(() => { setScreen({ kind: "pad" }); setDigits(""); setLeaving(false); }, []);

  useEffect(() => {
    if (screen.kind === "pad") return;
    const timer = setTimeout(reset, RESET_MS);
    return () => clearTimeout(timer);
  }, [screen, reset]);

  // Someone who walks off half way must not leave their number on the screen.
  useEffect(() => {
    if (!digits || screen.kind !== "pad" || busy) return;
    const timer = setTimeout(reset, 20_000);
    return () => clearTimeout(timer);
  }, [digits, screen, busy, reset]);

  const min = info?.country_code === "IN" ? 10 : 6;
  const press = useCallback((d: string) => setDigits((v) => (v.length < 15 ? v + d : v)), []);

  const submit = useCallback(async () => {
    if (!token || inFlight.current || digits.length < min) return;
    inFlight.current = true;
    setBusy(true);
    try {
      setScreen({ kind: "result", data: await kioskFetch<KioskResult>(token, leaving ? "/check-out" : "/check-in", { phone: digits }) });
    } catch (e) {
      const err = e as KioskError;
      if (err.status === 401) forget();
      else setScreen({ kind: "problem", message: err.message });
    } finally {
      inFlight.current = false;
      setBusy(false);
    }
  }, [token, digits, min, leaving, forget]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (screen.kind !== "pad") { if (e.key === "Enter" || e.key === "Escape") reset(); return; }
      if (/^\d$/.test(e.key)) press(e.key);
      else if (e.key === "Backspace") setDigits((v) => v.slice(0, -1));
      else if (e.key === "Enter") { e.preventDefault(); submit(); }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [screen.kind, press, submit, reset]);

  if (token === undefined || (token && !info && !offline)) {
    return <Frame><div className="flex flex-1 items-center justify-center" aria-busy="true"><Loader2 className="h-10 w-10 animate-spin" /></div></Frame>;
  }
  if (!token) {
    return (
      <Frame>
        <div className="m-auto max-w-md space-y-4 text-center">
          <TabletSmartphone className="mx-auto h-12 w-12 text-[#FF9A6E]" aria-hidden />
          <h1 className="font-display text-4xl">This tablet isn&apos;t set up</h1>
          <p className="text-lg text-white/70">In REPSI, open Attendance, then Check-in tablets, and add a tablet. Open the link it gives you on this device.</p>
        </div>
      </Frame>
    );
  }

  const done = screen.kind === "result" ? screen.data : null;

  return (
    <Frame>
      <header className="flex items-center justify-between gap-4">
        <div className="flex min-w-0 items-center gap-3">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          {info?.logo_url && <img src={info.logo_url} alt="" className="h-11 w-11 shrink-0 rounded-[14px] object-cover" />}
          <p className="font-display truncate text-2xl">{info?.gym_name}</p>
        </div>
        <div className="flex shrink-0 items-center gap-3">
          <p className="text-xl tabular-nums text-white/70">{clock}</p>
          <button type="button" aria-label="Full screen" className="p-3 text-white/70 outline-none hover:text-white focus-visible:ring-2 focus-visible:ring-[#FF6A2B]"
            onClick={() => (document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen()).catch(() => {})}>
            <Maximize className="h-5 w-5" />
          </button>
        </div>
      </header>

      {screen.kind === "pad" ? (
        <div className="m-auto grid w-full max-w-5xl items-center gap-x-16 gap-y-6 md:grid-cols-2">
          <div className="min-w-0 space-y-5">
            <h1 className="font-display text-5xl leading-[1.02] sm:text-6xl lg:text-7xl">
              {leaving ? "Heading out?" : "Ready to train?"}
            </h1>
            <p className="text-lg text-white/70">{leaving ? "Enter your mobile number to check out." : "Enter your mobile number to check in."}</p>
            <p aria-live="polite" aria-label="Mobile number"
              className={cn("h-16 truncate border-b-4 text-5xl font-semibold tabular-nums tracking-wider", digits ? "border-[#FF6A2B]" : "border-white/30 text-white/30")}>
              {digits ? digits.replace(/^(\d{5})(\d+)$/, "$1 $2") : "00000 00000"}
            </p>
            {offline && <p role="alert" className="text-base font-semibold text-[#FFD9C4]">{offline}</p>}
            <button type="button" onClick={() => { setLeaving((v) => !v); setDigits(""); }}
              className="inline-flex min-h-12 items-center gap-2 text-base text-white/70 underline underline-offset-4 outline-none hover:text-white focus-visible:ring-2 focus-visible:ring-[#FF6A2B]">
              <LogOut className="h-4 w-4" /> {leaving ? "Check in instead" : "Leaving? Check out"}
            </button>
          </div>

          <div className="grid grid-cols-3 gap-2 sm:gap-3">
            {DIGITS.map((d) => <PadKey key={d} onClick={() => press(d)}>{d}</PadKey>)}
            <PadKey onClick={() => setDigits((v) => v.slice(0, -1))} label="Delete the last digit"><Delete className="h-8 w-8" /></PadKey>
            <PadKey onClick={() => press("0")}>0</PadKey>
            <button type="button" disabled={digits.length < min || busy} onClick={submit}
              className="font-display flex h-[4.5rem] items-center justify-center rounded-[24px] bg-[#FF6A2B] text-2xl text-[#0F2B2D] outline-none transition-colors hover:bg-[#FF8350] focus-visible:ring-4 focus-visible:ring-white disabled:bg-white/10 disabled:text-white/30 lg:h-24">
              {busy ? <Loader2 className="h-7 w-7 animate-spin" aria-label="Checking" /> : leaving ? "Out" : "Go"}
            </button>
          </div>
        </div>
      ) : (
        <button type="button" onClick={reset} className="m-auto flex w-full max-w-4xl flex-col items-center gap-10 text-center outline-none md:flex-row md:text-left" aria-label="Back to the number pad">
          <div className="relative shrink-0">
            {done?.photo_url ? (
              /* eslint-disable-next-line @next/next/no-img-element */
              <img src={done.photo_url} alt="" className="h-60 w-60 rounded-full object-cover ring-8 ring-[#FF6A2B] sm:h-80 sm:w-80" />
            ) : (
              <div className="font-display flex h-60 w-60 items-center justify-center rounded-full bg-white/10 text-8xl uppercase sm:h-80 sm:w-80">
                {done?.first_name ? getInitials(done.first_name) : <Hand className="h-24 w-24" aria-hidden />}
              </div>
            )}
            {done && ACCEPTED.has(done.result) && (
              <span className="absolute bottom-1 right-1 rounded-full bg-[#FF6A2B] p-3 text-[#0F2B2D]"><Check className="h-9 w-9 stroke-[3]" aria-hidden /></span>
            )}
          </div>
          <div role="status" className="min-w-0 space-y-3">
            {done?.first_name && <p className="break-words text-3xl text-white/70">{done.first_name}</p>}
            <p className="font-display text-5xl leading-[1.02] sm:text-7xl">{done ? HEADLINE[done.result] : "Hold on"}</p>
            <p className="text-xl text-white/80">{done ? done.message : screen.kind === "problem" ? screen.message : null}</p>
            {done?.time && <p className="text-lg tabular-nums text-white/80">{done.time}</p>}
          </div>
        </button>
      )}
    </Frame>
  );
}

function Frame({ children }: { children: React.ReactNode }) {
  return <main className="flex min-h-dvh select-none flex-col gap-6 bg-[#0F4A4C] p-5 text-white sm:p-8">{children}</main>;
}

function PadKey({ children, onClick, label }: { children: React.ReactNode; onClick: () => void; label?: string }) {
  return (
    <button type="button" onClick={onClick} aria-label={label}
      className="flex h-[4.5rem] touch-manipulation items-center justify-center rounded-[24px] bg-white/10 text-4xl font-semibold tabular-nums outline-none transition-colors hover:bg-white/15 focus-visible:ring-4 focus-visible:ring-[#FF6A2B] active:bg-white active:text-[#0F3336] lg:h-24">
      {children}
    </button>
  );
}
