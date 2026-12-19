#syntax=docker/dockerfile:1

# Thin Cloud Run image wrapping the pre-built Nitro `bun` output, served by Bun.serve.
# `node_modules` (the externals: Firebase, gRPC, Sentry) sits in its own layer before
# the bundle, so a routine backend deploy pushes only the bundle layer.
# The deploy workflow passes .bun-version: production runs the Bun that CI tests with.
ARG BUN_VERSION=1.5.0
FROM oven/bun:${BUN_VERSION}-slim

WORKDIR /app
ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=8080

COPY .output/server/package.json ./package.json
COPY .output/server/node_modules ./node_modules
COPY .output/server/chunks ./chunks
COPY .output/server/index.mjs ./index.mjs

EXPOSE 8080
USER bun
CMD ["bun", "index.mjs"]
