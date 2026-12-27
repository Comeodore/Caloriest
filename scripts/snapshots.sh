#!/bin/zsh
# Draws the app's screens on the reference phone and compares them with the stored pictures, or records them.
# Usage: scripts/snapshots.sh compare [TestClass ...]   a screen that differs fails, see build/snapshot-failures
#        scripts/snapshots.sh record  [TestClass ...]   writes the pictures that are new or no longer match, and lists them
# Without a class: all pictures. Another build folder: CALORIEST_BUILD=/some/path.
set -u
source "${0:A:h}/testing.zsh"
phone="iPhone 17e"
system="27.2"
plan="CaloriestSnapshots"
log="$build/snapshots.log"

mode="${1:-}"
if [[ "$mode" != record && "$mode" != compare ]]; then
  sed -n '3,10s/^# //p' "$0"
  exit 2
fi
shift

for file in "$root"/CaloriestTests/Snapshots/**/*SnapshotTests.swift(N); do
  if ! grep -q "\"${file:t:r}\"" "$root/$plan.xctestplan"; then
    echo "${file:t:r} never runs: add it to selectedTests in $plan.xctestplan."
    exit 1
  fi
done

udid=$(simulator_id "$phone" "$system")
if [[ -z "$udid" ]]; then
  echo "No $phone with iOS $system. Make one: xcrun simctl create \"$phone\" \"$phone\" \"iOS$system\""
  exit 2
fi
hold_simulator "$udid" || exit 1

only=()
for class in "$@"; do only+=("-only-testing:CaloriestTests/$class"); done

rm -rf "$root/build/snapshot-failures"
unset TEST_RUNNER_SNAPSHOT_RECORD
[[ "$mode" == record ]] && export TEST_RUNNER_SNAPSHOT_RECORD=1

failures() {
  sed -n '/ error: /,/^Test Case/{/^Test Case/!p;}' "$log" | grep -vE '^20[0-9]{2}-[0-9]{2}-[0-9]{2} |^<unknown>:0: .*Test skipped|^$'
}

passed=1
run_plan "$plan" "$udid" "$log" "${only[@]}" || passed=0

if ! any_test_ran "$log"; then
  print_build_errors "$log"
  echo "No picture test ran, full log: $log"
  exit 1
fi

if [[ "$mode" == compare ]]; then
  print_totals "$log"
  [[ $passed == 1 ]] && exit 0
  failures
  echo "Full log: $log"
  exit 1
fi

written=$(grep -oE "Recorded (new|changed) picture .*" "$log" | sed "s|$root/||" | sort -u)
problems=$(failures | grep -v "Recorded [a-z]* picture ")
if [[ -n "$written" ]]; then
  echo "$written"
  echo "$(echo "$written" | wc -l | tr -d ' ') pictures written. Look at each one before you keep it."
else
  echo "Every picture still matches, nothing was written."
fi
if [[ -n "$problems" || ( $passed == 0 && -z "$written" ) ]]; then
  echo "$problems"
  echo "Not every picture could be taken, full log: $log"
  exit 1
fi
