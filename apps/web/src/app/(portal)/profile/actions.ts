"use server";

import { revalidatePath } from "next/cache";
import { createServerClient } from "@/lib/supabase/server";

/** Saves the student's study language. Name, class and tracks are saved by
 *  ProfileForm through `set_my_profile`. */
export async function saveProfileAction(fd: FormData) {
  const supabase = await createServerClient();
  const { data } = (await supabase?.auth.getUser()) ?? { data: { user: null } };
  if (!supabase || !data.user) throw new Error("Sign in again.");
  const medium = String(fd.get("medium") ?? "");
  await supabase.from("student_profiles").upsert(
    {
      user_id: data.user.id,
      medium: ["Hindi", "Hinglish", "English"].includes(medium) ? medium : null,
    },
    { onConflict: "user_id" },
  );
  revalidatePath("/", "layout");
}
