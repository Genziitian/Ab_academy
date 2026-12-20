import { NextResponse } from "next/server";
import { siteOrigin } from "@/lib/site-origin";
import { createServerClient } from "@/lib/supabase/server";

export async function POST() {
  const supabase = await createServerClient();
  if (supabase) await supabase.auth.signOut();
  // 303 so the browser follows with a GET rather than re-POSTing to /login.
  return NextResponse.redirect(`${await siteOrigin()}/login`, 303);
}
