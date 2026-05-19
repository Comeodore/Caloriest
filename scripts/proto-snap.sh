#!/usr/bin/env bash
# proto-snap.sh — capture a clean PNG of one prototype screen for fidelity verification.
#
# Usage:
#   ./scripts/proto-snap.sh <screen> <theme> [outpath]
#
#   <screen>  welcome | username | about | body | activity | goal | pace | reveal | calories | profile
#   <theme>   light   | dark
#   [outpath] optional; defaults to /tmp/proto-<screen>-<theme>.png
#
# Renders the prototype at iPhone-17-Pro logical resolution (402×874) WITHOUT the
# painted bezel, dynamic island, or home indicator — just the screen content +
# the prototype's status bar (so the painted "9:41 / icons" line aligns with
# the real status bar in `xcrun simctl io booted screenshot` output).
#
# Requires:
#   - The dev server running on localhost:8765 (cd docs/design_handoff/source && python3 -m http.server 8765)
#   - Google Chrome installed at the standard macOS location.

set -euo pipefail

SCREEN="${1:-}"
THEME="${2:-}"
OUT="${3:-/tmp/proto-${SCREEN}-${THEME}.png}"

if [[ -z "$SCREEN" || -z "$THEME" ]]; then
  echo "usage: $0 <screen> <theme> [outpath]" >&2
  echo "  screen: welcome | username | about | body | activity | goal | pace | reveal | calories | profile" >&2
  echo "  theme:  light  | dark" >&2
  exit 64
fi

case "$SCREEN" in
  welcome|username|about|body|activity|goal|pace|reveal|calories|profile) ;;
  *) echo "proto-snap: invalid screen '$SCREEN'" >&2; exit 64 ;;
esac

case "$THEME" in
  light|dark) ;;
  *) echo "proto-snap: invalid theme '$THEME'" >&2; exit 64 ;;
esac

CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
if [[ ! -x "$CHROME" ]]; then
  echo "proto-snap: Google Chrome not found at $CHROME" >&2
  exit 69
fi

if ! curl -sI --max-time 2 http://localhost:8765/ >/dev/null; then
  echo "proto-snap: dev server not reachable on localhost:8765" >&2
  echo "            start with: cd docs/design_handoff/source && python3 -m http.server 8765" >&2
  exit 75
fi

URL="http://localhost:8765/?bare=1&theme=${THEME}&screen=${SCREEN}"

TMPDIR_RUN=$(mktemp -d /tmp/proto-snap.XXXXXX)
trap 'rm -rf "$TMPDIR_RUN"' EXIT

rm -f "$OUT"

"$CHROME" \
  --headless=new \
  --disable-gpu \
  --hide-scrollbars \
  --force-device-scale-factor=3 \
  --window-size=402,874 \
  --virtual-time-budget=2000 \
  --user-data-dir="$TMPDIR_RUN" \
  --screenshot="$OUT" \
  "$URL" >/dev/null 2>&1 &
CHROME_PID=$!

DEADLINE=$(( $(date +%s) + 15 ))
while [[ ! -s "$OUT" && $(date +%s) -lt $DEADLINE ]]; do
  if ! kill -0 "$CHROME_PID" 2>/dev/null; then break; fi
  sleep 0.2
done

sleep 0.3
kill -9 "$CHROME_PID" 2>/dev/null || true
wait "$CHROME_PID" 2>/dev/null || true

if [[ ! -s "$OUT" ]]; then
  echo "proto-snap: screenshot failed (no output at $OUT after 15s)" >&2
  exit 70
fi

echo "$OUT"
