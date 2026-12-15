// BillDesk v1.2 message signing: compact JWS with HS256 and the merchant's
// client id in the header.

const enc = new TextEncoder();

const b64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");

const fromB64url = (s: string) =>
  Uint8Array.from(atob(s.replace(/-/g, "+").replace(/_/g, "/") + "===".slice((s.length + 3) % 4)), (c) =>
    c.charCodeAt(0),
  );

async function hmac(secret: string, data: string) {
  const key = await crypto.subtle.importKey("raw", enc.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, [
    "sign",
  ]);
  return new Uint8Array(await crypto.subtle.sign("HMAC", key, enc.encode(data)));
}

export async function signJws(payload: unknown, clientId: string, secret: string) {
  const head = b64url(enc.encode(JSON.stringify({ alg: "HS256", clientid: clientId })));
  const body = b64url(enc.encode(JSON.stringify(payload)));
  return `${head}.${body}.${b64url(await hmac(secret, `${head}.${body}`))}`;
}

/** The payload of a JWS, or null when it is malformed or the signature is wrong. */
export async function readJws(token: string, secret: string): Promise<Record<string, unknown> | null> {
  try {
    const parts = token.trim().split(".");
    if (parts.length !== 3) return null;
    const header = JSON.parse(new TextDecoder().decode(fromB64url(parts[0])));
    if (header.alg !== "HS256") return null;
    const expected = b64url(await hmac(secret, `${parts[0]}.${parts[1]}`));
    if (expected.length !== parts[2].length) return null;
    let diff = 0;
    for (let i = 0; i < expected.length; i++) diff |= expected.charCodeAt(i) ^ parts[2].charCodeAt(i);
    if (diff !== 0) return null;
    return JSON.parse(new TextDecoder().decode(fromB64url(parts[1])));
  } catch {
    return null;
  }
}
