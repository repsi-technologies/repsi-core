"use client";

import { FormEvent, useCallback, useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { ArrowRight, Building2, RefreshCw } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { authApi, applySession, type AuthWorkspace, type SessionUser } from "@/lib/auth-client";
import { personalApi, type GymInvite } from "@/lib/personal-api";

export default function IndependentProfilePage() {
  const router = useRouter();
  const [user, setUser] = useState<SessionUser | null>(null);
  const [workspaces, setWorkspaces] = useState<AuthWorkspace[]>([]);
  const [invites, setInvites] = useState<GymInvite[]>([]);
  const [answering, setAnswering] = useState("");
  const [code, setCode] = useState("");
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(true);
  const [joining, setJoining] = useState(false);
  const [switching, setSwitching] = useState("");

  const load = useCallback(async () => {
    setLoading(true);
    setError("");
    try {
      const [profile, gyms, pending] = await Promise.all([authApi.me(), authApi.workspaces(), personalApi.gymInvites()]);
      setUser(profile);
      setWorkspaces(gyms);
      setInvites(pending);
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => { void load(); }, [load]);

  async function requestJoin(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setJoining(true);
    setError("");
    setMessage("");
    try {
      const result = await personalApi.joinGym(code.trim());
      setMessage(result.status === "pending" ? "Request sent. The gym must approve it before you can access that workspace." : "Gym connection updated.");
      setCode("");
      await load();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setJoining(false);
    }
  }

  async function answer(invite: GymInvite, accept: boolean) {
    setAnswering(invite.id);
    setError("");
    setMessage("");
    try {
      await personalApi.answerGymInvite(invite.id, accept);
      await load();
      setMessage(accept ? `You joined ${invite.gym_name}. Open it from your gym workspaces below.` : "Invitation declined.");
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setAnswering("");
    }
  }

  async function openGym(workspace: AuthWorkspace) {
    setSwitching(workspace.workspace_id);
    setError("");
    try {
      const session = await authApi.switchWorkspace(workspace.workspace_id);
      router.replace(applySession(session));
    } catch (e) {
      setError((e as Error).message);
      setSwitching("");
    }
  }

  if (loading) return <div className="mx-auto h-64 max-w-3xl animate-pulse rounded-xl bg-[var(--surface-secondary)]" aria-label="Loading profile" />;

  return (
    <div className="mx-auto max-w-3xl space-y-5">
      <header>
        <h1 className="text-2xl font-semibold text-[var(--text)] sm:text-3xl">Profile & account</h1>
        <p className="mt-1 text-sm text-[var(--text-secondary)]">Your personal fitness account stays separate from gym access.</p>
      </header>

      {error && <Notice message={error} onRetry={() => void load()} />}
      {message && <p role="status" aria-live="polite" className="rounded-lg border border-[var(--success)] bg-[var(--success-soft)] p-3 text-sm text-[var(--success)]">{message}</p>}

      {invites.length > 0 && (
        <Card className="p-5">
          <h2 className="font-semibold text-[var(--text)]">Gym invitations</h2>
          <ul className="mt-3 divide-y divide-[var(--border)]">
            {invites.map((invite) => (
              <li key={invite.id} className="flex flex-wrap items-center justify-between gap-3 py-3">
                <div className="min-w-0">
                  <p className="truncate font-medium text-[var(--text)]">{invite.gym_name}</p>
                  <p className="text-sm text-[var(--text-secondary)]">{invite.message || `Invites you as a ${invite.role}`}</p>
                </div>
                <div className="flex gap-2">
                  <Button variant="outline" size="sm" disabled={Boolean(answering)} onClick={() => void answer(invite, false)}>Decline</Button>
                  <Button size="sm" loading={answering === invite.id} disabled={Boolean(answering)} onClick={() => void answer(invite, true)}>Accept</Button>
                </div>
              </li>
            ))}
          </ul>
        </Card>
      )}

      <Card className="p-5">
        <h2 className="font-semibold text-[var(--text)]">Account details</h2>
        <dl className="mt-4 grid gap-4 sm:grid-cols-2">
          <Detail label="Name" value={user?.full_name || "—"} />
          <Detail label="Email" value={user?.email || "—"} />
          <Detail label="REPSI ID (give this to a gym so it can add you)" value={user?.rep_id || "—"} />
          <Detail label="Fitness mode" value="Independent fitness" />
          <Detail label="Gym membership" value={workspaces.length ? `${workspaces.length} connected ${workspaces.length === 1 ? "gym" : "gyms"}` : "Not connected"} />
        </dl>
        <Button className="mt-4" variant="outline" onClick={() => router.push("/independent/onboarding")}>Edit fitness profile</Button>
      </Card>

      <Card className="p-5">
        <h2 className="flex items-center gap-2 font-semibold text-[var(--text)]"><Building2 className="h-4 w-4 text-[var(--primary)]" aria-hidden="true" />Connect to a gym</h2>
        <p className="mt-1 text-sm text-[var(--text-secondary)]">Enter a gym code or invitation. A code request stays pending until the gym approves it.</p>
        <form className="mt-4 flex flex-col gap-3 sm:flex-row" onSubmit={(e) => void requestJoin(e)}>
          <label className="min-w-0 flex-1 space-y-1.5 text-sm font-medium text-[var(--text)]">
            Gym code or invite link
            <Input name="gym_code" autoComplete="off" required minLength={2} maxLength={512} value={code} onChange={(e) => setCode(e.target.value)} placeholder="Enter a code or paste an invitation link…" />
          </label>
          <Button type="submit" loading={joining} className="self-end">Request connection</Button>
        </form>
      </Card>

      {workspaces.length > 0 && (
        <Card className="p-5">
          <h2 className="font-semibold text-[var(--text)]">Your gym workspaces</h2>
          <p className="mt-1 text-sm text-[var(--text-secondary)]">Switching opens the gym-connected experience. Your personal workouts and progress remain attached to your account.</p>
          <ul className="mt-3 divide-y divide-[var(--border)]">
            {workspaces.map((workspace) => (
              <li key={workspace.workspace_id} className="flex flex-wrap items-center justify-between gap-3 py-3">
                <div className="min-w-0">
                  <p className="truncate font-medium text-[var(--text)]">{workspace.name}</p>
                  <p className="text-xs text-[var(--text-muted)]">{workspace.role}</p>
                </div>
                <Button variant="outline" size="sm" loading={switching === workspace.workspace_id} disabled={Boolean(switching && switching !== workspace.workspace_id)} onClick={() => void openGym(workspace)}>
                  Open gym <ArrowRight aria-hidden="true" />
                </Button>
              </li>
            ))}
          </ul>
        </Card>
      )}
    </div>
  );
}

function Detail({ label, value }: { label: string; value: string }) {
  return <div><dt className="text-xs text-[var(--text-muted)]">{label}</dt><dd className="mt-1 break-words text-sm font-medium text-[var(--text)]">{value}</dd></div>;
}

function Notice({ message, onRetry }: { message: string; onRetry: () => void }) {
  return (
    <div role="alert" className="flex flex-wrap items-center justify-between gap-3 rounded-lg border border-[var(--error)] bg-[var(--error-soft)] p-3 text-sm text-[var(--error)]">
      <span>{message}</span><Button variant="outline" size="sm" onClick={onRetry}><RefreshCw aria-hidden="true" /> Retry</Button>
    </div>
  );
}
