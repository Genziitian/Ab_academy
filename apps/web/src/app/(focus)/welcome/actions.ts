"use server";

import { FunctionRegion } from "@supabase/supabase-js";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { getT } from "@/lib/i18n/server";
import { safeNext } from "@/lib/safe-next";
import { createServerClient } from "@/lib/supabase/server";

export type ProfileState = { error?: string; saved?: boolean };

/**
 * Saves name, optional email, class and tracks through `set_my_profile`,
 * which also refuses an email that already belongs to another account.
 */
export async function saveStudentProfile(_prev: ProfileState, fd: FormData): Promise<ProfileState> {
  const w = (await getT()).t.welcome;
  const supabase = await createServerClient();
  if (!supabase) return { error: w.generic };

  const name = String(fd.get("name") ?? "").trim().slice(0, 80);
  const email = String(fd.get("email") ?? "").trim();
  const classId = String(fd.get("classId") ?? "");
  const tracks = fd.getAll("track").map(String).filter(Boolean);
  const mode = String(fd.get("mode") ?? "welcome");

  if (!name) return { error: w.errName };
  if (!classId) return { error: w.errClass };
  if (email && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return { error: w.errEmail };

  const { data, error } = await supabase.rpc("set_my_profile", {
    p_full_name: name,
    p_email: email || null,
    p_category_ids: [classId, ...tracks],
  });
  if (error) return { error: error.message || w.generic };
  if (data === "email_taken") return { error: w.emailTaken };

  revalidatePath("/", "layout");
  if (mode === "edit") return { saved: true };
  redirect(safeNext(fd.get("next"), "/dashboard"));
}

export type LinkState = { error?: string; sent?: boolean; phone?: string; done?: boolean; merged?: boolean };

/** Calls the `account-link` Edge Function with the signed-in session. */
async function accountLink(body: Record<string, string>): Promise<{ ok: boolean; error?: string; merged?: boolean }> {
  const w = (await getT()).t.welcome;
  const supabase = await createServerClient();
  if (!supabase) return { ok: false, error: w.generic };
  const { data, error } = await supabase.functions.invoke("account-link", {
    body,
    // Run next to the database (Seoul), not near the caller.
    region: FunctionRegion.ApNortheast2,
  });
  if (error) {
    // FunctionsHttpError carries the response; read our { error } message.
    let message = w.generic;
    const ctx = (error as { context?: Response }).context;
    if (ctx && typeof ctx.json === "function") {
      try {
        const j = await ctx.json();
        if (j?.error) message = String(j.error);
      } catch {}
    }
    return { ok: false, error: message };
  }
  return { ok: Boolean(data?.ok), merged: Boolean(data?.merged), error: data?.error };
}

function tenDigits(input: string) {
  const raw = String(input ?? "").replace(/\D/g, "");
  return raw.length >= 10 ? raw.slice(-10) : "";
}

/** Add a WhatsApp number, step 1: send the code. */
export async function sendLinkCode(phoneInput: string): Promise<LinkState> {
  const phone = tenDigits(phoneInput);
  if (!/^[6-9]\d{9}$/.test(phone)) return { error: (await getT()).t.login.errors.phone };
  const r = await accountLink({ action: "send", phone });
  return r.ok ? { sent: true, phone } : { phone, error: r.error };
}

/** Step 2: check the code. Joins an existing account with that number. */
export async function verifyLinkCode(phoneInput: string, codeInput: string): Promise<LinkState> {
  const phone = tenDigits(phoneInput);
  const code = String(codeInput ?? "").replace(/\D/g, "");
  if (code.length !== 6) return { sent: true, phone, error: (await getT()).t.login.errors.code };
  const r = await accountLink({ action: "verify", phone, code });
  if (!r.ok) return { sent: true, phone, error: r.error };
  revalidatePath("/", "layout");
  return { done: true, merged: r.merged, phone };
}
