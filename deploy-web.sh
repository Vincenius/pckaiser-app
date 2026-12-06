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

# Asks Nginx inside the container, so the check works wherever this script
# runs (Jenkins in a container cannot reach the host's 127.0.0.1).
# Prints status and logs and returns 1 if there is no answer within ~30 s.
check() { # check <landing|wiki> <path>
  local site="$1" path="$2" compose
  if [[ "$site" == landing ]]; then compose=("${landing_compose[@]}"); else compose=("${wiki_compose[@]}"); fi
  for _ in $(seq 1 15); do
    if "${compose[@]}" exec -T "$site" wget -q -O /dev/null "http://127.0.0.1$path" 2>/dev/null; then
      echo "$site answers on $path"
      return 0
    fi
    sleep 2
  done
  printf '\n%s does not answer on %s. Container:\n' "$site" "$path" >&2
  "${compose[@]}" ps -a >&2 || true
  "${compose[@]}" logs --tail 30 >&2 || true
  return 1
}

# --- Build both first, so a failing build deploys nothing --------------------

if want landing; then step "Build landing image"; "${landing_compose[@]}" build; fi
if want wiki; then step "Build wiki image (checks wiki_sync)"; "${wiki_compose[@]}" build; fi

# --- Start both, then verify (a failed check must not hold back the other) ---

if want landing; then step "Start landing page"; "${landing_compose[@]}" up -d; fi
if want wiki; then step "Start wiki"; "${wiki_compose[@]}" up -d; fi

step "Check"
failed=0
if want landing; then
  check landing / || failed=1
  check landing /datenschutz/ || failed=1
fi
if want wiki; then check wiki / || failed=1; fi
[[ $failed == 0 ]] || die "a site does not answer (details above)"

step "Remove dangling images"
docker image prune -f >/dev/null

step "Done"
