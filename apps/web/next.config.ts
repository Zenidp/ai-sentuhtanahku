import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // Build mandiri (server.js + dependensi minimal) untuk image Docker.
  // Vercel mengabaikan opsi ini, jadi aman untuk deploy Vercel juga.
  output: "standalone",
  cacheComponents: true,
  images: {
    remotePatterns: [
      {
        hostname: "avatar.vercel.sh",
      },
      {
        protocol: "https",
        //https://nextjs.org/docs/messages/next-image-unconfigured-host
        hostname: "*.public.blob.vercel-storage.com",
      },
    ],
  },
};

export default nextConfig;
