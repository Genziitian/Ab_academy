// WhatsApp login codes through Meta's Cloud API, with the send limits every
// code shares: one minute between codes and three per number per hour (the
// first code and two resends).
//
// Secrets: WHATSAPP_TOKEN, WHATSAPP_PHONE_NUMBER_ID, WHATSAPP_TEMPLATE,
// WHATSAPP_TEMPLATE_LANG (supabase secrets set --env-file .env.whatsapp).

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

const GRAPH = "https://graph.facebook.com/v23.0";
export const RESEND_AFTER_SECONDS = 60;
export const MAX_PER_HOUR = 3;

/** "+91 98765-43210", "919876543210", "9876543210" → "919876543210"; null if not a valid Indian mobile. */
export function normalizeIndianMobile(input: string): string | null {
  const digits = String(input ?? "").replace(/\D/g, "");
  const local = digits.length === 12 && digits.startsWith("91") ? digits.slice(2) : digits.length === 10 ? digits : null;
  return local && /^[6-9]\d{9}$/.test(local) ? `91${local}` : null;
}

export class LimitError extends Error {
  constructor(message: string, readonly status = 429) {
    super(message);
  }
}

/** Throws LimitError when this number may not get another code yet. */
export async function checkSendLimit(db: SupabaseClient, phone: string) {
  const hourAgo = new Date(Date.now() - 3600_000).toISOString();
  const { data, error } = await db
    .from("otp_sends")
    .select("sent_at")
    .eq("phone", phone)
    .gte("sent_at", hourAgo)
    .order("sent_at", { ascending: false });
  if (error) throw error;
  const sends = data ?? [];
  if (sends.length && Date.now() - new Date(sends[0].sent_at).getTime() < RESEND_AFTER_SECONDS * 1000) {
    throw new LimitError("Please wait a minute before asking for a new code.");
  }
  if (sends.length >= MAX_PER_HOUR) {
    throw new LimitError("Too many codes for this number. Please try again in an hour.");
  }
}

export async function recordSend(db: SupabaseClient, phone: string, purpose: "login" | "link") {
  await db.from("otp_sends").insert({ phone, purpose });
  // Now and then, drop week-old history.
  if (Math.random() < 0.02) await db.rpc("prune_otp_sends");
}

/** Sends the approved authentication template with the code. `to` is digits only, e.g. 919876543210. */
export async function sendWhatsAppCode(to: string, code: string) {
  const token = Deno.env.get("WHATSAPP_TOKEN");
  const phoneId = Deno.env.get("WHATSAPP_PHONE_NUMBER_ID");
  const template = Deno.env.get("WHATSAPP_TEMPLATE");
  if (!token || !phoneId || !template) throw new Error("WhatsApp is not set up on the server.");
  const res = await fetch(`${GRAPH}/${phoneId}/messages`, {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      messaging_product: "whatsapp",
      to,
      type: "template",
      template: {
        name: template,
        language: { code: Deno.env.get("WHATSAPP_TEMPLATE_LANG") ?? "en" },
        components: [
          { type: "body", parameters: [{ type: "text", text: code }] },
          // The "Copy code" button carries the code too.
          { type: "button", sub_type: "url", index: "0", parameters: [{ type: "text", text: code }] },
        ],
      },
    }),
  });
  if (!res.ok) {
    const detail = await res.text();
    console.error("WhatsApp send failed", res.status, detail.slice(0, 500));
    // 131026: not a WhatsApp number / cannot receive.
    if (detail.includes("131026")) {
      throw new LimitError("This number is not on WhatsApp. Check the number and try again.", 400);
    }
    throw new Error("Could not send the WhatsApp message.");
  }
}
