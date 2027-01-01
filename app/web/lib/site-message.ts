import { API_BASE } from "@/lib/api-base";

export type SiteMessage = { kind: "partner" | "career"; name: string; email: string; phone?: string; subject?: string; details?: Record<string, string> };

/** Sends a website form to the control center (Super Admin → Website inbox). Throws with words to show the visitor. */
export async function sendSiteMessage(message: SiteMessage): Promise<void> {
  const failed = "We couldn't send this just now. Please try again, or write to contact@repsi.app.";
  let res: Response;
  try {
    res = await fetch(`${API_BASE}/site/messages`, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(message) });
  } catch {
    throw new Error(failed);
  }
  if (res.ok) return;
  if (res.status === 422) throw new Error("Please check your name, email and message, then send again.");
  if (res.status === 429) throw new Error("You've sent several messages already. Please wait an hour, or write to contact@repsi.app.");
  throw new Error(failed);
}
