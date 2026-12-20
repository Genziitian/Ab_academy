"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { deleteCourse, publicUrl, saveCourse, uploadToBucket, setCourseCategories } from "@/lib/admin/data";
import { requireFullAdmin } from "@/lib/admin/auth";
import { THUMBNAIL_RATIOS, type ThumbnailRatio } from "@/lib/admin/types";

export async function saveCourseAction(formData: FormData) {
  await requireFullAdmin();

  const id = String(formData.get("id") ?? "").trim();
  const subjects = String(formData.get("subjects") ?? "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
  const teachers = String(formData.get("teachers") ?? "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);

  // A new file replaces the thumbnail; "remove" clears it; otherwise keep it.
  const image = formData.get("thumbnail");
  let thumbnailUrl: string | null | undefined = undefined;
  if (image instanceof File && image.size > 0) {
    const path = await uploadToBucket("course-thumbnails", image, "courses");
    thumbnailUrl = await publicUrl("course-thumbnails", path);
  } else if (formData.get("removeThumbnail") === "on") {
    thumbnailUrl = null;
  }

  const savedId = await saveCourse({
    id: id || undefined,
    thumbnailUrl,
    thumbnailRatio: (THUMBNAIL_RATIOS as string[]).includes(String(formData.get("thumbnailRatio")))
      ? (String(formData.get("thumbnailRatio")) as ThumbnailRatio)
      : "16:9",
    title: String(formData.get("title") ?? "").trim(),
    classLevel: Number(formData.get("classLevel") ?? 10),
    board: String(formData.get("board") ?? ""),
    medium: String(formData.get("medium") ?? "Hindi"),
    priceInr: Number(formData.get("priceInr") ?? 0),
    originalPriceInr: Number(formData.get("originalPriceInr") ?? 0),
    subjects,
    teachers,
    description: String(formData.get("description") ?? "").trim(),
    highlights: String(formData.get("highlights") ?? "")
      .split("\n")
      .map((s) => s.trim())
      .filter(Boolean),
    isPublished: formData.get("isPublished") === "on",
  });

  if (savedId && formData.get("categoriesShown") === "1") {
    await setCourseCategories(savedId, formData.getAll("category").map(String).filter(Boolean));
  }

  revalidatePath("/admin/courses", "layout");
  revalidatePath("/admin");
  revalidatePath("/", "layout");
}

export async function deleteCourseAction(formData: FormData) {
  await requireFullAdmin();
  await deleteCourse(String(formData.get("id") ?? ""));
  revalidatePath("/admin/courses");
  revalidatePath("/admin");
  revalidatePath("/", "layout");
  // Deleting from the course's own page leaves nothing to show there.
  if (formData.get("from") === "detail") redirect("/admin/courses");
}
