"use client";

import { FormEvent, useCallback, useEffect, useRef, useState } from "react";
import { Footprints, MapPin, Pause, Play, ShieldOff, Square, Trash2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { personalApi, type PersonalActivity } from "@/lib/personal-api";

function haversineMeters(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const R = 6371000;
  const rad = (d: number) => (d * Math.PI) / 180;
  const dLat = rad(lat2 - lat1);
  const dLon = rad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(dLon / 2) ** 2;
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

export default function IndependentActivityPage() {
  const [activities, setActivities] = useState<PersonalActivity[]>([]);
  const [health, setHealth] = useState<{ today_steps: number; average_steps: number; total_distance_meters: number; days: { day: string; steps: number; source: string }[] } | null>(null);
  const [manualSteps, setManualSteps] = useState("");
  const [activityType, setActivityType] = useState<"walking" | "running" | "cycling">("walking");

  // Browser GPS tracking state
  const [recording, setRecording] = useState(false);
  const [paused, setPaused] = useState(false);
  const [seconds, setSeconds] = useState(0);
  const [distanceM, setDistanceM] = useState(0);
  const [routePts, setRoutePts] = useState<{ lat: number; lng: number; ts: string }[]>([]);
  const [gpsStatus, setGpsStatus] = useState("Ready");
  const watchIdRef = useRef<number | null>(null);
  const timerRef = useRef<ReturnType<typeof setInterval> | null>(null);

  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  const load = useCallback(async () => {
    setLoading(true);
    setError("");
    try {
      const [acts, h] = await Promise.all([personalApi.activities(90), personalApi.healthDaily(7)]);
      setActivities(acts);
      setHealth(h);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load();
    return () => {
      if (watchIdRef.current !== null && typeof navigator !== "undefined" && navigator.geolocation) {
        navigator.geolocation.clearWatch(watchIdRef.current);
      }
      if (timerRef.current) clearInterval(timerRef.current);
    };
  }, [load]);

  function startGps() {
    if (typeof navigator === "undefined" || !navigator.geolocation) {
      setError("Geolocation is not supported in this browser.");
      return;
    }
    setError("");
    setRecording(true);
    setPaused(false);
    setSeconds(0);
    setDistanceM(0);
    setRoutePts([]);
    setGpsStatus("Acquiring GPS…");

    timerRef.current = setInterval(() => {
      setSeconds((s) => s + 1);
    }, 1000);

    watchIdRef.current = navigator.geolocation.watchPosition(
      (pos) => {
        if (pos.coords.accuracy > 50) {
          setGpsStatus(`Weak signal (±${Math.round(pos.coords.accuracy)}m)`);
          return;
        }
        setGpsStatus(`GPS Locked (±${Math.round(pos.coords.accuracy)}m)`);
        const pt = { lat: pos.coords.latitude, lng: pos.coords.longitude, ts: new Date().toISOString() };
        setRoutePts((prev) => {
          if (prev.length > 0) {
            const last = prev[prev.length - 1];
            const seg = haversineMeters(last.lat, last.lng, pt.lat, pt.lng);
            if (seg >= 2 && seg < 150) {
              setDistanceM((d) => d + seg);
            }
          }
          return [...prev, pt];
        });
      },
      (err) => {
        setGpsStatus("GPS unavailable");
        setError(err.message || "Location permission denied.");
      },
      { enableHighAccuracy: true, maximumAge: 2000, timeout: 10000 },
    );
  }

  function togglePause() {
    if (paused) {
      timerRef.current = setInterval(() => setSeconds((s) => s + 1), 1000);
      setPaused(false);
      setGpsStatus("Resumed");
    } else {
      if (timerRef.current) clearInterval(timerRef.current);
      setPaused(true);
      setGpsStatus("Paused");
    }
  }

  async function finishGps() {
    if (watchIdRef.current !== null && navigator.geolocation) {
      navigator.geolocation.clearWatch(watchIdRef.current);
      watchIdRef.current = null;
    }
    if (timerRef.current) clearInterval(timerRef.current);
    setRecording(false);
    setPaused(false);
    setGpsStatus("Ready");

    if (seconds < 5 && distanceM < 10) return;
    try {
      const distKm = distanceM / 1000;
      const cal = Math.round(distKm > 0.05 ? distKm * 60 : (seconds / 3600) * 300);
      await personalApi.logActivity({
        activity_type: activityType,
        title: `Outdoor ${activityType[0].toUpperCase()}${activityType.slice(1)}`,
        duration_seconds: Math.max(10, seconds),
        distance_meters: Math.round(distanceM),
        calories_kcal: cal,
        is_private: true,
        metadata: routePts.length ? { route_points: routePts } : {},
      });
      setNotice("Outdoor activity saved to your private history.");
      await load();
    } catch (e) {
      setError((e as Error).message);
    }
  }

  async function saveSteps(e: FormEvent) {
    e.preventDefault();
    const n = Number(manualSteps);
    if (!Number.isFinite(n) || n <= 0) return;
    try {
      await personalApi.syncManualSteps(new Date().toISOString().slice(0, 10), Math.round(n));
      setManualSteps("");
      setNotice("Today's steps updated.");
      await load();
    } catch (err) {
      setError((err as Error).message);
    }
  }

  if (loading && !activities.length) {
    return <div className="h-64 animate-pulse rounded-xl bg-[var(--surface-secondary)]" aria-label="Loading activities" />;
  }

  const distKm = (distanceM / 1000).toFixed(2);
  const mins = Math.floor(seconds / 60).toString().padStart(2, "0");
  const secs = (seconds % 60).toString().padStart(2, "0");

  return (
    <div className="space-y-6">
      <header>
        <h1 className="text-2xl font-semibold text-[var(--text)] sm:text-3xl">Activity, GPS & Steps</h1>
        <p className="mt-1 text-sm text-[var(--text-secondary)]">Track outdoor walks and runs with private GPS routes or monitor daily steps.</p>
      </header>

      {error && <div role="alert" className="rounded-lg border border-[var(--error)] bg-[var(--error-soft)] p-3 text-sm text-[var(--error)]">{error}</div>}
      {notice && <p role="status" className="rounded-lg border border-[var(--success)] bg-[var(--success-soft)] p-3 text-sm text-[var(--success)]">{notice}</p>}

      <div className="grid gap-5 lg:grid-cols-2">
        <Card className="p-5 space-y-4">
          <div className="flex items-center justify-between">
            <h2 className="flex items-center gap-2 font-semibold text-[var(--text)]"><MapPin className="h-4 w-4 text-[var(--primary)]" aria-hidden="true" /> Live GPS Tracker</h2>
            <span className="rounded-full bg-[var(--surface-secondary)] px-2.5 py-0.5 text-xs font-medium text-[var(--text-secondary)]">{gpsStatus}</span>
          </div>
          {!recording && (
            <div className="flex gap-2">
              {(["walking", "running", "cycling"] as const).map((t) => (
                <button
                  key={t}
                  type="button"
                  onClick={() => setActivityType(t)}
                  className={`rounded-full border px-3 py-1.5 text-xs font-medium capitalize ${activityType === t ? "border-[var(--primary)] bg-[var(--primary-soft)] text-[var(--primary-dark)]" : "border-[var(--border)] text-[var(--text-secondary)]"}`}
                >
                  {t}
                </button>
              ))}
            </div>
          )}
          <div className="grid grid-cols-3 gap-3 rounded-lg border border-[var(--border)] bg-[var(--background)] p-4 text-center">
            <div>
              <p className="text-xs text-[var(--text-muted)]">Distance</p>
              <p className="text-xl font-semibold tabular-nums text-[var(--text)]">{distKm} km</p>
            </div>
            <div>
              <p className="text-xs text-[var(--text-muted)]">Duration</p>
              <p className="text-xl font-semibold tabular-nums text-[var(--text)]">{mins}:{secs}</p>
            </div>
            <div>
              <p className="text-xs text-[var(--text-muted)]">GPS Points</p>
              <p className="text-xl font-semibold tabular-nums text-[var(--text)]">{routePts.length}</p>
            </div>
          </div>
          <div className="flex gap-2">
            {!recording ? (
              <Button onClick={startGps}><Play className="h-4 w-4" aria-hidden="true" /> Start {activityType}</Button>
            ) : (
              <>
                <Button variant="outline" onClick={togglePause}>
                  {paused ? <Play className="h-4 w-4" aria-hidden="true" /> : <Pause className="h-4 w-4" aria-hidden="true" />}
                  {paused ? "Resume" : "Pause"}
                </Button>
                <Button onClick={() => void finishGps()}><Square className="h-4 w-4" aria-hidden="true" /> Finish & Save</Button>
              </>
            )}
          </div>
          <p className="text-xs text-[var(--text-muted)]">Privacy: Location is only collected while a session is active, and all routes default to private.</p>
        </Card>

        <Card className="p-5 space-y-4">
          <h2 className="flex items-center gap-2 font-semibold text-[var(--text)]"><Footprints className="h-4 w-4 text-[var(--primary)]" aria-hidden="true" /> Steps & Health Summary</h2>
          <div className="grid grid-cols-2 gap-3">
            <div className="rounded-lg border border-[var(--border)] p-3">
              <p className="text-xs text-[var(--text-muted)]">Today’s steps</p>
              <p className="mt-1 text-xl font-semibold tabular-nums text-[var(--text)]">{(health?.today_steps ?? 0).toLocaleString()}</p>
            </div>
            <div className="rounded-lg border border-[var(--border)] p-3">
              <p className="text-xs text-[var(--text-muted)]">7-day average</p>
              <p className="mt-1 text-xl font-semibold tabular-nums text-[var(--text)]">{(health?.average_steps ?? 0).toLocaleString()}</p>
            </div>
          </div>
          <form onSubmit={(e) => void saveSteps(e)} className="flex gap-2">
            <Input type="number" min={1} max={200000} placeholder="Update today's steps manually…" value={manualSteps} onChange={(e) => setManualSteps(e.target.value)} />
            <Button type="submit" variant="outline">Save</Button>
          </form>
        </Card>
      </div>

      <Card className="p-5">
        <h2 className="font-semibold text-[var(--text)]">Activity history</h2>
        {activities.length === 0 ? (
          <p className="mt-3 text-sm text-[var(--text-secondary)]">No activities logged yet.</p>
        ) : (
          <ul className="mt-3 divide-y divide-[var(--border)]">
            {activities.map((a) => {
              const hasRoute = Array.isArray((a.metadata as { route_points?: unknown[] } | undefined)?.route_points);
              return (
                <li key={a.id} className="flex flex-wrap items-center justify-between gap-3 py-3">
                  <div className="min-w-0">
                    <p className="truncate text-sm font-medium text-[var(--text)]">{a.title}</p>
                    <p className="text-xs capitalize text-[var(--text-muted)]">
                      {a.activity_type} · {a.performed_on} · {Math.round(a.duration_seconds / 60)} min
                      {a.distance_meters ? ` · ${(a.distance_meters / 1000).toFixed(2)} km` : ""}
                      {a.is_private !== false ? " · Private" : ""}
                    </p>
                  </div>
                  <div className="flex items-center gap-2">
                    {hasRoute && (
                      <Button size="sm" variant="outline" onClick={() => void personalApi.updateActivity(a.id, { clear_route: true }).then(load)}>
                        <ShieldOff className="h-3.5 w-3.5" aria-hidden="true" /> Strip route
                      </Button>
                    )}
                    <Button size="sm" variant="ghost" aria-label={`Delete ${a.title}`} onClick={() => void personalApi.deleteActivity(a.id).then(load)}>
                      <Trash2 className="h-4 w-4 text-[var(--error)]" />
                    </Button>
                  </div>
                </li>
              );
            })}
          </ul>
        )}
      </Card>
    </div>
  );
}
