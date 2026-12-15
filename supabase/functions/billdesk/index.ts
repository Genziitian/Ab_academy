// Supabase Edge Function: sell courses in the AB Academy app through
// BillDesk, as the alternative to Google Play Billing in Google's "user
// choice billing" programme for India. Purchases where the student picks
// Google Play instead go through the play-billing function.
//
// Deploy:  supabase functions deploy billdesk --no-verify-jwt
// Secrets: supabase secrets set \
//            BILLDESK_ENV=uat                      # or prod
//            BILLDESK_MERCHANT_ID=...              # mercid
//            BILLDESK_CLIENT_ID=...                # clientid in the JWS header
//            BILLDESK_SECRET=...                   # HMAC key for HS256 JWS
//            ALT_BILLING_PACKAGE=in.akhandbharatacademy.app
//            PLAY_SA_EMAIL=... PLAY_SA_PRIVATE_KEY=...   (see _shared/google_play.ts)
//          Optional: GST_PERCENT=18 (prices include GST; used to split tax
//          when reporting to Google), APP_RETURN_SCHEME
//
// BillDesk's v1.2 API (JWS-HS256 signed JSON). Each merchant receives an
// integration kit; check the URLs and fields in BILLDESK below against it.
// Some merchants are set up for encrypted (JWE) messages instead; this file
// handles signed-only messages.
//
//   POST { action: "create", course_id, external_transaction_token, state }  (student)
//        Creates the order here and at BillDesk; returns what the app's
//        payment page posts to BillDesk.
//   POST { action: "status", order_id }                                (student)
//        Paid / pending / failed; asks BillDesk when not settled yet.
//   POST from BillDesk's payment page to ?return=1 (form, transaction_response)
//        Records the result and redirects to the app's return URL, which the
//        app's payment screen catches.
//   POST from BillDesk's servers (webhook, application/jose)
//        Same handling, for payments whose app was closed.
//   POST { action: "report_pending" }                         (service-role key)
//        Re-sends to Google any paid order not yet reported. Run hourly.
//   POST { action: "refund", order_id }                       (service-role key)
//        After refunding in BillDesk's dashboard: removes the course and tells
//        Google. Repeat it if it answers with an error.
//
// JWT verification is off at the gateway because BillDesk's calls carry no
// user token; "create" and "status" check the caller's token themselves.

import { createClient, type SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { PLAY_API, playConfigured, playToken } from "../_shared/google_play.ts";
import { INDIA_STATES } from "../_shared/india_states.ts";
import { readJws as read, signJws as sign } from "../_shared/billdesk_jws.ts";

const ENV = Deno.env.get("BILLDESK_ENV") === "prod" ? "prod" : "uat";
const BILLDESK = {
  api: ENV === "prod" ? "https://api.billdesk.com" : "https://uat1.billdesk.com/u2",
  createOrder: "/payments/ve1_2/orders/create",
  getTransaction: "/payments/ve1_2/transactions/get",
  // Used only if the create-order response carries no redirect link.
  paymentPage: ENV === "prod"
    ? "https://pay.billdesk.com/web/v1_2/embeddedsdk"
    : "https://uat1.billdesk.com/u2/web/v1_2/embeddedsdk",
  currencyInr: "356",
  success: "0300",
  pending: "0002",
};

const MERCHANT_ID = Deno.env.get("BILLDESK_MERCHANT_ID") ?? "";
const CLIENT_ID = Deno.env.get("BILLDESK_CLIENT_ID") ?? "";
const SECRET = Deno.env.get("BILLDESK_SECRET") ?? "";
const PACKAGE = Deno.env.get("ALT_BILLING_PACKAGE") ?? "in.akhandbharatacademy.app";
const GST_PERCENT = Number(Deno.env.get("GST_PERCENT") ?? "18");
const RETURN_SCHEME = Deno.env.get("APP_RETURN_SCHEME") ?? "in.akhandbharatacademy.app";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const RETURN_URL = `${SUPABASE_URL}/functions/v1/billdesk?return=1`;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

const admin = () => createClient(SUPABASE_URL, SERVICE_ROLE, { auth: { persistSession: false } });

// ------------------------------------------------------------------ JWS

const signJws = (payload: unknown) => sign(payload, CLIENT_ID, SECRET);
const readJws = (token: string) => read(token, SECRET);

/** IST timestamp, as BD-Timestamp (yyyyMMddHHmmss) and ISO with offset. */
function istNow() {
  const ist = new Date(Date.now() + 5.5 * 3600_000).toISOString(); // shifted clock, read as IST
  const [d, t] = ist.split("T");
  const time = t.slice(0, 8);
  return { stamp: `${d.replaceAll("-", "")}${time.replaceAll(":", "")}`, iso: `${d}T${time}+05:30` };
}

const traceId = () => crypto.randomUUID().replaceAll("-", "").slice(0, 32).toUpperCase();

async function callBillDesk(path: string, payload: unknown) {
  const res = await fetch(`${BILLDESK.api}${path}`, {
    method: "POST",
    headers: {
      "Content-Type": "application/jose",
      Accept: "application/jose",
      "BD-Traceid": traceId(),
      "BD-Timestamp": istNow().stamp,
    },
    body: await signJws(payload),
  });
  const text = await res.text();
  const body = await readJws(text);
  if (!body) throw new Error(`BillDesk ${path} answered ${res.status} without a valid signature.`);
  return { status: res.status, body };
}

// ------------------------------------------------------------------ orders

async function callerId(req: Request, db: SupabaseClient) {
  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) return null;
  const { data } = await db.auth.getUser(token);
  return data.user?.id ?? null;
}

