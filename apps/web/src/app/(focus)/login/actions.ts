"use server";

import { redirect } from "next/navigation";
import { getT } from "@/lib/i18n/server";
import { safeNext as safePath } from "@/lib/safe-next";

const safeNext = (value: FormDataEntryValue | null, fallback: string) => safePath(value, fallback);
import { siteOrigin } from "@/lib/site-origin";
import { createServerClient } from "@/lib/supabase/server";

export type LoginState = { error?: string; sent?: boolean; phone?: string; sentAt?: number };

/** Plain words for the auth errors students can hit; the WhatsApp hook's own
 *  messages (wait a minute, too many codes, not on WhatsApp) pass through. */
function otpError(error: { code?: string; message: string }, e: Awaited<ReturnType<typeof errs>>) {
  switch (error.code) {
    case "otp_expired":
    case "invalid_otp":
      return e.expired;
    case "over_sms_send_rate_limit":
    case "over_request_rate_limit":
      return e.wait;
    case "phone_provider_disabled":
      return e.notReady;
    case "otp_disabled":
    case "signup_disabled":
      return e.noAccount;
  }
  return error.message || e.generic;
}

/** Error messages in the visitor's language. */
async function errs() {
  return (await getT()).t.login.errors;
}

/**
 * Email + password sign-in, used by /access for teachers and admins. Accounts
 * without a staff role (e.g. a demo student) go to the student dashboard.
 */
export async function signInWithPassword(
  _prev: LoginState,
  formData: FormData,
): Promise<LoginState> {
  const e = await errs();
  const email = String(formData.get("email") ?? "").trim();
  const password = String(formData.get("password") ?? "");
  const next = safeNext(formData.get("next"), "/admin");

  if (!email || !password) return { error: e.required };

  const supabase = await createServerClient();
  if (!supabase) return { error: e.config };

  const { data, error } = await supabase.auth.signInWithPassword({ email, password });
  // One message for every failure, so the form does not reveal which emails
  // have accounts. Supabase rate-limits repeated attempts.
  if (error || !data.user) return { error: e.wrong };

  const { data: profile } = await supabase
    .from("profiles")
    .select("role")
    .eq("id", data.user.id)
    .maybeSingle();
  const staff = ["teacher", "admin", "super_admin"].includes(profile?.role ?? "");

  // Students (e.g. the Play review account) go where they were headed,
  // never into the console.
  redirect(staff ? next : next.startsWith("/admin") ? "/dashboard" : next);
}

/** Student sign-in: phone OTP. Step 1 — send the code. */
export async function sendPhoneOtp(
  _prev: LoginState,
  formData: FormData,
): Promise<LoginState> {
  const e = await errs();
  const raw = String(formData.get("phone") ?? "").replace(/\D/g, "");
  if (!/^[6-9]\d{9}$/.test(raw.slice(-10))) return { error: e.phone };
  const phone = `+91${raw.slice(-10)}`;

  const supabase = await createServerClient();
  if (!supabase) return { error: e.config };

  // "Log in" never creates an account; "Create account" does, but only once
  // the code is verified (phone auto-confirm is off).
  const signup = formData.get("intent") === "signup";
  const { error } = await supabase.auth.signInWithOtp({ phone, options: { shouldCreateUser: signup } });
  if (error) return { error: otpError(error, e), sent: formData.get("resend") === "1" ? true : undefined, phone };

  return { sent: true, phone, sentAt: Date.now() };
}

/** Student sign-in: phone OTP. Step 2 — check the code and start a session. */
export async function verifyPhoneOtp(
  _prev: LoginState,
  formData: FormData,
): Promise<LoginState> {
  const e = await errs();
  const phone = String(formData.get("phone") ?? "");
  const token = String(formData.get("token") ?? "").replace(/\D/g, "");
  const next = safeNext(formData.get("next"), "/dashboard");

  if (token.length !== 6) return { sent: true, phone, error: e.code };

  const supabase = await createServerClient();
  if (!supabase) return { error: e.config };

  const { error } = await supabase.auth.verifyOtp({ phone, token, type: "sms" });
  if (error) return { sent: true, phone, error: otpError(error, e) };

  redirect(next);
}

/**
 * Google sign-in. Returns a consent URL that we redirect to; Google then sends
 * the user back to /auth/callback, which swaps the code for a session cookie.
 *
 * The PKCE verifier is written to a cookie here — that only works because this
 * is a Server Action. Calling it from a Server Component would silently drop
 * the cookie and the callback would fail to exchange the code.
 */
export async function signInWithGoogle(
  _prev: LoginState,
  formData: FormData,
): Promise<LoginState> {
  const e = await errs();
  const next = safeNext(formData.get("next"), "/dashboard");

  const supabase = await createServerClient();
  if (!supabase) return { error: e.config };

  const { data, error } = await supabase.auth.signInWithOAuth({
    provider: "google",
    options: {
      redirectTo: `${await siteOrigin()}/auth/callback?next=${encodeURIComponent(next)}`,
    },
  });

  if (error) return { error: error.message };
  if (!data.url) return { error: e.google };

  redirect(data.url);
}
