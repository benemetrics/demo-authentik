#!/usr/bin/env bash
# Smoke test for the demo stack. Usage: scripts/smoke.sh [--fresh] [base_url]
# Exits non-zero on the first failed check; prints one line per check.
#   --fresh      first wipe this compose project's containers AND volumes
#                (docker compose down -v), rebuild and start from scratch, so the
#                checks prove the themed state needs no manual step.
# SMOKE_WAIT (seconds, default 300; 600 with --fresh) bounds the wait for the
# server to come up: a cold first boot runs all database migrations.
set -euo pipefail

FRESH=0
if [ "${1:-}" = "--fresh" ]; then FRESH=1; shift; fi

BASE="${1:-http://localhost:${AUTHENTIK_HTTP_PORT:-9010}}"
WAIT="${SMOKE_WAIT:-$([ "$FRESH" = 1 ] && echo 600 || echo 300)}"

if [ "$FRESH" = 1 ]; then
  cd "$(dirname "$0")/.."
  echo "fresh: docker compose down -v, build, up"
  docker compose down -v
  docker compose up -d --build
fi

# status <path> -> HTTP status code ("000" when unreachable)
status() { curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$BASE$1" || true; }

# expect_status <label> <path> <code> <wait_seconds>
expect_status() {
  local label=$1 path=$2 want=$3 deadline=$((SECONDS + $4)) got
  while :; do
    got=$(status "$path")
    if [ "$got" = "$want" ]; then echo "ok   $label ($path -> $got)"; return 0; fi
    if [ "$SECONDS" -ge "$deadline" ]; then echo "FAIL $label ($path -> $got, want $want)"; exit 1; fi
    sleep 3
  done
}

expect_status "server ready"  /-/health/ready/                      200 "$WAIT"
expect_status "login flow up" /if/flow/default-authentication-flow/ 200 30

# body <path> -> response body
body() { curl -s --max-time 10 "$BASE$1"; }

# expect_json <label> <path> <jq filter that must print "true">
# Retries for SMOKE_SETTLE seconds (default 90): the worker applies blueprints
# some time after the server is up.
expect_json() {
  local got deadline=$((SECONDS + ${SMOKE_SETTLE:-90}))
  while :; do
    got=$(body "$2" | jq -r "$3" 2>/dev/null || echo "invalid-json")
    if [ "$got" = "true" ]; then echo "ok   $1"; return 0; fi
    if [ "$SECONDS" -ge "$deadline" ]; then echo "FAIL $1 ($2 filter '$3' -> $got)"; exit 1; fi
    sleep 3
  done
}

# expect_header <label> <path> <header regex>
expect_header() {
  local code ctype
  read -r code ctype < <(curl -s -o /dev/null -w '%{http_code} %{content_type}\n' --max-time 10 "$BASE$2")
  if [ "$code" = 200 ] && [[ "$ctype" =~ $3 ]]; then echo "ok   $1 ($2 -> $code $ctype)"; else echo "FAIL $1 ($2 -> $code $ctype)"; exit 1; fi
}

FONT_SG=/static/dist/assets/fonts/space-grotesk-latin-wght-normal.woff2
# task 2
expect_json   "brand title"       /api/v3/core/brands/current/ '.branding_title == "benemetrics"'
expect_json   "brand css marker"  /api/v3/core/brands/current/ '.branding_custom_css | contains("bm-theme-marker")'
expect_header "font served"       "$FONT_SG" '^font/woff2'

# task 3
expect_json "css tokens"      /api/v3/core/brands/current/ '.branding_custom_css | contains("--bm-primary")'
expect_json "css font-faces"  /api/v3/core/brands/current/ '.branding_custom_css | (contains("Space Grotesk Variable") and contains("JetBrains Mono Variable") and ([match("@font-face";"g")] | length == 2))'

# task 4
expect_json "oidc discovery"  /application/o/benemetrics/.well-known/openid-configuration ".issuer == \"$BASE/application/o/benemetrics/\" and (.code_challenge_methods_supported | index(\"S256\") != null)"
