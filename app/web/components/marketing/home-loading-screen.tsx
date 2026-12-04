"use client";

import React, { useCallback, useEffect, useRef, useState } from "react";
import { RepsiRLogo } from "@/components/ui/repsi-r-logo";
import { useTranslation } from "@/lib/i18n";

// Module-level flag persists across client-side route transitions, while resetting
// cleanly on initial page load and hard browser refreshes.
let hasShownHomeSplash = false;

/**
 * Premium Repsi Icon Loading Page for the marketing homepage.
 * Displays the animated REPSI "R" icon mark with Flame Orange slash and a
 * smooth progress indicator until the page finishes loading.
 */
export function HomeLoadingScreen() {
  const { t } = useTranslation();
  const [visible, setVisible] = useState(() => !hasShownHomeSplash);
  const [isExiting, setIsExiting] = useState(false);
  const [progress, setProgress] = useState(14);
  const readyRef = useRef(false);
  const timersRef = useRef<ReturnType<typeof setTimeout>[]>([]);

  const finishAndExit = useCallback(() => {
    if (readyRef.current && isExiting) return;
    readyRef.current = true;
    hasShownHomeSplash = true;
    setProgress(100);

    const holdTimer = setTimeout(() => {
      setIsExiting(true);
      const unmountTimer = setTimeout(() => {
        setVisible(false);
      }, 380);
      timersRef.current.push(unmountTimer);
    }, 180);

    timersRef.current.push(holdTimer);
  }, [isExiting]);

  useEffect(() => {
    if (hasShownHomeSplash) {
      setVisible(false);
      return;
    }

    const startTime = Date.now();
    let cancelled = false;

    const progressInterval = setInterval(() => {
      if (cancelled || readyRef.current) return;
      setProgress((prev) => {
        if (prev < 42) return prev + Math.floor(Math.random() * 9 + 7);
        if (prev < 74) return prev + Math.floor(Math.random() * 6 + 4);
        if (prev < 90) return prev + Math.floor(Math.random() * 3 + 2);
        if (prev < 95) return prev + 1;
        return prev;
      });
    }, 110);

    const triggerReady = () => {
      if (cancelled || readyRef.current) return;
      const elapsed = Date.now() - startTime;
      const minShowcaseMs = 820;
      const delay = Math.max(0, minShowcaseMs - elapsed);

      const tId = setTimeout(() => {
        if (cancelled) return;
        clearInterval(progressInterval);
        finishAndExit();
      }, delay);
      timersRef.current.push(tId);
    };

    const onReadyStateChange = () => {
      if (document.readyState === "complete") {
        triggerReady();
      }
    };

    if (typeof document !== "undefined") {
      if (document.readyState === "complete") {
        triggerReady();
      } else {
        window.addEventListener("load", triggerReady, { once: true });
        document.addEventListener("readystatechange", onReadyStateChange);
      }
    }

    const safetyTimer = setTimeout(() => {
      if (!readyRef.current) {
        triggerReady();
      }
    }, 2400);

    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        clearInterval(progressInterval);
        finishAndExit();
      }
    };
    window.addEventListener("keydown", onKeyDown);

    const timers = timersRef.current;
    return () => {
      cancelled = true;
      clearInterval(progressInterval);
      clearTimeout(safetyTimer);
      timers.forEach(clearTimeout);
      window.removeEventListener("load", triggerReady);
      document.removeEventListener("readystatechange", onReadyStateChange);
      window.removeEventListener("keydown", onKeyDown);
    };
  }, [finishAndExit]);

  if (!visible) return null;

  return (
    <div
      onClick={finishAndExit}
      title={t("ui.click_to_skip", "Click to skip")}
      role="status"
      aria-live="polite"
      aria-label={t("common.loadingApp", "Loading REPSI")}
      className={`fixed inset-0 z-[9999] flex flex-col items-center justify-center select-none cursor-pointer bg-[#FAF9F6] dark:bg-[#17191C] text-[#17191C] dark:text-[#FAF9F6] transition-all duration-400 ease-out ${
        isExiting ? "opacity-0 scale-[1.02] pointer-events-none" : "opacity-100 scale-100"
      }`}
    >
      {/* Subtle architectural dot backdrop */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 opacity-[0.35] dark:opacity-[0.18]"
        style={{
          backgroundImage:
            "radial-gradient(circle at 1px 1px, currentColor 1px, transparent 0)",
          backgroundSize: "24px 24px",
          maskImage: "radial-gradient(ellipse 60% 55% at 50% 50%, #000 10%, transparent 100%)",
          WebkitMaskImage:
            "radial-gradient(ellipse 60% 55% at 50% 50%, #000 10%, transparent 100%)",
        }}
      />

      {/* Ambient Flame Orange aura */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute w-72 h-72 rounded-full bg-[#E25822]/15 dark:bg-[#E25822]/20 blur-[90px]"
      />

      <div className="relative z-10 flex flex-col items-center px-6 text-center">
        {/* Elevated Repsi Icon Tile */}
        <div className="relative flex items-center justify-center w-28 h-28 sm:w-32 sm:h-32 rounded-[28px] bg-white dark:bg-[#24272B] border border-[#E4E2DC] dark:border-[#3A3F45] shadow-[0_24px_60px_-15px_rgba(23,25,28,0.12)] dark:shadow-[0_24px_60px_-15px_rgba(0,0,0,0.6)]">
          {/* Corner accent glow */}
          <div
            aria-hidden="true"
            className="absolute -inset-px rounded-[28px] bg-gradient-to-br from-[#E25822]/25 via-transparent to-transparent opacity-60 pointer-events-none"
          />
          <div className="relative z-10 flex items-center justify-center">
            <RepsiRLogo
              size={78}
              variant="light"
              animated
              priority
              className="dark:hidden"
            />
            <RepsiRLogo
              size={78}
              variant="dark"
              animated
              priority
              className="hidden dark:inline-flex"
            />
          </div>
        </div>

        {/* Minimal Wordmark & Tag */}
        <div className="mt-6 flex flex-col items-center animate-repsi-brand-reveal">
          <span className="font-heading font-extrabold text-base tracking-[0.34em] pl-[0.34em] text-[#17191C] dark:text-[#FAF9F6] uppercase">
            REPSI
          </span>
          <span className="mt-1.5 font-mono text-[10px] font-semibold tracking-[0.22em] pl-[0.22em] text-[#6B6F76] dark:text-[#A6A8AC] uppercase">
            {t("ui.gym_management_platform", "GYM MANAGEMENT PLATFORM")}
          </span>
        </div>

        {/* Sleek Progress Track */}
        <div className="mt-6 flex flex-col items-center gap-2 animate-repsi-indicator-reveal">
          <div className="w-44 sm:w-52 h-1.5 rounded-full overflow-hidden bg-[#E7E4DE] dark:bg-[#2E3237] relative">
            <div
              className="h-full rounded-full bg-gradient-to-r from-[#FF7A45] to-[#E25822] transition-[width] duration-200 ease-out shadow-[0_0_10px_rgba(226,88,34,0.45)]"
              style={{ width: `${Math.min(100, Math.max(0, progress))}%` }}
            />
          </div>
        </div>
      </div>
    </div>
  );
}

export default HomeLoadingScreen;
