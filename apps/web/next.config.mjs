// Plain JavaScript on purpose: Hostinger's build server has an old glibc, so
// Next falls back to its WebAssembly compiler, which cannot load a
// TypeScript config file.

// Sent with every response. The site is never meant to load inside another
// site's frame (that is how a fake page tricks someone into clicking "Pay"),
// and browsers should only ever reach it over HTTPS.
const securityHeaders = [
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Content-Security-Policy", value: "frame-ancestors 'none'; base-uri 'self'; object-src 'none'" },
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
  { key: "Strict-Transport-Security", value: "max-age=63072000; includeSubDomains" },
  { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=(), browsing-topics=()" },
];

/** @type {import('next').NextConfig} */
const nextConfig = {
  poweredByHeader: false,
  experimental: {
    // Admin forms send their files (course posters, banner and popup images,
    // lecture notes PDFs) through Server Actions. The default 1 MB limit made
    // a normal 2 MB poster fail, so the course was never created. 60 MB
    // covers the largest notes PDF the storage bucket takes (50 MB).
    serverActions: { bodySizeLimit: "60mb" },
    // The middleware sees those requests first; keep it from cutting them short.
    proxyClientMaxBodySize: "60mb",
  },
  // Old portal pages, merged into the dashboard. Redirected here, before any
  // page code runs, instead of after the portal frame had loaded.
  async redirects() {
    return ["/calendar", "/downloads", "/notifications"].map((source) => ({
      source,
      destination: "/dashboard",
      permanent: false,
    }));
  },
  async headers() {
    return [{ source: "/:path*", headers: securityHeaders }];
  },
  images: {
    remotePatterns: [
      {
        protocol: "https",
        hostname: "images.unsplash.com",
      },
      {
        // Course thumbnails uploaded in the admin console.
        protocol: "https",
        hostname: "*.supabase.co",
        pathname: "/storage/v1/object/public/**",
      },
    ],
  },
};

export default nextConfig;
