import Link from "next/link";
import { Suspense } from "react";
import { CourseSearch } from "@/components/CourseSearch";
import { CourseCard } from "@/components/CourseCard";
import { FaqList } from "@/components/CurriculumAccordion";
import { Eyebrow } from "@/components/ui";
import type { Course } from "@/lib/courses";
import type { Locale } from "@/lib/i18n/config";
import { courseTitle, subjectName } from "@/lib/i18n/content";
import type { Dict } from "@/lib/i18n/dictionaries";

/**
 * The course list, filtered by subject (?subject=Physics) and by search
 * (?q=maths) through the URL, so a filtered list can be shared.
 */
export function CoursesCatalog({
  courses,
  subject,
  query,
  t,
  locale,
}: {
  courses: Course[];
  subject: string | null;
  query: string;
  t: Dict;
  locale: Locale;
}) {
  const subjects = [...new Set(courses.flatMap((c) => c.subjects))];
  const words = query.toLowerCase().split(/\s+/).filter(Boolean);
  const matches = (c: Course) => {
    if (!words.length) return true;
    const text = [
      c.title,
      courseTitle(c, "en"),
      courseTitle(c, "hi"),
      ...c.subjects,
      ...c.subjects.map((s) => subjectName(s, "hi")),
      `class ${c.classLevel}`,
      c.description,
    ]
      .join(" ")
      .toLowerCase();
    return words.every((w) => text.includes(w));
  };
  const shown = courses.filter((c) => (!subject || c.subjects.includes(subject)) && matches(c));
  const keep = (s: string | null) => {
    const q = new URLSearchParams();
    if (s) q.set("subject", s);
    if (query) q.set("q", query);
    const qs = q.toString();
    return qs ? `/courses?${qs}` : "/courses";
  };
  const chip = (on: boolean) =>
    `inline-flex h-9 items-center whitespace-nowrap rounded-full border px-4 text-sm transition-colors ${
      on ? "border-ab-ink bg-ab-ink text-white" : "border-ab-rule bg-ab-panel text-ab-ink-2 hover:border-ab-rule-strong hover:text-ab-ink"
    }`;

  return (
    <>
      <section className="mx-auto max-w-[1280px] px-4 pb-10 pt-12 sm:px-6 lg:px-10 lg:pt-16">
        <Eyebrow>{t.nav.courses}</Eyebrow>
        <h1 className="ab-display mt-3 text-[40px] sm:text-[56px]">{t.catalog.title}</h1>
        <p className="mt-4 max-w-[620px] text-[17px] leading-[1.6] text-ab-ink-2">{t.catalog.lead}</p>
      </section>

      <section className="mx-auto max-w-[1280px] px-4 pb-20 sm:px-6 lg:px-10">
        <Suspense>
          <CourseSearch label={t.catalog.search} placeholder={t.catalog.searchHint} />
        </Suspense>
        <div className="mt-5 flex flex-wrap items-center gap-2 border-b border-ab-rule pb-5">
          <div className="no-scrollbar -mx-1 flex gap-2 overflow-x-auto px-1">
            <Link href={keep(null)} scroll={false} className={chip(!subject)}>
              {t.catalog.all}
            </Link>
            {subjects.map((s) => (
              <Link key={s} href={keep(s)} scroll={false} className={chip(subject === s)}>
                {subjectName(s, locale)}
              </Link>
            ))}
          </div>
          <span className="ab-num ml-auto text-[13px] text-ab-ink-3">{t.catalog.count(shown.length, courses.length)}</span>
        </div>

        {shown.length ? (
          <div className="mt-8 grid gap-5 sm:grid-cols-2 xl:grid-cols-3">
            {shown.map((course) => (
              <CourseCard key={course.slug} course={course} t={t} locale={locale} />
            ))}
          </div>
        ) : (
          <div className="mt-8 rounded-2xl border border-dashed border-ab-rule-strong py-16 text-center text-ab-ink-3">
            <p>{query ? t.catalog.noMatch(query) : t.catalog.empty}</p>
            {query ? (
              <Link href="/courses" className="mt-3 inline-block font-medium text-ab-ink underline underline-offset-4">
                {t.catalog.clearSearch}
              </Link>
            ) : null}
          </div>
        )}
      </section>

      <section className="border-t border-ab-rule bg-ab-panel">
        <div className="mx-auto grid max-w-[1280px] gap-10 px-4 py-16 sm:px-6 lg:grid-cols-[1fr_1.5fr] lg:px-10">
          <h2 className="ab-title text-[28px]">{t.catalog.faqTitle}</h2>
          <FaqList faqs={t.course.faqs} />
        </div>
      </section>
    </>
  );
}
