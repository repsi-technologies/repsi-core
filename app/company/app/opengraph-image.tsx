import { readFile } from "node:fs/promises";
import { join } from "node:path";
import { ImageResponse } from "next/og";

export const alt = "Repsi Technologies. Technology for people who move.";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

const LANES = [["#FF5A1F", 1010], ["#F3F3F3", 560], ["#4A4A4A", 430]] as const;

export default async function OpengraphImage() {
  const font = await readFile(join(process.cwd(), "app/fonts/AnekDisplay-Bold.ttf"));
  return new ImageResponse(
    (
      <div style={{ width: "100%", height: "100%", display: "flex", flexDirection: "column", justifyContent: "space-between", background: "#0A0A0A", color: "#FFFFFF", padding: "64px 72px 0", fontFamily: "Anek", overflow: "hidden" }}>
        <div style={{ display: "flex", fontSize: 34 }}>Repsi Technologies</div>
        <div style={{ display: "flex", fontSize: 104, lineHeight: 1, letterSpacing: -1, maxWidth: 1040 }}>Technology for people who move</div>
        <div style={{ display: "flex", flexDirection: "column", gap: 14, marginLeft: -140, paddingBottom: 40 }}>
          {LANES.map(([background, width]) => <div key={background} style={{ width, height: 34, borderRadius: 8, background }} />)}
        </div>
      </div>
    ),
    { ...size, fonts: [{ name: "Anek", data: font, weight: 700 }] },
  );
}
