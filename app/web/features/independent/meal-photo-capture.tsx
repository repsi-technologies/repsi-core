"use client";

import { useRef, useState } from "react";
import { Camera, Check, ImageUp, Loader2, Minus, Plus, SwitchCamera } from "lucide-react";
import { Button } from "@/components/ui/button";
import { personalApi, type FoodPhotoItem } from "@/lib/personal-api";

type Slot = "breakfast" | "lunch" | "dinner" | "snacks";

/** Shrinks a photo to at most 1024 px on its long side as JPEG, returning base64 without the prefix. */
async function toJpegBase64(file: File): Promise<string> {
  const url = URL.createObjectURL(file);
  try {
    const img = await new Promise<HTMLImageElement>((resolve, reject) => {
      const el = new Image();
      el.onload = () => resolve(el);
      el.onerror = () => reject(new Error("Couldn't read that image"));
      el.src = url;
    });
    const scale = Math.min(1, 1024 / Math.max(img.width, img.height));
    const canvas = document.createElement("canvas");
    canvas.width = Math.round(img.width * scale);
    canvas.height = Math.round(img.height * scale);
    canvas.getContext("2d")?.drawImage(img, 0, 0, canvas.width, canvas.height);
    return canvas.toDataURL("image/jpeg", 0.72).split(",")[1] ?? "";
  } finally {
    URL.revokeObjectURL(url);
  }
}

interface Row {
  item: FoodPhotoItem;
  grams: number;
  picked: boolean;
}

/**
 * "Snap your meal": take or pick a photo, the AI names the dishes and estimates grams, each is
 * matched to the food database, and the user adjusts portions before anything is logged.
 */
