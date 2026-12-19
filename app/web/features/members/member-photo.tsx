"use client";

import { useRef, useState } from "react";
import { Camera, Loader2, Trash2 } from "lucide-react";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Button } from "@/components/ui/button";
import { repsiApi } from "@/lib/api";
import { getInitials } from "@/lib/utils";

/** A member's photo on their profile. Staff can take one (phones open the camera), choose a file, or remove it. */
export function MemberPhoto({ memberId, name, photoUrl, onChange }: {
  memberId: string; name: string; photoUrl?: string | null; onChange: (url: string | null) => void;
}) {
  const input = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const run = async (fn: () => Promise<{ avatar_url?: string | null }>) => {
    setBusy(true);
    setError(null);
    try {
      onChange((await fn()).avatar_url ?? null);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(false);
      if (input.current) input.current.value = "";
    }
  };

  return (
    <div className="flex w-28 shrink-0 flex-col gap-2">
      <Avatar className="h-28 w-28 rounded-[var(--radius)]">
        {photoUrl && <AvatarImage src={photoUrl} alt={`Photo of ${name}`} />}
        <AvatarFallback className="rounded-[var(--radius)] text-2xl">{getInitials(name)}</AvatarFallback>
      </Avatar>
      <input
        ref={input} type="file" accept="image/png,image/jpeg,image/webp" className="sr-only" aria-label="Choose a photo"
        onChange={(e) => { const f = e.target.files?.[0]; if (f) run(() => repsiApi.uploadMemberPhoto(memberId, f)); }}
      />
      <div className="flex gap-1">
        <Button variant="secondary" size="sm" className="flex-1 px-2" disabled={busy} onClick={() => input.current?.click()}>
          {busy ? <Loader2 className="animate-spin" /> : <Camera />} {photoUrl ? "Change" : "Add photo"}
        </Button>
        {photoUrl && (
          <Button variant="ghost" size="icon-sm" aria-label="Remove photo" disabled={busy}
            onClick={() => { if (confirm(`Remove ${name}'s photo?`)) run(() => repsiApi.removeMemberPhoto(memberId)); }}>
            <Trash2 />
          </Button>
        )}
      </div>
      {error && <p role="alert" className="text-xs text-[var(--error)]">{error}</p>}
    </div>
  );
}