type Order = {
  id: string;
  student_id: string | null;
  course_id: string;
  amount_inr: number;
  status: string;
  billdesk_order_id: string | null;
  play_external_token: string | null;
  billing_state: string | null;
  play_reported_at: string | null;
  paid_at: string | null;
};
const ORDER_FIELDS =
  "id, student_id, course_id, amount_inr, status, billdesk_order_id, play_external_token, billing_state, play_reported_at, paid_at";

async function create(req: Request, body: Record<string, unknown>) {
  const db = admin();
  const userId = await callerId(req, db);
  if (!userId) return json({ error: "Sign in again to buy this course." }, 401);

  const token = String(body.external_transaction_token ?? "");
  if (token.length < 10 || token.length > 4096) {
    return json({ error: "Update the app from Google Play and try again." }, 400);
  }

  const state = String(body.state ?? "");
  if (!INDIA_STATES.has(state)) return json({ error: "Choose your state and try again." }, 400);

  const { data: course } = await db
    .from("courses")
    .select("id, price_inr, is_published")
    .eq("id", String(body.course_id ?? ""))
    .maybeSingle();
  if (!course?.is_published || course.price_inr <= 0) return json({ error: "This course is not for sale." }, 404);

  const { data: owned } = await db
    .from("enrollments")
    .select("id")
    .eq("student_id", userId)
    .eq("course_id", course.id)
    .eq("status", "active")
    .maybeSingle();
  if (owned) return json({ error: "You already have this course." }, 409);

  // The BillDesk id is saved before BillDesk hears of the order, so a payment
  // can always be matched. Letters and digits only, up to 35.
  const orderId = crypto.randomUUID();
  const billdeskOrderId = orderId.replaceAll("-", "");
  const { data: order, error } = await db
    .from("orders")
    .insert({
      id: orderId,
      billdesk_order_id: billdeskOrderId,
      billing_state: state,
      student_id: userId,
      course_id: course.id,
      amount_inr: course.price_inr,
      status: "created",
      provider: "billdesk",
      play_external_token: token,
    })
    .select("id")
    .single();
  if (error || !order) return json({ error: "Could not start the payment." }, 500);

  const { iso } = istNow();
  const { status, body: bd } = await callBillDesk(BILLDESK.createOrder, {
    mercid: MERCHANT_ID,
    orderid: billdeskOrderId,
    amount: course.price_inr.toFixed(2),
    order_date: iso,
    currency: BILLDESK.currencyInr,
    ru: RETURN_URL,
    itemcode: "DIRECT",
    additional_info: { additional_info1: course.id, additional_info2: userId },
    device: {
      init_channel: "internet",
      ip: req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() || "0.0.0.0",
      user_agent: req.headers.get("user-agent") ?? "AB Academy app",
      accept_header: "text/html",
    },
  });

  const bdOrderId = bd.bdorderid as string | undefined;
  if (status >= 300 || !bdOrderId) {
    console.error("billdesk create", status, bd);
    await db.from("orders").update({ status: "failed" }).eq("id", order.id);
    return json({ error: "The payment page could not be opened. Nothing was charged." }, 502);
  }

  await db
    .from("orders")
    .update({ status: "pending", billdesk_bd_order_id: bdOrderId })
    .eq("id", order.id);

  const links = (bd.links as { rel?: string; href?: string; parameters?: Record<string, string> }[]) ?? [];
  const redirect = links.find((l) => l.rel === "redirect");
  const params = redirect?.parameters ?? {};
  return json({
    order_id: order.id,
    amount_inr: course.price_inr,
    payment_page: redirect?.href ?? BILLDESK.paymentPage,
    form: {
      merchantid: params.mercid ?? MERCHANT_ID,
      bdorderid: params.bdorderid ?? bdOrderId,
      rdata: params.rdata ?? "",
    },
    return_prefix: `${RETURN_SCHEME}://billdesk-return`,
  });
}

