# Angular admin — built here, then served by Caddy (which also forwards /api to the backend).
FROM node:24-alpine AS build
WORKDIR /app
# No lock file on purpose: a lock made on Windows can miss Linux-only native packages.
COPY package.json ./
RUN npm install --no-audit --no-fund
COPY . .
RUN npx ng build --configuration production

FROM caddy:2-alpine
COPY --from=build /app/dist/admin/browser /srv
