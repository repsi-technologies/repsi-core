// Shown while a route's server payload streams in. A thin bar at the top instead of a full-screen
// splash, so moving between pages doesn't blank the screen.
export default function RootLoading() {
  return (
    <div role="progressbar" aria-label="Loading" className="fixed inset-x-0 top-0 z-[100] h-0.5 overflow-hidden bg-[var(--primary)]/15">
      <div className="h-full w-1/3 animate-pulse rounded-full bg-[var(--primary)]" />
    </div>
  );
}
