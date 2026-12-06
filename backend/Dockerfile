# PCKaiser server (V2). Build from the REPOSITORY ROOT so the shared
# game_core package is in context:
#   docker build -f backend/Dockerfile -t pckaiser-server .
FROM dart:stable AS build
WORKDIR /app
COPY packages/game_core packages/game_core
COPY backend backend
WORKDIR /app/backend
RUN dart pub get && dart compile exe bin/server.dart -o /server \
    && dart compile exe bin/announce_championship.dart \
       -o /announce_championship \
    && dart compile exe bin/admin_setup.dart -o /admin_setup \
    && dart compile exe bin/test_report_mail.dart -o /test_report_mail

FROM debian:bookworm-slim
# FCM push (backend/lib/src/fcm_push_service.dart) calls fcm.googleapis.com
# over HTTPS (report e-mails verify the SMTP server's certificate too); without a CA trust store every send fails with
# CERTIFICATE_VERIFY_FAILED, silently (push is fire-and-forget by design).
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates && rm -rf /var/lib/apt/lists/*
COPY --from=build /server /server
# One-off championship notice to old app builds (README "Weltmeisterschaft"):
#   docker compose -f backend/deploy/docker-compose.yml exec server /announce_championship
COPY --from=build /announce_championship /announce_championship
# Creates the admin login (README "Admin dashboard").
COPY --from=build /admin_setup /admin_setup
# Sends one test report e-mail (README "Admin dashboard").
COPY --from=build /test_report_mail /test_report_mail
ENV PORT=3000 STORE_DIR=/data
VOLUME /data
EXPOSE 3000
CMD ["/server"]
