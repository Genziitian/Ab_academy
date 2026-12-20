/**
 * Shown the moment a student clicks to another portal page, inside the same
 * sidebar frame, while the page loads its data. Without it the old page stayed
 * on screen with no sign the click had worked.
 */
export default function PortalLoading() {
  return (
    <div role="status" aria-live="polite" className="ab-loading">
      <span className="sr-only">Loading…</span>
      <div className="px-4 pb-2 pt-7 sm:px-8 lg:pt-9">
        <div className="ab-skel h-8 w-64 max-w-[70%] rounded-lg" />
        <div className="ab-skel mt-3 h-4 w-80 max-w-[85%] rounded-md" />
      </div>
      <div className="flex flex-col gap-6 px-4 pb-16 pt-5 sm:px-8">
        <div className="grid grid-cols-2 gap-2.5 sm:gap-3 xl:grid-cols-4">
          {[0, 1, 2, 3].map((i) => (
            <div key={i} className="ab-skel h-[132px] rounded-[20px]" />
          ))}
        </div>
        <div className="grid gap-3 lg:grid-cols-[1.4fr_1fr]">
          <div className="ab-skel h-[260px] rounded-[20px]" />
          <div className="ab-skel h-[260px] rounded-[20px]" />
        </div>
      </div>
    </div>
  );
}
