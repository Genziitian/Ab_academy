import { cache } from "react";
import { redirect } from "next/navigation";
import { initials } from "@/lib/courses";
import { createServerClient, getSessionUser, hasSupabaseEnv } from "@/lib/supabase/server";

export type Student = {
  id: string;
  name: string;
  firstName: string;
  initials: string;
  phone: string | null;
  email: string | null;
  classLevel: number | null;
  board: string;
  medium: string | null;
  stream: string | null;
  /** "Class 12", used under the name in the top bar. */
  summary: string;
  /** The student's class and "also preparing for" categories. */
  categoryIds: string[];
  /** True until a name and a class are saved: the portal sends them to /welcome. */
  needsProfile: boolean;
};

const DEMO: Omit<Student, "summary" | "initials" | "firstName"> = {
  categoryIds: [],
  needsProfile: false,
  id: "demo",
  name: "Rahul Kumar",
  phone: "+91 98765 43210",
  email: null,
  classLevel: 12,
  board: "",
  medium: "Hindi",
  stream: "Science",
};

function finish(s: Omit<Student, "summary" | "initials" | "firstName">): Student {
  const parts = [s.classLevel ? `Class ${s.classLevel}` : null].filter(Boolean);
  return {
    ...s,
    firstName: s.name.split(" ")[0] ?? s.name,
    initials: initials(s.name) || "ST",
    summary: parts.join(" · "),
  };
}

/**
 * The signed-in student, or a redirect to /login. Without Supabase the portal
 * runs as a demo student so every page can be previewed.
 *
 * Wrapped in `cache` so the layout and the page share one lookup per request.
 */
export const getStudent = cache(async (): Promise<Student> => {
  if (!hasSupabaseEnv()) return finish(DEMO);

  const supabase = await createServerClient();
  if (!supabase) return finish(DEMO);

  const user = await getSessionUser();
  if (!user) redirect("/login?next=/dashboard");

  const [{ data: profile }, { data: details }, { data: cats }] = await Promise.all([
    supabase.from("profiles").select("full_name, phone, email").eq("id", user.id).maybeSingle(),
    supabase
      .from("student_profiles")
      .select("class_level, board, medium, stream")
      .eq("user_id", user.id)
      .maybeSingle(),
    supabase.from("student_categories").select("category_id, categories ( kind )").eq("user_id", user.id),
  ]);
  const catRows = (cats ?? []) as unknown as { category_id: string; categories: { kind: string } | null }[];
  const hasClass = catRows.some((r) => r.categories?.kind === "class");
  const savedName = profile?.full_name?.trim() ?? "";

  return finish({
    id: user.id,
    categoryIds: catRows.map((r) => r.category_id),
    needsProfile: !savedName || !hasClass,
    name: savedName || user.fullName || user.email || "Student",
    phone: profile?.phone ?? (user.phone ? `+${user.phone.replace(/^\+/, "")}` : null),
    email: user.email ?? profile?.email ?? null,
    classLevel: details?.class_level ?? null,
    board: details?.board ?? "",
    medium: details?.medium ?? null,
    stream: details?.stream ?? null,
  });
});

export function isPortalDemo() {
  return !hasSupabaseEnv();
}
