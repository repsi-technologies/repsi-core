"use client";

/**
 * BMI speedometer: a half-circle from BMI 12 to 40 with the WHO bands and a needle that swings
 * to the value (CSS transition, so it animates whenever weight or height changes).
 */
const MIN = 12;
const MAX = 40;
const BANDS: { from: number; to: number; color: string }[] = [
  { from: 12, to: 18.5, color: "#4FA3E8" },
  { from: 18.5, to: 25, color: "#16A34A" },
  { from: 25, to: 30, color: "#F59E0B" },
  { from: 30, to: 40, color: "#DC2626" },
];

export function bmiOf(weightKg: number, heightCm: number): number | null {
  if (!weightKg || !heightCm || heightCm < 50) return null;
  const m = heightCm / 100;
  return Math.round((weightKg / (m * m)) * 10) / 10;
}

function band(bmi: number) {
  if (bmi < 18.5) return { label: "Underweight", color: "#4FA3E8" };
  if (bmi < 25) return { label: "Healthy weight", color: "#16A34A" };
  if (bmi < 30) return { label: "Overweight", color: "#F59E0B" };
  return { label: "Obese", color: "#DC2626" };
}

const R = 80;
const CX = 100;
const CY = 100;
// Angle in degrees: -180 (left, BMI 12) to 0 (right, BMI 40).
const angleOf = (v: number) => -180 + ((Math.min(MAX, Math.max(MIN, v)) - MIN) / (MAX - MIN)) * 180;
const point = (deg: number, r = R) => {
  const rad = (deg * Math.PI) / 180;
  return [CX + r * Math.cos(rad), CY + r * Math.sin(rad)];
};
function arc(from: number, to: number) {
  const [x1, y1] = point(angleOf(from) + 0.8);
  const [x2, y2] = point(angleOf(to) - 0.8);
  return `M ${x1} ${y1} A ${R} ${R} 0 0 1 ${x2} ${y2}`;
}

export function BmiGauge({ weightKg, heightCm }: { weightKg: number; heightCm: number }) {
  const bmi = bmiOf(weightKg, heightCm);
  if (bmi == null) return <p className="text-xs text-[var(--text-muted)]">Enter weight and height to see your BMI.</p>;
  const b = band(bmi);
  const m = heightCm / 100;
  return (
    <figure className="flex flex-col items-center gap-1" aria-label={`BMI ${bmi}, ${b.label}`}>
      <svg viewBox="0 0 200 118" className="w-full max-w-[260px]" role="img" aria-hidden="true">
        {BANDS.map((x) => (
          <path key={x.from} d={arc(x.from, x.to)} stroke={x.color} strokeWidth={16} fill="none" />
        ))}
        <g
          style={{
            transform: `rotate(${angleOf(bmi) + 180}deg)`,
            transformOrigin: `${CX}px ${CY}px`,
            transition: "transform 1.2s cubic-bezier(.34,1.56,.64,1)",
          }}
        >
          <line x1={CX} y1={CY} x2={CX - R + 8} y2={CY} stroke="var(--text)" strokeWidth={4} strokeLinecap="round" />
        </g>
        <circle cx={CX} cy={CY} r={7} fill="var(--text)" />
        <circle cx={CX} cy={CY} r={3} fill="var(--primary)" />
      </svg>
      <figcaption className="text-center">
        <p className="text-2xl font-extrabold tabular-nums text-[var(--text)]">{bmi}</p>
        <p className="mx-auto w-fit rounded-full px-3 py-0.5 text-xs font-bold" style={{ color: b.color, background: `${b.color}22` }}>
          {b.label}
        </p>
        <p className="mt-1 text-xs text-[var(--text-muted)]">
          Healthy weight for your height: {Math.round(18.5 * m * m)}–{Math.round(24.9 * m * m)} kg
        </p>
      </figcaption>
    </figure>
  );
}
