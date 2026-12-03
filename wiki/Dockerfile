# Build from the REPOSITORY ROOT: the wiki check reads the engine sources and
# the calculators are compiled from them.
FROM dart:stable AS engine
WORKDIR /app
COPY packages/game_core packages/game_core
COPY backend/lib backend/lib
COPY wiki wiki
WORKDIR /app/packages/game_core
RUN dart pub get && dart run tool/wiki_sync.dart \
    && dart compile js -O2 --no-source-maps -o /engine.js tool/wiki_engine.dart

FROM node:24-slim AS site
WORKDIR /app
COPY wiki/package.json wiki/package-lock.json ./
RUN npm ci
COPY wiki .
COPY --from=engine /engine.js public/engine.js
ARG WIKI_URL
RUN WIKI_URL="$WIKI_URL" ASTRO_TELEMETRY_DISABLED=1 npx astro build

FROM nginx:alpine
COPY wiki/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=site /app/dist /usr/share/nginx/html
EXPOSE 80
