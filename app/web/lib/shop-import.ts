/** Turns rows copied from a spreadsheet (tabs) or a CSV file (commas) into shop products. */
export type NewProduct = {
  title: string; partner_name: string; category: string; merchant: string; destination_url: string;
  price_label: string | null; image_url: string | null; description: string | null; coupon_code: string | null;
  rating: number | null; goal_tags: string | null;
};

const NAMES: Record<string, string> = {
  title: "title", name: "title", product: "title", link: "link", url: "link", "affiliate link": "link", brand: "brand", category: "category",
  price: "price", image: "image", "image url": "image", description: "description", coupon: "coupon", code: "coupon", rating: "rating", goals: "goals",
};
const STORE: Record<string, string> = { nutrabay: "Nutrabay", amazon: "Amazon", other: "Partner" };

/** Cells may be quoted, and a quoted cell may hold the separator, a line break or a doubled quote. */
function cells(text: string, sep: string): string[][] {
  const rows: string[][] = [[""]];
  let quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i], row = rows[rows.length - 1], at = row.length - 1;
    if (quoted) {
      if (c !== '"') row[at] += c;
      else if (text[i + 1] === '"') { row[at] += '"'; i++; } else quoted = false;
    } else if (c === '"' && row[at] === "") quoted = true;
    else if (c === sep) row.push("");
    else if (c === "\n") rows.push([""]);
    else if (c !== "\r") row[at] += c;
  }
  return rows.map((r) => r.map((v) => v.trim())).filter((r) => r.some(Boolean));
}

export function parseProducts(text: string, merchant: string): { items: NewProduct[]; problems: string[] } {
  if (!text.trim()) return { items: [], problems: [] };
  const [head, ...rows] = cells(text, text.split("\n")[0].includes("\t") ? "\t" : ",");
  const cols = head.map((h) => NAMES[h.toLowerCase()]);
  if (!cols.includes("title") || !cols.includes("link")) {
    return { items: [], problems: ["The first row must be headings, with at least: title, link."] };
  }
  const items: NewProduct[] = [], problems: string[] = [];
  rows.forEach((r, i) => {
    const get = (name: string) => r[cols.indexOf(name)] || null;
    const title = get("title"), link = get("link"), image = get("image"), rating = get("rating"), at = `Row ${i + 2}`;
    if (!title) return problems.push(`${at}: no title`);
    if (title.length > 160) return problems.push(`${at}: the title is longer than 160 letters`);
    if (!link?.toLowerCase().startsWith("https://")) return problems.push(`${at}: the link must start with https://`);
    if (image && !image.toLowerCase().startsWith("https://")) return problems.push(`${at}: the image link must start with https://`);
    if (rating && !(Number(rating) >= 0 && Number(rating) <= 5)) return problems.push(`${at}: the rating must be 0 to 5`);
    items.push({
      title, destination_url: link, image_url: image, merchant, partner_name: get("brand") ?? STORE[merchant] ?? "Partner",
      category: (get("category") ?? "supplements").toLowerCase().replace(/[^a-z0-9]+/g, "_"), price_label: get("price"),
      description: get("description"), coupon_code: get("coupon"), rating: rating ? Number(rating) : null,
      goal_tags: get("goals")?.split(",").map((g) => g.trim().toLowerCase().replace(/ +/g, "_")).join(",") ?? null,
    });
  });
  return { items, problems };
}
