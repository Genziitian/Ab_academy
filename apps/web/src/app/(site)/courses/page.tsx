import { CoursesCatalog } from "@/components/CoursesCatalog";
import { listCourses } from "@/lib/catalog";
import { getT } from "@/lib/i18n/server";

export const metadata = {
  title: "Courses",
  description: "Class 12 crash courses — recorded lectures, premium notes, the most important questions and a subject summary.",
};

export default async function CoursesPage({ searchParams }: { searchParams: Promise<{ subject?: string; q?: string }> }) {
  const [{ subject, q }, courses, { t, locale }] = await Promise.all([searchParams, listCourses(), getT()]);
  const valid = subject && courses.some((c) => c.subjects.includes(subject)) ? subject : null;
  const query = (q ?? "").trim().slice(0, 80);
  return <CoursesCatalog courses={courses} subject={valid} query={query} t={t} locale={locale} />;
}
