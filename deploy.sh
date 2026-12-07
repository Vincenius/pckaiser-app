#!/usr/bin/env bash
# Tests, builds and deploys the online server and the rules wiki on this
# Docker host (README "Deploy with deploy.sh"). Meant for Jenkins, works by hand.
#
#   ./deploy.sh                 tests, build both images, then start both
#   ./deploy.sh --test-only     game_core + backend: pub get, analyze, test
#   ./deploy.sh --skip-tests    build + deploy only
#   ./deploy.sh --only server   (or --only wiki) build + deploy just that one
#
# Env:
#   ENV_FILE        server secrets (default backend/deploy/.env). Without
#                   the file the same variables must be set in the
#                   environment (Jenkins: EnvInject or credentials).
#   COMPOSE_PROJECT compose project of the server (default "deploy"); its
#                   data volume is <project>_pckaiser-data.
#   DART_IN_DOCKER  1 = run the tests in dart:stable even if dart is
#                   installed (default: only when dart is missing).
#
# Nothing here uses the host's 127.0.0.1 or bind mounts, so it also works
# when Jenkins itself runs in a container on the host's Docker.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

run_tests=1
deploy=1
only=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --test-only) deploy=0 ;;
    --skip-tests) run_tests=0 ;;
    --only)
      only="${2:-}"
      [[ "$only" == server || "$only" == wiki ]] ||
        { echo "--only takes 'server' or 'wiki'" >&2; exit 2; }
      shift ;;
    -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
    *) echo "unknown option: $1 (see --help)" >&2; exit 2 ;;
  esac
  shift
done

want() { [[ -z "$only" || "$only" == "$1" ]]; }
step() { printf '\n==> %s\n' "$*"; }
die() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }

# --- Tests -----------------------------------------------------------------

dart_in() { # dart_in <dir> <command>
  local dir="$1" cmd="$2"
  if [[ "${DART_IN_DOCKER:-0}" != 1 ]] && command -v dart >/dev/null; then
    (cd "$dir" && bash -c "$cmd")
  else
    # The sources go in through stdin, not a bind mount: a containerized
    # Jenkins has paths the Docker host does not know. game_core always comes
    # along (path dependency of the backend), the wiki for wiki_sync_test.
    # Pub cache in a named volume, kept between builds.
    COPYFILE_DISABLE=1 tar -c --exclude=.dart_tool --exclude=build \
      --exclude=node_modules --exclude=dist --exclude=.astro \
      --exclude=backend/data --exclude=.env \
      packages/game_core backend wiki |
      docker run --rm -i -e PUB_CACHE=/pub-cache -v pckaiser-pub-cache:/pub-cache \
        dart:stable bash -c "mkdir -p /src && cd /src && tar -x && cd '$dir' && $cmd"
  fi
}

if [[ $run_tests == 1 ]]; then
  for dir in packages/game_core backend; do
    step "Tests: $dir"
    dart_in "$dir" 'dart pub get && dart analyze --fatal-infos && dart test'
  done
fi

[[ $deploy == 1 ]] || { step "Tests passed (--test-only, nothing deployed)"; exit 0; }

# --- Preflight ---------------------------------------------------------------

app_version="$(sed -nE "s/^const String appVersion = '([^']+)';.*/\1/p" \
  packages/game_core/lib/src/state/versioning.dart)"
[[ -n "$app_version" ]] || die "appVersion not found in versioning.dart"

server_compose=(docker compose)
if want server; then
  project="${COMPOSE_PROJECT:-deploy}"
  server_compose+=(-p "$project")
  # Secrets come from an env file or, without one, from the environment
  # (e.g. Jenkins EnvInject / credentials); compose reads both.
  env_file="${ENV_FILE:-backend/deploy/.env}"
  if [[ -f "$env_file" ]]; then
    server_compose+=(--env-file "$env_file")
  elif [[ -n "${ENV_FILE:-}" ]]; then
    die "env file '$ENV_FILE' (ENV_FILE) missing."
  else
    missing=()
    for v in FIREBASE_SERVICE_ACCOUNT ADMIN_PASSWORD_HASH ADMIN_TOTP_SECRET \
      SMTP_HOST SMTP_PORT SMTP_USER SMTP_PASSWORD SMTP_FROM REPORT_EMAIL_TO; do
      [[ -n "${!v:-}" ]] || missing+=("$v")
    done
    [[ ${#missing[@]} == 0 ]] ||
      die "no env file '$env_file' and not set in the environment: ${missing[*]}. Without them the server runs without FCM, admin login or report mails. Set ENV_FILE or these variables."
    echo "no env file, server secrets come from the environment"
  fi
  server_compose+=(-f backend/deploy/docker-compose.yml)

  # A different project name means a new, empty data volume.
  volume="${project}_pckaiser-data"
  if ! docker volume inspect "$volume" >/dev/null 2>&1; then
    others="$(docker volume ls -q | grep -E '_pckaiser-data$' || true)"
    [[ -z "$others" ]] ||
      die "volume '$volume' does not exist, but these do: $others. Set COMPOSE_PROJECT to the prefix in front of _pckaiser-data."
  fi
fi
wiki_compose=(docker compose -f wiki/docker-compose.yml)

# GET <path> from inside the network of <service>'s container, so the checks
# work wherever this script runs. busybox brings wget; the server image has none.
probe() { # probe <server|wiki> <port> <path>
  local id
  if [[ "$1" == server ]]; then id="$("${server_compose[@]}" ps -q server)"
  else id="$("${wiki_compose[@]}" ps -q wiki)"; fi
  [[ -n "$id" ]] || return 1
  docker run --rm --network "container:$id" busybox:stable \
    wget -q -O - "http://127.0.0.1:$2$3" 2>/dev/null
}

# --- Build both first, so a failing build deploys nothing --------------------

if want server; then step "Build server image"; "${server_compose[@]}" build; fi
if want wiki; then step "Build wiki image (checks wiki_sync)"; "${wiki_compose[@]}" build; fi

# --- Deploy + verify -------------------------------------------------------------

if want server; then
  step "Start server"
  "${server_compose[@]}" up -d
  step "Wait for /version = $app_version"
  got=""
  for _ in $(seq 1 30); do
    got="$(probe server 3000 /version |
      sed -nE 's/.*"app_version":"([^"]+)".*/\1/p' || true)"
    [[ "$got" == "$app_version" ]] && break
    sleep 2
  done
  [[ "$got" == "$app_version" ]] || {
    "${server_compose[@]}" ps -a >&2 || true
    "${server_compose[@]}" logs --tail 30 >&2 || true
    die "server reports app_version '${got:-<no answer>}', expected '$app_version'"
  }
  echo "server is up, app_version $got"
fi

if want wiki; then
  step "Start wiki"
  "${wiki_compose[@]}" up -d
  ok=0
  for _ in $(seq 1 15); do
    probe wiki 80 / >/dev/null && { ok=1; break; }
    sleep 2
  done
  [[ $ok == 1 ]] || {
    "${wiki_compose[@]}" ps -a >&2 || true
    "${wiki_compose[@]}" logs --tail 30 >&2 || true
    die "wiki does not answer"
  }
  echo "wiki is up"
fi

step "Remove dangling images"
docker image prune -f >/dev/null

step "Done"
