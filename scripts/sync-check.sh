#!/bin/zsh
# Runs the tests of Packages/CaloriestStore against the backend's test harness, which needs Docker.
# Usage: scripts/sync-check.sh [swift test arguments]
# The backend: CALORIEST_API=~/Projects/caloriest-api. Its port: CALORIEST_PORT=8787. Seeds per seeded test: SEEDS=20.
# Another build folder: CALORIEST_BUILD=/some/path.
set -u
root="${0:A:h:h}"
api="${CALORIEST_API:-$HOME/Projects/caloriest-api}"
port="${CALORIEST_PORT:-8787}"
build="${CALORIEST_BUILD:-$root/build}"
log="$build/sync-check-server.log"
mkdir -p "$build"

if [[ ! -x "$api/tests/serve.sh" ]]; then
  echo "No backend harness at $api/tests/serve.sh. Set CALORIEST_API to the backend's folder."
  exit 2
fi

"$api/tests/serve.sh" "$port" > "$log" 2>&1 &
server=$!
trap 'kill -TERM "$server" 2>/dev/null; wait "$server" 2>/dev/null' EXIT
trap 'exit 130' INT TERM

waited=0
until grep -q '"url"' "$log" 2>/dev/null; do
  if ! kill -0 "$server" 2>/dev/null || (( waited >= 300 )); then
    echo "The harness did not start, its log: $log"
    exit 2
  fi
  sleep 1
  (( waited += 1 ))
done

cd "$root/Packages/CaloriestStore"
CALORIEST_SERVER="http://127.0.0.1:$port" CALORIEST_EXTRA_SERVER="http://127.0.0.1:$port" SEEDS="${SEEDS:-20}" swift test --build-path "$build/package" "$@"
