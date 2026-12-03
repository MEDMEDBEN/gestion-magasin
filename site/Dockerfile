# Dockerfile multi-étapes — Cas A2 (site statique Vite → /out)
FROM node:22-alpine AS build

WORKDIR /app
COPY package*.json ./
RUN if [ -f package-lock.json ]; then npm ci; else npm install; fi

COPY . .
RUN npm run build

FROM alpine:3.20
COPY --from=build /app/dist /out
