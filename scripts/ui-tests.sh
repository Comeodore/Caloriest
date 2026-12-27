#!/bin/zsh
# Walks the UI journeys through the app in demo mode, on one simulator, with the demo food server.
# Usage: scripts/ui-tests.sh [TestClass[/test] ...]   without a name: all journeys
# Another simulator, by name or id: CALORIEST_SIM="iPhone Air". Another build folder: CALORIEST_BUILD=/some/path.
# Each test several times in a row: CALORIEST_REPEAT=10.
set -u
source "${0:A:h}/testing.zsh"
sim="${CALORIEST_SIM:-iPhone 17e}"
plan="CaloriestUITests"
log="$build/ui-tests.log"

udid=$(simulator_id "$sim")
if [[ -z "$udid" ]]; then
  echo "No simulator \"$sim\". Set CALORIEST_SIM to a name or an id from: xcrun simctl list devices available"
  exit 2
fi

hold_simulator "$udid" || exit 1

# A journey picks a photo and the library may be empty. The simulator is used again, so the photo is added only once.
photo="$root/Caloriest/Assets.xcassets/AppIcon.appiconset/AppIcon-Light-1024.png"
library="$HOME/Library/Developer/CoreSimulator/Devices/$udid/data/Media/DCIM"
if ! find "$library" -type f -size "$(stat -f %z "$photo")c" 2>/dev/null | grep -q .; then
  if ! xcrun simctl addmedia "$udid" "$photo"; then
    echo "The simulator $udid did not take the photo $photo."
    exit 1
  fi
fi

port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
python3 "$root/scripts/demo-server.py" "$port" > "$build/ui-tests-server.log" 2>&1 &
helpers+=($!)
export TEST_RUNNER_DEMO_API="http://127.0.0.1:$port"

extra=()
for test in "$@"; do extra+=("-only-testing:CaloriestUITests/$test"); done
[[ "${CALORIEST_REPEAT:-1}" -gt 1 ]] && extra+=(-test-iterations "$CALORIEST_REPEAT")

passed=1
run_plan "$plan" "$udid" "$log" "${extra[@]}" || passed=0

if ! any_test_ran "$log"; then
  print_build_errors "$log"
  echo "No UI test ran, full log: $log"
  exit 1
fi
print_totals "$log"
[[ $passed == 1 ]] && exit 0
grep -E "\.swift:[0-9]+: error: " "$log" | sed "s|$root/||"
echo "Full log: $log"
exit 1