/**
 * Applies a BillDesk transaction (from the return page, the webhook or a
 * status check) to its order. Returns the order's resulting state.
 */
async function applyTransaction(db: SupabaseClient, txn: Record<string, unknown>) {
  const billdeskOrderId = String(txn.orderid ?? "");
  const { data: order } = await db.from("orders").select(ORDER_FIELDS).eq("billdesk_order_id", billdeskOrderId)
    .maybeSingle<Order>();
  if (!order) return { orderId: null, state: "failed" as const };
  if (order.status === "paid") return { orderId: order.id, state: "paid" as const };
  // A replayed "success" must not hand a refunded course back.
  if (order.status === "refunded") return { orderId: order.id, state: "failed" as const };

  const auth = String(txn.auth_status ?? "");
  const amountOk = Math.abs(Number(txn.amount) - order.amount_inr) < 0.005;
  const merchantOk = String(txn.mercid ?? MERCHANT_ID) === MERCHANT_ID;

  if (auth === BILLDESK.pending) return { orderId: order.id, state: "pending" as const };
  if (auth !== BILLDESK.success || !amountOk || !merchantOk) {
    if (auth === BILLDESK.success) console.error("billdesk mismatch", order.id, txn.amount, txn.mercid);
    await db.from("orders").update({ status: "failed" }).eq("id", order.id).neq("status", "paid");
    return { orderId: order.id, state: "failed" as const };
  }

  // Enrol first: if this fails the order stays unpaid here, and BillDesk's
  // retry or the app's status check runs it again.
  await enrol(db, order);

  const transactionId = String(txn.transactionid ?? "");
  const paidAt = new Date().toISOString();
  const { data: updated, error: paidError } = await db
    .from("orders")
    .update({ status: "paid", paid_at: paidAt, billdesk_transaction_id: transactionId || null })
    .eq("id", order.id)
    .neq("status", "paid")
    .select("id");
  if (paidError) throw new Error(paidError.message);

  if (updated?.length) {
    await db.from("payments").upsert(
      {
        order_id: order.id,
        billdesk_transaction_id: transactionId || null,
        amount_inr: order.amount_inr,
        status: "captured",
        raw_payload: {
          auth_status: auth,
          transactionid: transactionId,
          payment_method_type: txn.payment_method_type ?? null,
          transaction_date: txn.transaction_date ?? null,
        },
      },
      { onConflict: "billdesk_transaction_id" },
    );
    await reportToGoogle(db, { ...order, status: "paid", paid_at: paidAt });
  }
  return { orderId: order.id, state: "paid" as const };
}

