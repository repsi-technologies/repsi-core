"use client";

import { useCallback, useEffect, useState } from "react";
import { CalendarPlus, MapPin, Users } from "lucide-react";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { EmptyBlock, Field, LoadingRow, Modal, Notice, inputClass } from "@/features/fitness/shared";
import { eventsApi, type EventAttendee, type GymEvent } from "@/lib/operations-api";
import { apiDate, appLocale, cn, getInitials } from "@/lib/utils";

const time = (iso: string) => apiDate(iso).toLocaleTimeString(appLocale(), { hour: "numeric", minute: "2-digit" });

function when(e: GymEvent): string {
  const day = apiDate(e.starts_at).toLocaleDateString(appLocale(), { weekday: "long", day: "numeric", month: "long" });
  return `${day}, ${time(e.starts_at)}${e.ends_at ? ` to ${time(e.ends_at)}` : ""}`;
}

/** Local value for <input type="datetime-local">. */
function toLocalInput(iso?: string | null): string {
  if (!iso) return "";
  const d = apiDate(iso);
  return new Date(d.getTime() - d.getTimezoneOffset() * 60_000).toISOString().slice(0, 16);
}

/** Gym events. Staff (`manage`) create, edit and cancel them; members say whether they're coming. */
export function EventsView({ manage }: { manage: boolean }) {
  const [scope, setScope] = useState<"upcoming" | "past">("upcoming");
  const [events, setEvents] = useState<GymEvent[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const [editing, setEditing] = useState<GymEvent | "new" | null>(null);
  const [going, setGoing] = useState<{ event: GymEvent; people: EventAttendee[] | null } | null>(null);

  const load = useCallback(() => eventsApi.list(scope).then(setEvents).catch((e) => { setError(e.message); setEvents([]); }), [scope]);
  useEffect(() => { setEvents(null); load(); }, [load]);

  const run = async (id: string, fn: () => Promise<unknown>, ok: string) => {
    setBusy(id);
    setError(null);
    try {
      await fn();
      setNotice(ok);
      await load();
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(null);
    }
  };

  const showGoing = async (event: GymEvent) => {
    setGoing({ event, people: null });
    try {
      setGoing({ event, people: await eventsApi.attendees(event.id) });
    } catch (e) {
      setGoing(null);
      setError((e as Error).message);
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-2xl font-semibold text-[var(--text)]">Events</h1>
          <p className="mt-1 text-sm text-[var(--text-muted)]">
            {manage ? "Challenges, open days and workshops. Members can say they're coming." : "What's happening at your gym."}
          </p>
        </div>
        {manage && <Button onClick={() => setEditing("new")}><CalendarPlus /> New event</Button>}
      </div>

      <div role="tablist" aria-label="Which events" className="flex gap-1 border-b border-[var(--border)]">
        {(["upcoming", "past"] as const).map((s) => (
          <button key={s} type="button" role="tab" aria-selected={scope === s} onClick={() => setScope(s)}
            className={cn("min-h-11 border-b-2 px-4 text-sm font-medium outline-none focus-visible:ring-2 focus-visible:ring-[var(--ring)]",
              scope === s ? "border-[var(--primary)] text-[var(--text)]" : "border-transparent text-[var(--text-muted)] hover:text-[var(--text)]")}>
            {s === "upcoming" ? "Coming up" : "Past"}
          </button>
        ))}
      </div>
      {error && <Notice kind="error" onDismiss={() => setError(null)}>{error}</Notice>}
      {notice && <Notice kind="success" onDismiss={() => setNotice(null)}>{notice}</Notice>}

      {events === null ? <LoadingRow /> : events.length === 0 ? (
        <EmptyBlock title={scope === "upcoming" ? "No events coming up" : "No past events"}>
          {scope === "upcoming" && (manage ? "Add one and your members can tell you they're coming." : "When your gym plans one, it shows here.")}
        </EmptyBlock>
      ) : (
        <ul className="grid gap-4 lg:grid-cols-2">
          {events.map((e) => {
            const cancelled = e.status === "cancelled";
            const full = !!e.capacity && e.going_count >= e.capacity;
            const start = apiDate(e.starts_at);
            return (
              <li key={e.id} className="flex gap-4 border border-[var(--border)] bg-[var(--surface)] p-5">
                <div className="w-14 shrink-0 self-start bg-[var(--text)] py-2 text-center text-[var(--text-inverse)]" aria-hidden>
                  <span className="font-display block text-3xl leading-none">{start.getDate()}</span>
                  <span className="text-xs uppercase">{start.toLocaleDateString(appLocale(), { month: "short" })}</span>
                </div>
                <div className="min-w-0 flex-1 space-y-3">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <h2 className={cn("break-words text-lg font-semibold", cancelled && "line-through")}>{e.title}</h2>
                      {cancelled && <Badge variant="cancelled">Cancelled</Badge>}
                      {!cancelled && full && <Badge variant="expiring">Full</Badge>}
                    </div>
                    <p className="text-sm text-[var(--text-secondary)]">{when(e)}</p>
                    {e.location && <p className="mt-1 flex items-center gap-1.5 text-sm text-[var(--text-muted)]"><MapPin className="h-3.5 w-3.5 shrink-0" aria-hidden />{e.location}</p>}
                  </div>
                  {e.description && <p className="whitespace-pre-line break-words text-sm text-[var(--text-secondary)]">{e.description}</p>}
                  <div className="flex flex-wrap items-center gap-2">
                    {manage ? (
                      <Button variant="ghost" size="sm" className="px-2" onClick={() => showGoing(e)}>
                        <Users /> {e.going_count}{e.capacity ? ` of ${e.capacity}` : ""} going
                      </Button>
                    ) : (
                      <span className="mr-2 text-sm text-[var(--text-muted)]">{e.going_count}{e.capacity ? ` of ${e.capacity}` : ""} going</span>
                    )}
                    {manage && !cancelled && scope === "upcoming" && (
                      <>
                        <Button variant="secondary" size="sm" onClick={() => setEditing(e)}>Edit</Button>
                        <Button variant="ghost" size="sm" loading={busy === e.id}
                          onClick={() => confirm(`Cancel ${e.title}? Everyone who said they're coming will be told.`) &&
                            run(e.id, () => eventsApi.cancel(e.id), "Event cancelled.")}>Cancel event</Button>
                      </>
                    )}
                    {!manage && !cancelled && scope === "upcoming" && (
                      <Button size="sm" variant={e.my_rsvp ? "secondary" : "default"} loading={busy === e.id} disabled={full && !e.my_rsvp}
                        onClick={() => run(e.id, () => eventsApi.rsvp(e.id, !e.my_rsvp), e.my_rsvp ? "You're no longer on the list." : "You're going. See you there.")}>
                        {e.my_rsvp ? "Can't make it" : full ? "Full" : "I'm coming"}
                      </Button>
                    )}
                  </div>
                </div>
              </li>
            );
          })}
        </ul>
      )}

      {editing && (
        <EventForm event={editing === "new" ? null : editing} onClose={() => setEditing(null)}
          onSaved={(msg) => { setEditing(null); setNotice(msg); load(); }} />
      )}
      {going && (
        <Modal title={`Going to ${going.event.title}`} onClose={() => setGoing(null)}>
          {going.people === null ? <LoadingRow /> : going.people.length === 0 ? <EmptyBlock title="Nobody has joined yet" /> : (
            <ul className="divide-y divide-[var(--border)]">
              {going.people.map((p) => (
                <li key={p.member_id} className="flex items-center gap-3 py-3">
                  <Avatar className="h-11 w-11">{p.avatar_url && <AvatarImage src={p.avatar_url} alt="" />}<AvatarFallback>{getInitials(p.name)}</AvatarFallback></Avatar>
                  <span className="min-w-0"><span className="block truncate font-medium">{p.name}</span><span className="text-sm text-[var(--text-muted)]">{p.phone}</span></span>
                </li>
              ))}
            </ul>
          )}
        </Modal>
      )}
    </div>
  );
}

function EventForm({ event, onClose, onSaved }: { event: GymEvent | null; onClose: () => void; onSaved: (message: string) => void }) {
  const [form, setForm] = useState({
    title: event?.title ?? "", description: event?.description ?? "", location: event?.location ?? "",
    starts: toLocalInput(event?.starts_at), ends: toLocalInput(event?.ends_at), capacity: event?.capacity ? String(event.capacity) : "", notify: true,
  });
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const set = (k: keyof typeof form) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement>) => setForm((f) => ({ ...f, [k]: e.target.value }));

  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError(null);
    const data = {
      title: form.title.trim(), description: form.description.trim() || null, location: form.location.trim() || null,
      starts_at: new Date(form.starts).toISOString(), ends_at: form.ends ? new Date(form.ends).toISOString() : null,
      capacity: form.capacity ? Number(form.capacity) : null,
    };
    try {
      if (event) await eventsApi.update(event.id, data);
      else await eventsApi.create({ ...data, notify_members: form.notify });
      onSaved(event ? "Event updated." : "Event added.");
    } catch (err) {
      setError((err as Error).message);
      setBusy(false);
    }
  };

  return (
    <Modal title={event ? "Edit event" : "New event"} onClose={onClose}>
      <form onSubmit={save} className="space-y-4">
        <Field label="Name" htmlFor="event-title"><Input id="event-title" required minLength={2} maxLength={150} value={form.title} onChange={set("title")} autoFocus /></Field>
        <div className="grid gap-4 sm:grid-cols-2">
          <Field label="Starts" htmlFor="event-starts"><Input id="event-starts" type="datetime-local" required value={form.starts} onChange={set("starts")} /></Field>
          <Field label="Ends (optional)" htmlFor="event-ends"><Input id="event-ends" type="datetime-local" min={form.starts} value={form.ends} onChange={set("ends")} /></Field>
          <Field label="Where (optional)" htmlFor="event-location"><Input id="event-location" maxLength={200} value={form.location} onChange={set("location")} /></Field>
          <Field label="Places (optional)" htmlFor="event-capacity" hint="Leave empty for no limit."><Input id="event-capacity" type="number" min={1} max={10000} value={form.capacity} onChange={set("capacity")} /></Field>
        </div>
        <Field label="Details (optional)" htmlFor="event-description">
          <textarea id="event-description" rows={4} maxLength={4000} className={inputClass} value={form.description} onChange={set("description")} />
        </Field>
        {!event && (
          <label className="flex min-h-11 items-center gap-3 text-sm">
            <input type="checkbox" checked={form.notify} onChange={(e) => setForm((f) => ({ ...f, notify: e.target.checked }))} />
            Tell active members in the app
          </label>
        )}
        {error && <Notice kind="error">{error}</Notice>}
        <Button type="submit" className="w-full" loading={busy}>{event ? "Save changes" : "Add event"}</Button>
      </form>
    </Modal>
  );
}
