// Adds a WhatsApp number to the signed-in student's account, and joins
// accounts so one student never has two.
//
//   POST { action: "send",   phone }        → sends a code on WhatsApp
//   POST { action: "verify", phone, code }  → checks it, then:
//        - if another account already signs in with that number, everything
//          from it (courses, payments, progress, doubts…) moves into this
//          account and the other account is deleted;
//        - the number becomes this account's WhatsApp login.
//
// Proof of both: the student is signed in to this account (Google, email or
// WhatsApp) and has just received the code on the number. A typed email or
// number alone never merges anything.
//
// JWT verification is off at the gateway (new signing keys); the caller's
// token is checked here.

import { createClient } from "jsr:@supabase/supabase-js@2";
import { checkSendLimit, LimitError, normalizeIndianMobile, recordSend, sendWhatsAppCode } from "../_shared/whatsapp.ts";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
    },
  });

const CODE_MINUTES = 30;
const MAX_ATTEMPTS = 5;

async function sha256Hex(text: string) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function sixDigits() {
  const n = crypto.getRandomValues(new Uint32Array(1))[0] % 1_000_000;
  return String(n).padStart(6, "0");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return json({});
  if (req.method !== "POST") return json({ ok: false, error: "POST only." }, 405);

  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });
  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "") ?? "";
  const { data: who } = await db.auth.getUser(token);
  const me = who.user;
  if (!me) return json({ ok: false, error: "Please sign in again." }, 401);

  const body = await req.json().catch(() => ({}));
  const phone = normalizeIndianMobile(body.phone);
  if (!phone) return json({ ok: false, error: "Enter a valid 10-digit mobile number." }, 400);

  try {
    if (body.action === "send") {
      if ((me.phone ?? "") === phone) return json({ ok: true, already: true });
      await checkSendLimit(db, phone);
      const code = sixDigits();
      await db.from("link_codes").upsert({
        user_id: me.id,
        phone,
        code_hash: await sha256Hex(`${me.id}:${phone}:${code}`),
        attempts: 0,
        expires_at: new Date(Date.now() + CODE_MINUTES * 60_000).toISOString(),
      });
      await sendWhatsAppCode(phone, code);
      await recordSend(db, phone, "link");
      return json({ ok: true });
    }

    if (body.action === "verify") {
      const code = String(body.code ?? "").replace(/\D/g, "");
      const { data: row } = await db.from("link_codes").select("*").eq("user_id", me.id).maybeSingle();
      if (!row || row.phone !== phone || new Date(row.expires_at).getTime() < Date.now()) {
        return json({ ok: false, error: "This code has expired. Ask for a new one." }, 400);
      }
      if (row.attempts >= MAX_ATTEMPTS) {
        return json({ ok: false, error: "Too many wrong tries. Ask for a new code." }, 429);
      }
      if ((await sha256Hex(`${me.id}:${phone}:${code}`)) !== row.code_hash) {
        await db.from("link_codes").update({ attempts: row.attempts + 1 }).eq("user_id", me.id);
        return json({ ok: false, error: "Wrong code. Check WhatsApp and try again." }, 400);
      }
      await db.from("link_codes").delete().eq("user_id", me.id);

      // Another account with this number: join it into this one.
      const { data: otherId } = await db.rpc("user_id_by_phone", { p_phone: `+${phone}`, p_except: me.id });
      let merged = false;
      if (otherId) {
        const { error: mergeError } = await db.rpc("merge_accounts", { p_keep: me.id, p_drop: otherId });
        if (mergeError) {
          console.error("merge failed", mergeError.message);
          return json({ ok: false, error: "These accounts could not be joined. Please contact support." }, 409);
        }
        const { error: delError } = await db.auth.admin.deleteUser(otherId);
        if (delError) console.error("delete merged user failed", delError.message);
        merged = true;
      }

      const { error: phoneError } = await db.auth.admin.updateUserById(me.id, { phone, phone_confirm: true });
      if (phoneError) {
        console.error("set phone failed", phoneError.message);
        return json({ ok: false, error: "Could not save the number. Please try again." }, 500);
      }
      await db.from("profiles").update({ phone: `+${phone}` }).eq("id", me.id);
      return json({ ok: true, merged });
    }

    return json({ ok: false, error: "Unknown action." }, 400);
  } catch (e) {
    if (e instanceof LimitError) return json({ ok: false, error: e.message }, e.status);
    console.error(e);
    return json({ ok: false, error: "Something went wrong. Please try again." }, 500);
  }
});
