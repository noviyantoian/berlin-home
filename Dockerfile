# syntax=docker/dockerfile:1
#
# berlin-home (Astro 5 + @astrojs/node standalone). Build context: root repo.
# Konfigurasi runtime (CRM_ENABLED, DATABASE_URL, ADMIN_*, SESSION_SECRET) lewat
# env Dokploy; build tidak butuh DB (koneksi dibuat lazily).

FROM node:22-bookworm-slim AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY . .
# TZ: tahun di footer dihitung saat build; VPS lama berzona WIB.
ENV TZ=Asia/Jakarta
RUN npm run build && npm prune --omit=dev

FROM node:22-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends tini && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=build --chown=node:node /app/node_modules ./node_modules
COPY --from=build --chown=node:node /app/dist ./dist
COPY --from=build --chown=node:node /app/package.json ./package.json
# TZ: filter tanggal di dashboard leads memakai waktu lokal server (dulu WIB).
ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=3040 \
    TZ=Asia/Jakarta
USER node
EXPOSE 3040
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+process.env.PORT+'/').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"
ENTRYPOINT ["tini", "--"]
CMD ["node", "dist/server/entry.mjs"]
