import { cn } from "@/lib/utils";

// Geometry comes from scripts/generate-icons.js, which exports the same paths as the app icons.
export const R_PATH = "M0 0H348.5A111.5 111.5 0 0 1 376.6 219.4L481 349H346L175 137H348.5A25.5 25.5 0 0 0 348.5 86H69.4Z";
export const SLASH_PATH = "M0 137H135L306 349H171Z";
export const BRAND_ORANGE = "#FF5A1F";

export interface RepsiRLogoProps {
  /** Width in pixels; the height follows the mark's 481:349 shape. */
  size?: number;
  /** Background it sits on: "light" draws a black R, "dark" a white one. */
  variant?: "light" | "dark";
  /** Fade the R in, then reveal the orange slash. */
  animated?: boolean;
  className?: string;
}

/** The REPSI "R". */
export function RepsiRLogo({ size = 112, variant = "light", animated = true, className }: RepsiRLogoProps) {
  return (
    <svg viewBox="0 0 481 349" width={size} height={Math.round((size * 349) / 481)} aria-hidden="true" className={cn("select-none", className)}>
      <path d={R_PATH} fill={variant === "dark" ? "#FFFFFF" : "#0A0A0A"} className={animated ? "animate-repsi-body-reveal" : undefined} />
      <path d={SLASH_PATH} fill={BRAND_ORANGE} className={animated ? "animate-repsi-slash-reveal" : undefined} />
    </svg>
  );
}

export default RepsiRLogo;