export function MealPhotoCapture({
  slot,
  loggedOn,
  onLogged,
}: {
  slot: Slot;
  loggedOn: string;
  onLogged: (message: string) => void | Promise<void>;
}) {
  // Phones open the back camera for "environment" and the selfie camera for "user"; desktops
  // show the file picker for all three.
  const backCam = useRef<HTMLInputElement>(null);
  const frontCam = useRef<HTMLInputElement>(null);
  const upload = useRef<HTMLInputElement>(null);
  const [state, setState] = useState<"idle" | "reading" | "review" | "saving">("idle");
  const [rows, setRows] = useState<Row[]>([]);
  const [notice, setNotice] = useState<string | null>(null);

  async function onFile(file: File | undefined) {
    if (!file) return;
    setState("reading");
    setNotice(null);
    try {
      const image_base64 = await toJpegBase64(file);
      const res = await personalApi.foodPhoto(image_base64);
      const found = res.items.filter((i) => i.food);
      setRows(found.map((item) => ({ item, grams: item.grams, picked: true })));
      setNotice(res.notice ?? (found.length ? null : "No dish recognised. Try a closer photo, or search for it."));
      setState(found.length ? "review" : "idle");
    } catch (e) {
      setNotice((e as Error).message);
      setState("idle");
    } finally {
      for (const r of [backCam, frontCam, upload]) if (r.current) r.current.value = "";
    }
  }

  function macros(r: Row) {
    const f = r.item.food!;
    const factor = r.grams / Math.max(1, f.serving_grams || 100);
    return {
      factor,
      calories: Math.round(f.calories * factor),
      protein_g: Math.round(f.protein_g * factor * 10) / 10,
      carbs_g: Math.round(f.carbs_g * factor * 10) / 10,
      fat_g: Math.round(f.fat_g * factor * 10) / 10,
    };
  }

  async function save() {
    const chosen = rows.filter((r) => r.picked);
    setState("saving");
    try {
      for (const r of chosen) {
        const m = macros(r);
        await personalApi.logFood({
          logged_on: loggedOn,
          meal_slot: slot,
          food_item_id: r.item.food!.id,
          food_name: r.item.food!.name,
          quantity: r.grams,
          unit: "g",
          calories: m.calories,
          protein_g: m.protein_g,
          carbs_g: m.carbs_g,
          fat_g: m.fat_g,
          is_estimated: true,
          client_ref: `web-photo-${Date.now()}-${r.item.food!.id}`,
        });
      }
      setRows([]);
      setState("idle");
      await onLogged(`Added ${chosen.length} item${chosen.length === 1 ? "" : "s"} from your photo to ${slot}.`);
    } catch (e) {
      setNotice((e as Error).message);
      setState("review");
    }
  }

  const total = rows.filter((r) => r.picked).reduce((s, r) => s + macros(r).calories, 0);
  return (
    <div className="space-y-3">
      <input ref={backCam} type="file" accept="image/*" capture="environment" className="hidden" onChange={(e) => void onFile(e.target.files?.[0])} />
      <input ref={frontCam} type="file" accept="image/*" capture="user" className="hidden" onChange={(e) => void onFile(e.target.files?.[0])} />
      <input ref={upload} type="file" accept="image/*" className="hidden" onChange={(e) => void onFile(e.target.files?.[0])} />
      {state === "reading" ? (
        <p className="flex items-center gap-2 text-sm text-[var(--text-secondary)]" role="status">
          <Loader2 className="h-4 w-4 animate-spin" aria-hidden /> Recognising your meal…
        </p>
      ) : (
        <div className="grid grid-cols-3 gap-2">
          <Button type="button" variant="secondary" disabled={state === "saving"} onClick={() => backCam.current?.click()}>
            <Camera className="h-4 w-4" aria-hidden /> Back camera
          </Button>
          <Button type="button" variant="secondary" disabled={state === "saving"} onClick={() => frontCam.current?.click()}>
            <SwitchCamera className="h-4 w-4" aria-hidden /> Front camera
          </Button>
          <Button type="button" variant="secondary" disabled={state === "saving"} onClick={() => upload.current?.click()}>
            <ImageUp className="h-4 w-4" aria-hidden /> Upload photo
          </Button>
        </div>
      )}
      {notice && <p className="text-sm text-[var(--text-secondary)]" role="status">{notice}</p>}
      {state !== "idle" && rows.length > 0 && (
        <div className="space-y-2 rounded-xl border border-[var(--border)] p-3">
          {rows.map((r, i) => {
            const m = macros(r);
            return (
              <div key={`${r.item.name}-${i}`} className="flex items-center gap-3">
                <input
                  type="checkbox"
                  aria-label={`Include ${r.item.food!.name}`}
                  checked={r.picked}
                  onChange={(e) => setRows((rs) => rs.map((x, j) => (j === i ? { ...x, picked: e.target.checked } : x)))}
                  className="h-4 w-4 accent-[var(--primary)]"
                />
                <span aria-hidden className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-[var(--primary-soft,#fdf1eb)] text-lg">
                  {r.item.food!.emoji ?? "🍽️"}
                </span>
                <div className="min-w-0 flex-1">
                  <p className="truncate text-sm font-medium text-[var(--text)]">{r.item.food!.name}</p>
                  <p className="text-xs text-[var(--text-muted)]">
                    {m.calories} kcal · P {m.protein_g} · C {m.carbs_g} · F {m.fat_g}
                    {r.item.confidence === "low" ? " · unsure, check it" : ""}
                  </p>
                </div>
                <div className="flex items-center gap-1">
                  <Button type="button" size="icon-sm" variant="ghost" aria-label="25 grams less"
                    onClick={() => setRows((rs) => rs.map((x, j) => (j === i ? { ...x, grams: Math.max(5, x.grams - 25) } : x)))}>
                    <Minus className="h-3.5 w-3.5" aria-hidden />
                  </Button>
                  <span className="w-14 text-center text-sm tabular-nums text-[var(--text)]">{r.grams} g</span>
                  <Button type="button" size="icon-sm" variant="ghost" aria-label="25 grams more"
                    onClick={() => setRows((rs) => rs.map((x, j) => (j === i ? { ...x, grams: Math.min(2000, x.grams + 25) } : x)))}>
                    <Plus className="h-3.5 w-3.5" aria-hidden />
                  </Button>
                </div>
              </div>
            );
          })}
          <Button type="button" className="w-full" disabled={state === "saving" || total === 0} onClick={() => void save()}>
            <Check className="h-4 w-4" aria-hidden /> Add to {slot} · {total} kcal
          </Button>
        </div>
      )}
    </div>
  );
}
