// Access to the Google Play Developer API with a service account.
//
// Secrets: PLAY_SA_EMAIL, PLAY_SA_PRIVATE_KEY (the JSON key's private_key).
// In Play Console → Users and permissions, the service account needs access
// to each app it acts for, with "View financial data" and "Manage orders
// and subscriptions".

export const PLAY_API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications";

const SA_EMAIL = Deno.env.get("PLAY_SA_EMAIL") ?? "";
const SA_KEY = (Deno.env.get("PLAY_SA_PRIVATE_KEY") ?? "").replace(/\\n/g, "\n");

export const playConfigured = () => Boolean(SA_EMAIL && SA_KEY);

const b64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");

let cached: { value: string; expires: number } | null = null;

/** OAuth access token for the Play Developer API. */
export async function playToken(): Promise<string> {
  if (cached && cached.expires > Date.now() + 60_000) return cached.value;

  const pem = SA_KEY.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "").replace(/\s/g, "");
  const key = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const now = Math.floor(Date.now() / 1000);
  const enc = (o: unknown) => b64url(new TextEncoder().encode(JSON.stringify(o)));
  const unsigned = `${enc({ alg: "RS256", typ: "JWT" })}.${enc({
    iss: SA_EMAIL,
    scope: "https://www.googleapis.com/auth/androidpublisher",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })}`;
  const sig = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)));

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${b64url(sig)}`,
    }),
  });
  if (!res.ok) throw new Error(`Google token request failed (${res.status}).`);
  const body = await res.json();
  cached = { value: body.access_token, expires: Date.now() + body.expires_in * 1000 };
  return cached.value;
}
