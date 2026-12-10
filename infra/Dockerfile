# Multi-stage production Dockerfile for ГРУЗ.КОМ (Kazakhstan DC deployment)
# Stage 1: Build ReScript 12 + React + Vite static SPA
FROM node:24-alpine AS frontend-builder
WORKDIR /app
COPY package.json package-lock.json ./
COPY packages/client-shared/package.json packages/client-shared/
COPY frontend/package.json frontend/
COPY mobile/package.json mobile/
RUN npm ci
COPY packages/client-shared packages/client-shared
COPY frontend frontend
COPY mobile mobile
RUN npm run build

# Stage 2: Build Gleam Erlang OTP shipment release
FROM ghcr.io/gleam-lang/gleam:v1.19.2-erlang-alpine AS backend-builder
WORKDIR /app/backend
COPY backend/gleam.toml backend/manifest.toml ./
RUN gleam deps download
COPY backend/src ./src
RUN gleam export erlang-shipment

# Stage 3: Minimal production runtime (BEAM + compiled SPA)
FROM erlang:28-alpine AS runtime
WORKDIR /app
RUN apk add --no-cache ca-certificates tzdata
ENV TZ=Asia/Almaty
ENV APP_ENV=production
ENV PORT=4000

COPY --from=backend-builder /app/backend/build/erlang-shipment /app/backend
COPY --from=frontend-builder /app/frontend/dist /app/public

EXPOSE 4000
CMD ["/app/backend/entrypoint.sh", "run"]
