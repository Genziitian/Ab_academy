"use server";

import { revalidatePath } from "next/cache";
import { requireAdmin } from "@/lib/admin/auth";
import { createServerClient } from "@/lib/supabase/server";

function slugify(text: string) {
  return text
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 60);
}

/** Adds or updates a class or track. The app and website read these live. */
export async function saveCategoryAction(fd: FormData) {
  await requireAdmin();
  const supabase = await createServerClient();
  if (!supabase) return;

  const id = String(fd.get("id") ?? "").trim();
  const name = String(fd.get("name") ?? "").trim().slice(0, 60);
  if (!name) throw new Error("Name is required.");
  const kind = fd.get("kind") === "class" ? "class" : "track";
  const level = Number(fd.get("classLevel"));
  const row = {
    name,
    name_hi: String(fd.get("nameHi") ?? "").trim().slice(0, 60) || null,
    kind,
    class_level: kind === "class" && level >= 1 && level <= 12 ? level : null,
    sort_order: Number(fd.get("sortOrder") ?? 0) || 0,
    is_active: fd.get("isActive") !== null,
  };

  const { error } = id
    ? await supabase.from("categories").update(row).eq("id", id)
    : await supabase.from("categories").insert({ ...row, slug: `${slugify(name) || "category"}-${Date.now().toString(36)}` });
  if (error) throw new Error(error.message);

  revalidatePath("/admin/categories");
  revalidatePath("/", "layout");
}

/** Deletes a category; courses and students simply lose that tag. */
export async function deleteCategoryAction(fd: FormData) {
  await requireAdmin();
  const supabase = await createServerClient();
  if (!supabase) return;
  const { error } = await supabase.from("categories").delete().eq("id", String(fd.get("id") ?? ""));
  if (error) throw new Error(error.message);
  revalidatePath("/admin/categories");
  revalidatePath("/", "layout");
}
