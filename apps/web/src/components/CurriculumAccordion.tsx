"use client";

import { useT } from "@/lib/i18n/client";

/** The six parts every crash course has, in order. */
export function CourseSections({ subject }: { subject: string }) {
  const t = useT();
  const parts = t.course.sections;

  return (
    <section className="mt-14">
      <h2 className="ab-title text-[26px]">{t.course.curriculumTitle}</h2>
      <p className="ab-num mt-1.5 text-[13px] text-ab-ink-3">{t.course.partsCount(parts.length, subject)}</p>
      <ol className="mt-5 overflow-hidden rounded-2xl border border-ab-rule bg-ab-panel">
        {parts.map(([title, body], index) => (
          <li key={title} className={`flex gap-4 px-5 py-4 ${index ? "border-t border-ab-rule" : ""}`}>
            <span className="ab-num w-7 shrink-0 pt-0.5 text-[13px] text-ab-ink-3">{String(index + 1).padStart(2, "0")}</span>
            <span className="min-w-0 flex-1">
              <span className="block text-[15px] font-medium text-ab-ink">{title}</span>
              <span className="mt-0.5 block text-sm leading-[1.55] text-ab-ink-2">{body}</span>
            </span>
          </li>
        ))}
      </ol>
    </section>
  );
}

export function FaqList({ faqs }: { faqs: [string, string][] }) {
  return (
    <div className="mt-5 overflow-hidden rounded-2xl border border-ab-rule bg-ab-panel">
      {faqs.map(([q, a], i) => (
        <details key={q} open={i === 0} className="group border-b border-ab-rule last:border-b-0">
          <summary className="flex cursor-pointer list-none justify-between gap-4 px-5 py-4 text-[15px] font-medium text-ab-ink">
            {q}
            <span className="relative mt-1 size-3.5 shrink-0 text-ab-ink-3" aria-hidden>
              <span className="absolute inset-x-0 top-1/2 h-px -translate-y-1/2 bg-current" />
              <span className="absolute inset-y-0 left-1/2 w-px -translate-x-1/2 bg-current transition-transform group-open:scale-y-0" />
            </span>
          </summary>
          <p className="px-5 pb-5 text-[15px] leading-[1.6] text-ab-ink-2">{a}</p>
        </details>
      ))}
    </div>
  );
}
