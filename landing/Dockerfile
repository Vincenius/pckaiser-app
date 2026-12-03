FROM node:24-slim AS site
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
ARG LANDING_URL
RUN LANDING_URL="$LANDING_URL" ASTRO_TELEMETRY_DISABLED=1 npx astro build

FROM nginx:alpine
COPY --from=site /app/dist /usr/share/nginx/html
EXPOSE 80
