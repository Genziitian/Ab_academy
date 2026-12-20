/**
 * Shown under the site header while the next page loads, so a click answers
 * at once. Faded in after a short delay: fast pages never flash it.
 */
export default function SiteLoading() {
  return (
    <div role="status" aria-live="polite" className="ab-loading mx-auto w-full max-w-6xl px-5 py-14 sm:px-8 sm:py-20">
      <span className="sr-only">Loading…</span>
      <div className="ab-skel h-3 w-40 rounded" />
      <div className="ab-skel mt-5 h-12 w-[32rem] max-w-full rounded-xl" />
      <div className="ab-skel mt-4 h-5 w-[26rem] max-w-[90%] rounded-md" />
      <div className="mt-10 grid gap-4 sm:grid-cols-3">
        {[0, 1, 2].map((i) => (
          <div key={i} className="ab-skel h-56 rounded-[20px]" />
        ))}
      </div>
    </div>
  );
}
