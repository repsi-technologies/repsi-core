/**
 * REPSI brand marks, drawn once here and exported at every size the apps need.
 * Run from app/web after changing the geometry:  node scripts/generate-icons.js
 * Then in app/mobile:  dart run flutter_launcher_icons
 * components/ui/repsi-r-logo.tsx and repsi-wordmark.tsx inline the same paths.
 */
const fs = require("fs");
const path = require("path");
const sharp = require("sharp");

const INK = "#0A0A0A", WHITE = "#FFFFFF", ORANGE = "#FF5A1F";
const WEB = path.join(__dirname, "../public"), APP = path.join(__dirname, "../app");
const MOBILE = path.join(__dirname, "../../mobile"), TAURI = path.join(__dirname, "../../desktop/src-tauri/icons");

// The R: 480 x 349. Every slanted edge shares one angle.
const SLASH = "M0 137H135L306 349H171Z";
const R = "M0 0H348.5A111.5 111.5 0 0 1 376.6 219.4L481 349H346L175 137H348.5A25.5 25.5 0 0 0 348.5 86H69.4Z";
// E P S I share the R's stroke (86), gap (51 and 40) and bowl (111.5). Each starts at x = 0.
const LETTERS = [
  [503, "M0 0H340V86H0ZM0 137H325V223H100V263H340V349H0Z"],
  [865, "M0 0H248.5A111.5 111.5 0 0 1 248.5 223H100V349H0V137H248.5A25.5 25.5 0 0 0 248.5 86H0Z"],
  [1247, "M111.5 0H360V86H111.5A25.5 25.5 0 0 0 111.5 137H264A106 106 0 0 1 264 349H10V263H264A20 20 0 0 0 264 223H111.5A111.5 111.5 0 0 1 111.5 0Z"],
  [1640, "M0 0H100V349H0Z"],
];
const WORD_W = 1740, R_W = 481, H = 349;

const mark = (body, slash) => `${body ? `<path d="${R}" fill="${body}"/>` : ""}${slash ? `<path d="${SLASH}" fill="${slash}"/>` : ""}`;
const word = (body, slash) => mark(body, slash) + LETTERS.map(([x, d]) => `<path transform="translate(${x} 0)" d="${d}" fill="${body}"/>`).join("");

/** `art` (w x H units) centred on a W x HH canvas at `scale` of its width. */
function canvas(art, w, W, HH, scale, bg, radius = 0) {
  const s = (W * scale) / w;
  const rect = bg ? `<rect width="${W}" height="${HH}" rx="${radius}" fill="${bg}"/>` : "";
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${HH}" viewBox="0 0 ${W} ${HH}">${rect}<g transform="translate(${(W - w * s) / 2} ${(HH - H * s) / 2}) scale(${s})">${art}</g></svg>`;
}
const icon = (size, { radius = 0, scale = 0.62 } = {}) => canvas(mark(WHITE, ORANGE), R_W, size, size, scale, INK, radius);
const png = (svg) => sharp(Buffer.from(svg)).png({ compressionLevel: 9 }).toBuffer();
const save = async (svg, ...files) => { const b = await png(svg); for (const f of files) fs.writeFileSync(f, b); };

/** .ico and .icns both hold plain PNGs at fixed sizes. */
async function ico(sizes) {
  const imgs = await Promise.all(sizes.map((s) => png(icon(s, { radius: s * 0.2 }))));
  const head = Buffer.alloc(6 + 16 * sizes.length);
  head.writeUInt16LE(1, 2); head.writeUInt16LE(sizes.length, 4);
  let offset = head.length;
  imgs.forEach((img, i) => {
    const at = 6 + 16 * i;
    head[at] = head[at + 1] = sizes[i] % 256;
    head.writeUInt16LE(1, at + 4); head.writeUInt16LE(32, at + 6);
    head.writeUInt32LE(img.length, at + 8); head.writeUInt32LE(offset, at + 12);
    offset += img.length;
  });
  return Buffer.concat([head, ...imgs]);
}
async function icns() {
  const parts = [];
  for (const [type, s] of [["icp4", 16], ["icp5", 32], ["ic07", 128], ["ic08", 256], ["ic09", 512], ["ic10", 1024], ["ic11", 32], ["ic12", 64], ["ic13", 256], ["ic14", 512]]) {
    const img = await png(icon(s, { radius: s * 0.2 }));
    const h = Buffer.alloc(8); h.write(type, 0, "ascii"); h.writeUInt32BE(img.length + 8, 4);
    parts.push(h, img);
  }
  const body = Buffer.concat(parts);
  const h = Buffer.alloc(8); h.write("icns", 0, "ascii"); h.writeUInt32BE(body.length + 8, 4);
  return Buffer.concat([h, body]);
}

