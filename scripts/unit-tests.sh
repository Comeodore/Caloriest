#!/bin/zsh
# Runs the unit tests and the journeys in process, on one simulator.
# Usage: scripts/unit-tests.sh [TestClass[/test] ...]   without a name: all of them
# Another simulator, by name or id: CALORIEST_SIM="iPhone Air". Another build folder: CALORIEST_BUILD=/some/path.
set -u
source "${0:A:h}/testing.zsh"
sim="${CALORIEST_SIM:-iPhone 17e}"
log="$build/unit-tests.log"

udid=$(simulator_id "$sim")
if [[ -z "$udid" ]]; then
  echo "No simulator \"$sim\". Set CALORIEST_SIM to a name or an id from: xcrun simctl list devices available"
  exit 2
fi
hold_simulator "$udid" || exit 1

only=()
for test in "$@"; do only+=("-only-testing:CaloriestTests/$test"); done

passed=1
run_plan Caloriest "$udid" "$log" "${only[@]}" || passed=0

if ! any_test_ran "$log"; then
  print_build_errors "$log"
  echo "No unit test ran, full log: $log"
  exit 1
fi
print_totals "$log"
[[ $passed == 1 ]] && exit 0
grep -E "\.swift:[0-9]+: error: |^Test Case .* failed \(" "$log" | sed "s|$root/||" | sort -u | head -40
echo "Full log: $log"
exit 1
