#!/usr/bin/env bash
# Builds and deploys the landing page and the rules wiki on this Docker host,
# without touching the online server (README "Deploy with deploy-web.sh").
#
#   ./deploy-web.sh                  build both images, then start both
#   ./deploy-web.sh --only landing   (or --only wiki) just that one
#
# Env (same as the compose files):
#   LANDING_PORT / LANDING_URL   default 3033 / https://pckaiser.com
#   WIKI_PORT    / WIKI_URL      default 3019 / https://wiki.pckaiser.com
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

only=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --only)
      only="${2:-}"
      [[ "$only" == landing || "$only" == wiki ]] ||
        { echo "--only takes 'landing' or 'wiki'" >&2; exit 2; }
      shift ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) echo "unknown option: $1 (see --help)" >&2; exit 2 ;;
  esac
  shift
done

want() { [[ -z "$only" || "$only" == "$1" ]]; }
step() { printf '\n==> %s\n' "$*"; }
die() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }

landing_compose=(docker compose -f landing/docker-compose.yml)
wiki_compose=(docker compose -f wiki/docker-compose.yml)

# Answers with HTTP 200 within ~30 s, or the deploy fails.
wait_for() { # wait_for <name> <url>
  local name="$1" url="$2"
  for _ in $(seq 1 15); do
    curl -fsS -o /dev/null "$url" 2>/dev/null && { echo "$name is up ($url)"; return; }
    sleep 2
  done
  die "$name does not answer on $url"
}

# --- Build both first, so a failing build deploys nothing --------------------

if want landing; then step "Build landing image"; "${landing_compose[@]}" build; fi
if want wiki; then step "Build wiki image (checks wiki_sync)"; "${wiki_compose[@]}" build; fi

# --- Deploy + verify ---------------------------------------------------------

if want landing; then
  step "Start landing page"
  "${landing_compose[@]}" up -d
  port="${LANDING_PORT:-3033}"
  wait_for "landing page" "http://127.0.0.1:$port/"
  wait_for "privacy policy" "http://127.0.0.1:$port/datenschutz/"
fi

if want wiki; then
  step "Start wiki"
  "${wiki_compose[@]}" up -d
  wait_for "wiki" "http://127.0.0.1:${WIKI_PORT:-3019}/"
fi

step "Remove dangling images"
docker image prune -f >/dev/null

step "Done"
