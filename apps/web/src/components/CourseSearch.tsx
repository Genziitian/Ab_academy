"use client";

import { usePathname, useRouter, useSearchParams } from "next/navigation";
import { useEffect, useRef, useState, useTransition } from "react";

/** Search box for the course list: updates ?q= as you type (the server filters). */
export function CourseSearch({ label, placeholder }: { label: string; placeholder: string }) {
  const router = useRouter();
  const pathname = usePathname();
  const params = useSearchParams();
  const [value, setValue] = useState(params.get("q") ?? "");
  const [pending, startTransition] = useTransition();
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);

  useEffect(() => () => {
    if (timer.current) clearTimeout(timer.current);
  }, []);

  function update(next: string) {
    setValue(next);
    if (timer.current) clearTimeout(timer.current);
    timer.current = setTimeout(() => {
      const q = new URLSearchParams(params.toString());
      if (next.trim()) q.set("q", next.trim());
      else q.delete("q");
      const qs = q.toString();
      startTransition(() => router.replace(qs ? `${pathname}?${qs}` : pathname, { scroll: false }));
    }, 200);
  }

  return (
    <form role="search" action={pathname} onSubmit={(e) => e.preventDefault()} className="relative w-full sm:max-w-[420px]">
      <label htmlFor="course-search" className="sr-only">
        {label}
      </label>
      <svg viewBox="0 0 24 24" width="18" height="18" aria-hidden className="pointer-events-none absolute left-4 top-1/2 -translate-y-1/2 text-ab-ink-3">
        <circle cx="11" cy="11" r="7" fill="none" stroke="currentColor" strokeWidth="2" />
        <path d="m20 20-3.5-3.5" stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
      </svg>
      <input
        id="course-search"
        name="q"
        type="search"
        value={value}
        onChange={(e) => update(e.target.value)}
        placeholder={placeholder}
        autoComplete="off"
        className={`h-12 w-full rounded-full border border-ab-rule bg-ab-panel pl-11 pr-4 text-[15px] text-ab-ink outline-none transition-colors placeholder:text-ab-ink-3 focus:border-ab-ink ${pending ? "opacity-70" : ""}`}
      />
    </form>
  );
}
