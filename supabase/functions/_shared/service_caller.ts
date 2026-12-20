// True when the request carries a key with full (service-role) access.
//
// The project has more than one valid service key (the legacy JWT, newer
// secret keys), so a plain string comparison with SUPABASE_SERVICE_ROLE_KEY
// can wrongly refuse a valid one. Anything else is checked by asking Supabase
// Auth's admin API, which only answers to service keys.
const URL_ = Deno.env.get("SUPABASE_URL")!;
const OWN = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const known = new Set<string>();

export async function isServiceCaller(req: Request): Promise<boolean> {
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!token) return false;
  if (token === OWN || known.has(token)) return true;
  try {
    const res = await fetch(`${URL_}/auth/v1/admin/users?page=1&per_page=1`, {
      headers: { apikey: token, Authorization: `Bearer ${token}` },
    });
    await res.body?.cancel();
    if (res.ok) known.add(token);
    return res.ok;
  } catch {
    return false;
  }
}