async function main() {
  const logos = (name) => [path.join(WEB, "logos", name), path.join(MOBILE, "assets/logos", name)];

  // Wordmark, dark and white, on the canvases the old files used.
  await save(canvas(word(INK, ORANGE), WORD_W, 600, 200, 0.92), ...logos("logo-dark.png"));
  for (const n of ["primary_logo.png", "logo_trans.png", "dark_logo_trans.png", "logo-text.png"]) await save(canvas(word(INK, ORANGE), WORD_W, 1086, 362, 0.94), ...logos(n));
  await save(canvas(word(WHITE, ORANGE), WORD_W, 1086, 362, 0.94), ...logos("repsi-logo-white.png"));
  await save(canvas(word(WHITE, ORANGE), WORD_W, 1086, 483, 0.8, INK), ...logos("white_logo.png"));
  await save(canvas(word(INK, ORANGE), WORD_W, 768, 512, 0.9), ...logos("logo.png"));

  // The R alone, whole and in layers (the loading animation reveals the slash second).
  await save(canvas(mark(INK, ORANGE), R_W, 495, 382, 0.96), ...logos("repsi-r-full.png"));
  await save(canvas(mark(INK, null), R_W, 495, 382, 0.96), ...logos("repsi-r-body.png"));
  await save(canvas(mark(WHITE, null), R_W, 495, 382, 0.96), ...logos("repsi-r-body-white.png"));
  await save(canvas(mark(null, ORANGE), R_W, 495, 382, 0.96), ...logos("repsi-r-slash.png"));
  fs.writeFileSync(path.join(WEB, "logos/repsi-mark.svg"), `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${R_W} ${H}">${mark(INK, ORANGE)}</svg>\n`);
  fs.writeFileSync(path.join(WEB, "logos/repsi-wordmark.svg"), `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${WORD_W} ${H}">${word(INK, ORANGE)}</svg>\n`);

  // Web icons. manifest.json marks icon.png maskable, so its artwork stays inside the safe circle.
  await save(icon(512), path.join(WEB, "icon.png"));
  await save(icon(180), path.join(WEB, "apple-icon.png"));
  await save(icon(192, { radius: 38, scale: 0.7 }), path.join(APP, "icon.png"));
  await save(canvas(word(WHITE, ORANGE), WORD_W, 1200, 630, 0.6, INK), path.join(APP, "opengraph-image.png"));

  // Mobile. The launcher source is square: Android and iOS cut their own corners.
  await save(icon(1024), path.join(MOBILE, "assets/logos/app_icon.png"));
  await save(canvas(mark(WHITE, ORANGE), R_W, 1024, 1024, 0.58), path.join(MOBILE, "assets/logos/app_icon_foreground.png"));
  await save(canvas(mark(WHITE, WHITE), R_W, 1024, 1024, 0.58), path.join(MOBILE, "assets/logos/app_icon_monochrome.png"));
  const webIcons = path.join(MOBILE, "web/icons");
  for (const s of [192, 512]) {
    await save(icon(s, { radius: s * 0.2, scale: 0.68 }), path.join(webIcons, `Icon-${s}.png`));
    await save(icon(s, { scale: 0.56 }), path.join(webIcons, `Icon-maskable-${s}.png`));
  }
  await save(icon(180), path.join(webIcons, "apple-touch-icon.png"));
  await save(icon(48, { radius: 9, scale: 0.72 }), path.join(MOBILE, "web/favicon.png"));

  // Desktop (Tauri).
  for (const f of fs.readdirSync(TAURI).filter((n) => n.endsWith(".png"))) {
    const { width } = await sharp(path.join(TAURI, f)).metadata();
    await save(icon(width, { radius: width * 0.2, scale: 0.68 }), path.join(TAURI, f));
  }
  fs.writeFileSync(path.join(TAURI, "icon.ico"), await ico([16, 24, 32, 48, 64, 256]));
  fs.writeFileSync(path.join(TAURI, "icon.icns"), await icns());
  console.log("REPSI icons and logos written.");
}

main().catch((e) => { console.error(e); process.exit(1); });
