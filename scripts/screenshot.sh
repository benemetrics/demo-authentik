#!/usr/bin/env bash
# Headless screenshot of a page on the demo stack.
# Set SHOT_BROWSER to override the Chromium binary.
# Usage: scripts/screenshot.sh <out.png> [width=1280] [height=900] [path=/if/flow/default-authentication-flow/]
set -euo pipefail
OUT=$1; W=${2:-1280}; H=${3:-900}; P=${4:-/if/flow/default-authentication-flow/}
BASE="${BASE:-http://localhost:${AUTHENTIK_HTTP_PORT:-9010}}"
SHOT_BROWSER=${SHOT_BROWSER:-$(command -v chromium || command -v chromium-browser || command -v google-chrome-stable)}
"$SHOT_BROWSER" --headless=new --disable-gpu --hide-scrollbars --no-sandbox \
  --window-size="$W,$H" --virtual-time-budget=10000 \
  --user-data-dir="$(mktemp -d)" --screenshot="$OUT" "$BASE$P" 2>"${SCREENSHOT_LOG:-/dev/null}"
echo "$OUT"