async function enrol(db: SupabaseClient, order: Order) {
  if (!order.student_id) return;
  const { data: batch } = await db
    .from("course_batches")
    .select("id")
    .eq("course_id", order.course_id)
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  const { error } = await db.from("enrollments").upsert(
    { student_id: order.student_id, course_id: order.course_id, batch_id: batch?.id ?? null, status: "active" },
    { onConflict: "student_id,course_id" },
  );
  if (error) throw new Error(error.message);
}

/**
 * Tells Google about a paid order (alternative billing reporting). Google
 * requires this within 24 hours of the payment. Failures are saved on the
 * order and retried by "report_pending".
 */
async function reportToGoogle(db: SupabaseClient, order: Order) {
  if (order.play_reported_at || !order.play_external_token || !order.billdesk_order_id) return;
  try {
    if (!playConfigured()) throw new Error("PLAY_SA_EMAIL / PLAY_SA_PRIVATE_KEY not set.");
    const paise = order.amount_inr * 100;
    const preTaxPaise = Math.round((paise * 100) / (100 + GST_PERCENT));
    const micros = (p: number) => String(p * 10_000);
    const url = new URL(`${PLAY_API}/${encodeURIComponent(PACKAGE)}/externalTransactions`);
    url.searchParams.set("externalTransactionId", order.billdesk_order_id);
    const res = await fetch(url, {
      method: "POST",
      headers: { Authorization: `Bearer ${await playToken()}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        originalPreTaxAmount: { priceMicros: micros(preTaxPaise), currency: "INR" },
        originalTaxAmount: { priceMicros: micros(paise - preTaxPaise), currency: "INR" },
        transactionTime: order.paid_at ?? new Date().toISOString(),
        oneTimeTransaction: { externalTransactionToken: order.play_external_token },
        userTaxAddress: { regionCode: "IN", administrativeArea: order.billing_state },
      }),
    });
    if (!res.ok) {
      // A retry after a lost response is refused as a duplicate; it counts as
      // reported only if Google really has the transaction.
      const reason = (await res.text()).slice(0, 300);
      const known = await fetch(
        `${PLAY_API}/${encodeURIComponent(PACKAGE)}/externalTransactions/${order.billdesk_order_id}`,
        {
          headers: { Authorization: `Bearer ${await playToken()}` },
        },
      );
      if (!known.ok) throw new Error(`Google answered ${res.status}: ${reason}`);
    }
    await db.from("orders").update({ play_reported_at: new Date().toISOString(), play_report_error: null }).eq(
      "id",
      order.id,
    );
  } catch (e) {
    console.error("play report", order.id, e);
    await db.from("orders").update({ play_report_error: String(e).slice(0, 500) }).eq("id", order.id);
  }
}

// ------------------------------------------------------------------ actions

async function status(req: Request, body: Record<string, unknown>) {
  const db = admin();
  const userId = await callerId(req, db);
  if (!userId) return json({ error: "Sign in again." }, 401);
  const { data: order } = await db
    .from("orders")
    .select(ORDER_FIELDS)
    .eq("id", String(body.order_id ?? ""))
    .eq("student_id", userId)
    .maybeSingle<Order>();
  if (!order) return json({ error: "Order not found." }, 404);
  if (order.status === "paid") return json({ state: "paid", order_id: order.id, amount_inr: order.amount_inr });
  if (order.status === "refunded" || !order.billdesk_order_id) return json({ state: "failed", order_id: order.id });

  // Not settled here yet: ask BillDesk.
  const { status: code, body: txn } = await callBillDesk(BILLDESK.getTransaction, {
    mercid: MERCHANT_ID,
    orderid: order.billdesk_order_id,
  });
  if (code === 404 || txn.objectid === "error") {
    // No transaction yet: the student has not paid (or closed the page).
    return json({ state: order.status === "failed" ? "failed" : "not_paid", order_id: order.id });
  }
  const result = await applyTransaction(db, txn);
  return json({ state: result.state, order_id: order.id, amount_inr: order.amount_inr });
}

/** BillDesk's payment page posts the result here, then we hand back to the app. */
async function browserReturn(req: Request) {
  const form = await req.formData().catch(() => null);
  const token = String(form?.get("transaction_response") ?? "");
  const txn = token ? await readJws(token) : null;
  const result = txn ? await applyTransaction(admin(), txn) : { orderId: null, state: "failed" as const };
  const target = new URL(`${RETURN_SCHEME}://billdesk-return`);
  if (result.orderId) target.searchParams.set("order_id", result.orderId);
  target.searchParams.set("state", result.state);
  return new Response(null, { status: 303, headers: { Location: target.toString() } });
}

async function webhook(req: Request) {
  const txn = await readJws(await req.text());
  if (!txn) return new Response("bad signature", { status: 400 });
  await applyTransaction(admin(), txn);
  return new Response("ok");
}

async function reportPending(req: Request) {
  if (req.headers.get("Authorization") !== `Bearer ${SERVICE_ROLE}`) return json({ error: "Forbidden." }, 403);
  const db = admin();
  const { data } = await db
    .from("orders")
    .select(ORDER_FIELDS)
    .eq("provider", "billdesk")
    .eq("status", "paid")
    .is("play_reported_at", null)
    .limit(200)
    .returns<Order[]>();
  for (const order of data ?? []) await reportToGoogle(db, order);
  return json({ ok: true, tried: data?.length ?? 0 });
}

async function refund(req: Request, body: Record<string, unknown>) {
  if (req.headers.get("Authorization") !== `Bearer ${SERVICE_ROLE}`) return json({ error: "Forbidden." }, 403);
  const db = admin();
  const { data: order } = await db
    .from("orders")
    .select(ORDER_FIELDS)
    .eq("id", String(body.order_id ?? ""))
    .eq("provider", "billdesk")
    .in("status", ["paid", "refunded"])
    .maybeSingle<Order>();
  if (!order) return json({ error: "No paid BillDesk order with this id." }, 404);

  if (order.status === "paid") {
    // Google must know the sale before it can be told about the refund.
    await reportToGoogle(db, order);
    if (order.student_id) {
      const { error } = await db
        .from("enrollments")
        .update({ status: "refunded" })
        .eq("student_id", order.student_id)
        .eq("course_id", order.course_id);
      if (error) throw new Error(error.message);
    }
    await db.from("payments").update({ status: "refunded" }).eq("order_id", order.id);
    const { error } = await db.from("orders").update({ status: "refunded" }).eq("id", order.id);
    if (error) throw new Error(error.message);
  } else {
    await reportToGoogle(db, order);
  }

  const res = await fetch(
    `${PLAY_API}/${encodeURIComponent(PACKAGE)}/externalTransactions/${order.billdesk_order_id}:refund`,
    {
      method: "POST",
      headers: { Authorization: `Bearer ${await playToken()}`, "Content-Type": "application/json" },
      body: JSON.stringify({ refundTime: new Date().toISOString(), fullRefund: {} }),
    },
  );
  if (!res.ok) {
    const reason = `Refund not reported, Google answered ${res.status}: ${(await res.text()).slice(0, 300)}`;
    await db.from("orders").update({ play_report_error: reason }).eq("id", order.id);
    return json({ error: reason }, 502);
  }
  await db.from("orders").update({ play_report_error: null }).eq("id", order.id);
  return json({ ok: true });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "POST only." }, 405);
  if (!MERCHANT_ID || !CLIENT_ID || !SECRET) return json({ error: "Payments are not set up on the server yet." }, 503);
  try {
    if (new URL(req.url).searchParams.get("return") === "1") return await browserReturn(req);
    if ((req.headers.get("content-type") ?? "").includes("application/jose")) return await webhook(req);

    const body = await req.json().catch(() => ({}));
    switch (body.action) {
      case "create":
        return await create(req, body);
      case "status":
        return await status(req, body);
      case "report_pending":
        return await reportPending(req);
      case "refund":
        return await refund(req, body);
      default:
        return json({ error: "Unknown action." }, 400);
    }
  } catch (e) {
    console.error(e);
    return json({ error: "Something went wrong. If money was taken, it will be confirmed shortly." }, 500);
  }
});
