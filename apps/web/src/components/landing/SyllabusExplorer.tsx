"use client";

import { useState } from "react";
import { Check } from "@/components/ui";
import { useT } from "@/lib/i18n/client";
import type { SubjectKey } from "@/lib/landing";

const SUBJECTS: SubjectKey[] = ["Physics", "Chemistry", "Maths"];
const pad = (n: number) => String(n).padStart(2, "0");

/** The six parts every crash course has; choose one to read what it covers. */
export function SyllabusExplorer() {
  const t = useT();
  const parts = t.course.sections;
  const [sel, setSel] = useState(0);
  const [title, body] = parts[sel];

  return (
    <div className="grid gap-5 lg:grid-cols-[1fr_380px]">
      <div className="self-start overflow-hidden rounded-2xl border border-ab-rule bg-ab-panel">
        <div className="flex flex-wrap items-center justify-between gap-3 border-b border-ab-rule px-5 py-4">
          <span className="text-[15px] font-medium text-ab-ink">{SUBJECTS.map((s) => t.common.subjects[s]).join(" · ")}</span>
          <span className="ab-num text-[13px] text-ab-ink-3">
            {parts.length} {t.course.statChapters}
          </span>
        </div>

        <ol className="grid sm:grid-cols-2">
          {parts.map(([name], i) => {
            const on = i === sel;
            return (
              <li key={name} className="border-b border-ab-rule sm:odd:border-r sm:[&:nth-last-child(-n+2)]:border-b-0 last:border-b-0">
                <button
                  type="button"
                  aria-pressed={on}
                  onClick={() => setSel(i)}
                  className={`flex w-full items-center gap-4 px-5 py-3.5 text-left transition-colors ${on ? "bg-ab-canvas" : "hover:bg-ab-canvas/60"}`}
                >
                  <span className={`ab-num w-7 shrink-0 text-[13px] ${on ? "text-ab-accent-ink" : "text-ab-ink-3"}`}>{pad(i + 1)}</span>
                  <span className={`min-w-0 flex-1 text-[15px] ${on ? "font-medium text-ab-ink" : "text-ab-ink-2"}`}>{name}</span>
                  <span className={`size-1.5 shrink-0 rounded-full ${on ? "bg-ab-accent" : "bg-transparent"}`} />
                </button>
              </li>
            );
          })}
        </ol>
      </div>

      <div className="flex flex-col rounded-2xl bg-ab-ink p-6 text-white sm:p-7 lg:sticky lg:top-24 lg:self-start" aria-live="polite">
        <p className="ab-num text-[13px] text-white/50">
          {t.home.chapter} {pad(sel + 1)}
        </p>
        <h3 className="ab-title mt-3 text-[28px] sm:text-[32px]">{title}</h3>
        <p className="mt-3 text-[15px] leading-[1.6] text-white/75">{body}</p>
        <dl className="mt-8">
          {SUBJECTS.map((s) => (
            <div key={s} className="flex items-center justify-between border-t border-white/10 py-3.5">
              <dt className="text-white/75">{t.common.crashCourse(t.common.subjects[s])}</dt>
              <dd className="flex items-center gap-1.5 text-sm text-white">
                <Check size={14} className="text-ab-accent" />
                {t.home.includedValue}
              </dd>
            </div>
          ))}
        </dl>
      </div>
    </div>
  );
}
