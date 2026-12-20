// Supabase Edge Function: confirm Google Play purchases, for the AB Academy
// app and the study app.
//
// Deploy:  supabase functions deploy play-billing --no-verify-jwt
// Secrets: supabase secrets set PLAY_PACKAGE_NAME=in.akhandbharatacademy.app,in.clientdomain.app \
//            PLAY_SA_EMAIL=play-billing@PROJECT.iam.gserviceaccount.com \
//            PLAY_SA_PRIVATE_KEY="$(jq -r .private_key key.json)"
//
// The service account needs, in Play Console → Users and permissions, access
// to this app with "View financial data" and "Manage orders and
// subscriptions". The Google Play Android Developer API must be enabled in
// its Google Cloud project.
//
//   POST { action: "verify", product_id, purchase_token }   (student's JWT)
//        Asks Google for the purchase, checks it is paid, for this app's
//        package and product, and made by the caller's account; then records
//        the order and payment and enrols. Safe to repeat for one purchase.
//        The app acknowledges the purchase only after this succeeds, so a
//        purchase that is never confirmed is refunded by Google in 3 days.
//
//   POST { action: "sync_refunds" }                       (service-role key)
//        Reads Play's voided purchases (refunds, chargebacks) from the last
//        30 days and revokes those courses. Run it daily, e.g. with pg_cron
//        + pg_net, or Supabase's scheduled functions.
//
// JWT verification is off at the gateway so "sync_refunds" can be called
// with the service-role key; "verify" checks the caller's token itself.

import { createClient, type SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { isServiceCaller } from "../_shared/service_caller.ts";
import { PLAY_API as API, playConfigured, playToken as googleToken } from "../_shared/google_play.ts";

// The apps this function serves, comma-separated. The app says which one it is.
const PACKAGES = (Deno.env.get("PLAY_PACKAGE_NAME") ?? "").split(",").map((p) => p.trim()).filter(Boolean);
const SERVICE_ROLE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

const admin = () => createClient(Deno.env.get("SUPABASE_URL")!, SERVICE_ROLE, { auth: { persistSession: false } });

async function sha256Hex(text: string) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function callerId(req: Request, db: SupabaseClient) {
  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) return null;
  const { data } = await db.auth.getUser(token);
  return data.user?.id ?? null;
}

type PlayPurchase = {
  purchaseState?: number; // 0 purchased, 1 cancelled, 2 pending
  orderId?: string;
  obfuscatedExternalAccountId?: string;
  purchaseTimeMillis?: string;
  regionCode?: string;
};

