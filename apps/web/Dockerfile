# Web Senta (Next.js, output standalone).
# Stage `builder` juga dipakai service `web-migrate` di docker-compose untuk
# menjalankan migrasi Drizzle (butuh devDependencies seperti tsx).

FROM node:22-alpine AS base
ENV PNPM_HOME=/pnpm PATH=/pnpm:$PATH NEXT_TELEMETRY_DISABLED=1
RUN corepack enable && apk add --no-cache libc6-compat
WORKDIR /app

# --- Dependencies (di-cache selama lockfile tidak berubah) ---
FROM base AS deps
COPY package.json pnpm-lock.yaml ./
RUN --mount=type=cache,id=pnpm,target=/pnpm/store pnpm install --frozen-lockfile

# --- Build ---
FROM base AS builder
COPY --from=deps /app/node_modules ./node_modules
COPY . .
# `next build` saja — migrasi DB TIDAK dijalankan saat build (belum ada DB).
RUN pnpm exec next build

# --- Runtime minimal ---
FROM node:22-alpine AS runner
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 PORT=3000 HOSTNAME=0.0.0.0
WORKDIR /app
RUN addgroup -S -g 10001 senta && adduser -S -u 10001 -G senta senta
COPY --from=builder --chown=senta:senta /app/public ./public
COPY --from=builder --chown=senta:senta /app/.next/standalone ./
COPY --from=builder --chown=senta:senta /app/.next/static ./.next/static
USER senta
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
    CMD wget -qO- http://127.0.0.1:3000/ping || exit 1
CMD ["node", "server.js"]
