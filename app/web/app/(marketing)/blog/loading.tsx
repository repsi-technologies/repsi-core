// Shown while a page that reads live data is on its way: a thin bar at the top instead of a
// full-screen splash. Only the blog and gym pages have one. At the root of the site it made every
// ready-built page (home, pricing) stay blank until all of it had arrived.
export default function PageLoading() {
  return (
    <div role="progressbar" aria-label="Loading" className="fixed inset-x-0 top-0 z-[100] h-0.5 overflow-hidden bg-[var(--primary)]/15">
      <div className="h-full w-1/3 animate-pulse rounded-full bg-[var(--primary)]" />
    </div>
  );
}
