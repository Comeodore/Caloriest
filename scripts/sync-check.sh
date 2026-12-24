#!/bin/zsh
# Runs the tests of Packages/CaloriestStore against the backend's test harness: the phone's store, queue and sync client
# over HTTP against the real service on a throwaway Postgres, with the seeded runs.
# Usage: scripts/sync-check.sh [swift test arguments]
# The backend: CALORIEST_API=~/Projects/caloriest-api-firebase-exit. Runs per seeded test: SEEDS=20. Port: CALORIEST_PORT=8787.
# Needs Docker. What it starts it removes, also when it is interrupted.
set -u
root="${0:A:h:h}"
api="${CALORIEST_API:-$HOME/Projects/caloriest-api-firebase-exit}"
port="${CALORIEST_PORT:-8787}"
extra_port=$((port + 1))
newer_port=$((port + 2))
build="${CALORIEST_BUILD:-$root/build}"
log="$build/sync-check-server.log"
mkdir -p "$build"

if [[ ! -x "$api/tests/serve.sh" ]]; then
  echo "No backend harness at $api/tests/serve.sh. Set CALORIEST_API to the backend's folder."
  exit 2
fi

"$api/tests/serve.sh" "$port" > "$log" 2>&1 &
server=$!
extra=""
trap 'kill -TERM "$server" $extra 2>/dev/null; wait "$server" $extra 2>/dev/null' EXIT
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

# The tests of two app versions on one account need the reference servers of the design's prototype (contract 2 and 3).
# They live in docs/, which is not in git: without them those tests are skipped.
reference="$root/docs/research/firebase-exit-prototype/client/Tests/Server/serve.sh"
if [[ -x "$reference" ]]; then
  "$reference" "$extra_port" "$newer_port" > "$build/sync-check-reference.log" 2>&1 &
  extra=$!
  until curl -s -o /dev/null "http://127.0.0.1:$newer_port/healthz"; do
    kill -0 "$extra" 2>/dev/null || { echo "The reference servers did not start, their log: $build/sync-check-reference.log"; exit 2; }
    sleep 1
  done
  export CALORIEST_EXTRA_SERVER="http://127.0.0.1:$extra_port" CALORIEST_NEWER_SERVER="http://127.0.0.1:$newer_port"
fi

cd "$root/Packages/CaloriestStore"
CALORIEST_SERVER="http://127.0.0.1:$port" SEEDS="${SEEDS:-20}" swift test --build-path "$build/package" "$@"
