/** @type {import('next').NextConfig} */
const nextConfig = {
  output: 'export',
  images: {
    unoptimized: true,
  },
  env: {
    NEXT_PUBLIC_WEBPUBSUB_URL: process.env.NEXT_PUBLIC_WEBPUBSUB_URL,
    NEXT_PUBLIC_API_ENDPOINT: process.env.NEXT_PUBLIC_API_ENDPOINT,
    NEXT_PUBLIC_AAD_CLIENT_ID: process.env.NEXT_PUBLIC_AAD_CLIENT_ID,
    NEXT_PUBLIC_AAD_TENANT_ID: process.env.NEXT_PUBLIC_AAD_TENANT_ID,
  },
}

module.exports = nextConfig
