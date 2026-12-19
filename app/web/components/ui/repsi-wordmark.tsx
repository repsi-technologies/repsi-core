import { cn } from "@/lib/utils";
import { BRAND_ORANGE, R_PATH, SLASH_PATH } from "@/components/ui/repsi-r-logo";

const LETTERS: Array<[number, string]> = [
  [503, "M0 0H340V86H0ZM0 137H325V223H100V263H340V349H0Z"],
  [865, "M0 0H248.5A111.5 111.5 0 0 1 248.5 223H100V349H0V137H248.5A25.5 25.5 0 0 0 248.5 86H0Z"],
  [1247, "M111.5 0H360V86H111.5A25.5 25.5 0 0 0 111.5 137H264A106 106 0 0 1 264 349H10V263H264A20 20 0 0 0 264 223H111.5A111.5 111.5 0 0 1 111.5 0Z"],
  [1640, "M0 0H100V349H0Z"],
];

/**
 * REPSI brand mark for app chrome. It takes the text colour, so it follows the theme.
 * `compact` shows only the "R" (collapsed sidebar).
 */
export function RepsiWordmark({ compact = false, className }: { compact?: boolean; className?: string }) {
  return (
    <svg role="img" aria-label="REPSI" viewBox={compact ? "0 0 481 349" : "0 0 1740 349"} fill="currentColor"
      className={cn("block text-[var(--text)]", compact ? "h-7 w-9" : "h-6 w-[120px]", className)}>
      <path d={R_PATH} />
      <path d={SLASH_PATH} fill={BRAND_ORANGE} />
      {!compact && LETTERS.map(([x, d]) => <path key={x} transform={`translate(${x} 0)`} d={d} />)}
    </svg>
  );
}
