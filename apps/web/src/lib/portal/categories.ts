import { cache } from "react";
import { createServerClient } from "@/lib/supabase/server";

/** Mirrors `public.categories`: a class (Class 9–12) or a track such as
 *  Bihar Board or Reasoning, managed under Admin → Categories. */
export type Category = {
  id: string;
  slug: string;
  name: string;
  name_hi: string | null;
  kind: "class" | "track";
  class_level: number | null;
  sort_order: number;
  is_active: boolean;
};

/** Active categories in the admin's order. */
export const getActiveCategories = cache(async (): Promise<Category[]> => {
  const supabase = await createServerClient();
  if (!supabase) return [];
  const { data } = await supabase
    .from("categories")
    .select("id, slug, name, name_hi, kind, class_level, sort_order, is_active")
    .eq("is_active", true)
    .order("sort_order")
    .order("name");
  return (data ?? []) as Category[];
});

/** Category ids for every course, keyed by course id. */
export const getCourseCategoryMap = cache(async (): Promise<Map<string, string[]>> => {
  const supabase = await createServerClient();
  const map = new Map<string, string[]>();
  if (!supabase) return map;
  const { data } = await supabase.from("course_categories").select("course_id, category_id");
  for (const row of data ?? []) {
    const list = map.get(row.course_id) ?? [];
    list.push(row.category_id);
    map.set(row.course_id, list);
  }
  return map;
});

/** Splits courses into those tagged with one of the student's categories and
 *  the rest (free first). No categories yet: everything is recommended. */
export function splitForStudent<T extends { id?: string; price?: number }>(
  courses: T[],
  studentCategoryIds: string[],
  courseCategories: Map<string, string[]>,
): { recommended: T[]; others: T[] } {
  if (!studentCategoryIds.length) return { recommended: courses, others: [] };
  const mine = new Set(studentCategoryIds);
  const recommended: T[] = [];
  const others: T[] = [];
  for (const c of courses) {
    ((courseCategories.get(c.id ?? "") ?? []).some((id) => mine.has(id)) ? recommended : others).push(c);
  }
  others.sort((a, b) => (a.price ?? 0) - (b.price ?? 0));
  return { recommended, others };
}
