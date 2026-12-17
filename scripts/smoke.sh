#!/usr/bin/env bash
# Smoke test for the demo stack. Usage: scripts/smoke.sh [base_url]
# Exits non-zero on the first failed check; prints one line per check.
# SMOKE_WAIT (seconds, default 300) bounds the wait for the server to come up.
set -euo pipefail

BASE="${1:-http://localhost:${AUTHENTIK_HTTP_PORT:-9010}}"
WAIT="${SMOKE_WAIT:-300}"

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