async function verify(req: Request, body: Record<string, unknown>) {
  const db = admin();
  const userId = await callerId(req, db);
  if (!userId) return json({ ok: false, error: "Sign in again to finish the purchase." }, 401);

  const pkg = body.package_name ? String(body.package_name) : PACKAGES.length === 1 ? PACKAGES[0] : "";
  if (!PACKAGES.includes(pkg)) return json({ ok: false, error: "Purchases are not set up for this app yet." }, 400);
  const productId = String(body.product_id ?? "");
  const token = String(body.purchase_token ?? "");
  if (!/^[a-z0-9][a-z0-9._]{0,138}$/.test(productId) || token.length < 10 || token.length > 4096) {
    return json({ ok: false, error: "Invalid purchase." }, 400);
  }

  const { data: course } = await db
    .from("courses")
    .select("id, price_inr, is_published")
    .eq("play_product_id", productId)
    .maybeSingle();
  if (!course) return json({ ok: false, error: "This course is no longer sold." }, 404);

  // Already recorded: fine for the same student (a repeat or restore), a
  // refusal for anyone else.
  const { data: existing } = await db
    .from("orders")
    .select("id, student_id, course_id, status")
    .eq("play_purchase_token", token)
    .maybeSingle();
  if (existing) {
    if (existing.student_id !== userId || existing.course_id !== course.id) {
      return json({ ok: false, error: "This purchase belongs to another account." }, 403);
    }
    if (existing.status === "refunded") {
      return json({ ok: false, error: "This purchase was refunded." }, 409);
    }
    await enrol(db, userId, course.id);
    return json({ ok: true });
  }

  // Ask Google. Never trust the app's word that a purchase happened.
  const res = await fetch(
    `${API}/${encodeURIComponent(pkg)}/purchases/products/${encodeURIComponent(productId)}/tokens/${
      encodeURIComponent(token)
    }`,
    { headers: { Authorization: `Bearer ${await googleToken()}` } },
  );
  if (res.status === 404 || res.status === 400) {
    return json({ ok: false, error: "Google Play does not know this purchase." }, 400);
  }
  if (!res.ok) return json({ ok: false, error: "Could not reach Google Play. Try again shortly." }, 502);
  const p = (await res.json()) as PlayPurchase;

  if (p.purchaseState === 2) return json({ ok: false, error: "Payment is still pending." }, 409);
  if (p.purchaseState !== 0) return json({ ok: false, error: "This purchase was cancelled." }, 409);
  if (p.obfuscatedExternalAccountId !== (await sha256Hex(userId))) {
    return json({ ok: false, error: "This purchase belongs to another account." }, 403);
  }

  const { data: order, error: orderError } = await db
    .from("orders")
    .insert({
      student_id: userId,
      course_id: course.id,
      amount_inr: course.price_inr,
      status: "paid",
      provider: "google_play",
      play_purchase_token: token,
      play_order_id: p.orderId ?? null,
      play_package: pkg,
      paid_at: new Date(Number(p.purchaseTimeMillis ?? Date.now())).toISOString(),
    })
    .select("id")
    .single();
  if (orderError) {
    // Lost a race with a parallel call for the same token: that one recorded it.
    if (orderError.code === "23505") {
      await enrol(db, userId, course.id);
      return json({ ok: true });
    }
    return json({ ok: false, error: "Could not record the purchase." }, 500);
  }

  await db.from("payments").insert({
    order_id: order.id,
    play_order_id: p.orderId ?? null,
    amount_inr: course.price_inr,
    status: "captured",
    raw_payload: { purchaseState: p.purchaseState, orderId: p.orderId, regionCode: p.regionCode },
  });
  await enrol(db, userId, course.id);
  return json({ ok: true });
}

async function enrol(db: SupabaseClient, studentId: string, courseId: string) {
  const { data: batch } = await db
    .from("course_batches")
    .select("id")
    .eq("course_id", courseId)
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  const { error } = await db.from("enrollments").upsert(
    { student_id: studentId, course_id: courseId, batch_id: batch?.id ?? null, status: "active" },
    { onConflict: "student_id,course_id" },
  );
  if (error) throw new Error(error.message);
}

async function syncRefunds(req: Request) {
  if (!(await isServiceCaller(req))) return json({ ok: false }, 401);
  const db = admin();
  const auth = { Authorization: `Bearer ${await googleToken()}` };
  // Google keeps voided purchases for 30 days and refuses an older start.
  const since = Date.now() - 29 * 24 * 3600_000;
  let revoked = 0;
  for (const pkg of PACKAGES) {
    let pageToken = "";
    do {
      const url = new URL(`${API}/${encodeURIComponent(pkg)}/purchases/voidedpurchases`);
      url.searchParams.set("startTime", String(since));
      url.searchParams.set("maxResults", "1000");
      if (pageToken) url.searchParams.set("token", pageToken);
      const res = await fetch(url, { headers: auth });
      if (!res.ok) {
        const reason = (await res.text()).slice(0, 300);
        return json({ ok: false, error: `Google Play returned ${res.status}: ${reason}` }, 502);
      }
      const body = await res.json();
      for (const v of body.voidedPurchases ?? []) {
        const { data } = await db.rpc("revoke_play_order", { p_purchase_token: v.purchaseToken });
        if (data) revoked++;
      }
      pageToken = body.tokenPagination?.nextPageToken ?? "";
    } while (pageToken);
  }
  return json({ ok: true, revoked });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ ok: false, error: "POST only." }, 405);
  if (!PACKAGES.length || !playConfigured()) {
    return json({ ok: false, error: "Purchases are not set up on the server yet." }, 503);
  }
  try {
    const body = await req.json().catch(() => ({}));
    switch (body.action) {
      case "verify":
        return await verify(req, body);
      case "sync_refunds":
        return await syncRefunds(req);
      default:
        return json({ ok: false, error: "Unknown action." }, 400);
    }
  } catch (e) {
    console.error(e);
    return json({ ok: false, error: "Something went wrong. Try again." }, 500);
  }
});
