import type { NextConfig } from "next";

// ADR: Static Export only. No SSR, API Routes, Server Actions or image optimizer server.
const nextConfig: NextConfig = {
  output: "export",
  images: { unoptimized: true },
  trailingSlash: true,
};

export default nextConfig;
