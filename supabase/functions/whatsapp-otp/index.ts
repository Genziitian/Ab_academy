// Supabase Auth "Send SMS" hook: delivers phone login codes on WhatsApp.
//
// Supabase creates the code and calls this function instead of an SMS
// provider. Set it in Dashboard → Authentication → Hooks → Send SMS (HTTPS):
//   URL     https://<project>.supabase.co/functions/v1/whatsapp-otp
//   Secret  generated there; store it as SEND_SMS_HOOK_SECRET.
// Requests are signed (Standard Webhooks); unsigned calls are refused.
//
// Limits per number: one code a minute, five an hour. A new number gets a
// new account automatically (Supabase does that on first verify).

import { createClient } from "jsr:@supabase/supabase-js@2";
import { checkSendLimit, LimitError, recordSend, sendWhatsAppCode } from "../_shared/whatsapp.ts";

// Errors go back with HTTP 200 and the real code inside the body: that is the
// only way Supabase Auth passes our message on to the student. A 429 or 503
// status makes Auth say "Service currently unavailable due to hook", and 400
// or 500 become other generic errors.
const hookError = (http_code: number, message: string) =>
  new Response(JSON.stringify({ error: { http_code, message } }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });

function b64ToBytes(b64: string) {
  return Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
}

/** Standard Webhooks signature check (what Supabase Auth hooks send). */
async function verified(req: Request, body: string) {
  const secret = (Deno.env.get("SEND_SMS_HOOK_SECRET") ?? "").replace(/^v1,/, "").replace(/^whsec_/, "");
  const id = req.headers.get("webhook-id");
  const timestamp = req.headers.get("webhook-timestamp");
  const signatures = req.headers.get("webhook-signature");
  if (!secret || !id || !timestamp || !signatures) return false;
  if (Math.abs(Date.now() / 1000 - Number(timestamp)) > 300) return false;
  const key = await crypto.subtle.importKey("raw", b64ToBytes(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(`${id}.${timestamp}.${body}`)));
  const expected = btoa(String.fromCharCode(...mac));
  return signatures.split(" ").some((s) => {
    const sig = s.split(",")[1] ?? "";
    if (sig.length !== expected.length) return false;
    let diff = 0;
    for (let i = 0; i < sig.length; i++) diff |= sig.charCodeAt(i) ^ expected.charCodeAt(i);
    return diff === 0;
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return hookError(405, "POST only.");
  const body = await req.text();
  if (!(await verified(req, body))) return hookError(401, "Unauthorized.");

  let payload: { user?: { phone?: string }; sms?: { otp?: string } };
  try {
    payload = JSON.parse(body);
  } catch {
    return hookError(400, "Bad request.");
  }
  const phone = String(payload.user?.phone ?? "").replace(/\D/g, "");
  const otp = String(payload.sms?.otp ?? "");
  if (!phone || !otp) return hookError(400, "Missing phone or code.");

  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });
  try {
    await checkSendLimit(db, phone);
    await sendWhatsAppCode(phone, otp);
    // Auth waits at most 5 s for this hook: answer first, record in the background.
    const record = recordSend(db, phone, "login").catch((err) => console.error("record send failed", err));
    // deno-lint-ignore no-explicit-any
    (globalThis as any).EdgeRuntime?.waitUntil?.(record);
    return new Response("{}", { headers: { "Content-Type": "application/json" } });
  } catch (e) {
    if (e instanceof LimitError) return hookError(e.status, e.message);
    console.error(e);
    return hookError(500, "Could not send the code on WhatsApp. Please try again.");
  }
});
