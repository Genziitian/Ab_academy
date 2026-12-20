import "server-only";
import { headers } from "next/headers";

/**
 * The public address of the site, e.g. https://abacademy.in, for absolute
 * redirects from route handlers and server actions.
 *
 * Not `request.nextUrl.origin`: behind Hostinger's proxy that is the
 * internal server address (https://0.0.0.0:3000), which sent students to a
 * dead page after Google sign-in and sign-out.
 *
 * NEXT_PUBLIC_SITE_URL wins, so a spoofed Host header cannot steer a
 * redirect; the forwarded host is the fallback that keeps localhost and
 * preview deploys working.
 */
export async function siteOrigin(): Promise<string> {
  if (process.env.NEXT_PUBLIC_SITE_URL) {
    return process.env.NEXT_PUBLIC_SITE_URL.replace(/\/$/, "");
  }
  const headerList = await headers();
  const host = headerList.get("x-forwarded-host") ?? headerList.get("host");
  const proto = headerList.get("x-forwarded-proto") ?? (host?.startsWith("localhost") ? "http" : "https");
  return host ? `${proto.split(",")[0].trim()}://${host.split(",")[0].trim()}` : "http://localhost:3000";
}
