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
#   ENV_FILE        server secrets (default backend/deploy/.env); required
#                   for deploying the server. In Jenkins: a "Secret file"
#                   credential bound to ENV_FILE.
#   COMPOSE_PROJECT compose project of the server (default "deploy"); its
#                   data volume is <project>_pckaiser-data.
#   DART_IN_DOCKER  1 = run the tests in dart:stable even if dart is
#                   installed (default: only when dart is missing).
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
    # Same path inside the container, so .dart_tool paths stay valid;
    # pub cache outside the workspace, kept between builds.
    local cache="${PUB_CACHE_DIR:-$HOME/.cache/pckaiser-pub}"
    mkdir -p "$cache"
    docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp \
      -e PUB_CACHE=/pub-cache -v "$cache":/pub-cache \
      -v "$ROOT":"$ROOT" -w "$ROOT/$dir" dart:stable bash -c "$cmd"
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
  env_file="${ENV_FILE:-backend/deploy/.env}"
  [[ -f "$env_file" ]] || die "env file '$env_file' missing. Without it the server runs without FCM, admin login and report mails. Set ENV_FILE."
  project="${COMPOSE_PROJECT:-deploy}"
  server_compose+=(-p "$project" --env-file "$env_file" -f backend/deploy/docker-compose.yml)

  # A different project name means a new, empty data volume.
  volume="${project}_pckaiser-data"
  if ! docker volume inspect "$volume" >/dev/null 2>&1; then
    others="$(docker volume ls -q | grep -E '_pckaiser-data$' || true)"
    [[ -z "$others" ]] ||
      die "volume '$volume' does not exist, but these do: $others. Set COMPOSE_PROJECT to the prefix in front of _pckaiser-data."
  fi

  # Shell env beats the env file in compose, same order here.
  file_port="$(sed -nE 's/^PCKAISER_PORT=["'\'']?([0-9]+).*/\1/p' "$env_file" | tail -n1)"
  server_port="${PCKAISER_PORT:-${file_port:-3000}}"
fi
wiki_compose=(docker compose -f wiki/docker-compose.yml)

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
    got="$(curl -fsS "http://127.0.0.1:$server_port/version" 2>/dev/null |
      sed -nE 's/.*"app_version":"([^"]+)".*/\1/p' || true)"
    [[ "$got" == "$app_version" ]] && break
    sleep 2
  done
  [[ "$got" == "$app_version" ]] ||
    die "server reports app_version '${got:-<no answer>}', expected '$app_version'"
  echo "server is up, app_version $got"
fi

if want wiki; then
  step "Start wiki"
  "${wiki_compose[@]}" up -d
  wiki_port="${WIKI_PORT:-3019}"
  for _ in $(seq 1 15); do
    curl -fsS -o /dev/null "http://127.0.0.1:$wiki_port/" && break
    sleep 2
  done
  curl -fsS -o /dev/null "http://127.0.0.1:$wiki_port/" ||
    die "wiki does not answer on port $wiki_port"
  echo "wiki is up"
fi

step "Remove dangling images"
docker image prune -f >/dev/null

step "Done"
