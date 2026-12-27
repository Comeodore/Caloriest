# The shared functions of check.sh, unit-tests.sh, snapshots.sh and ui-tests.sh, which source it.
zmodload zsh/system

root="${0:A:h:h}"
build="${CALORIEST_BUILD:-$root/build}"
export CALORIEST_BUILD="$build"
mkdir -p "$build"

helpers=()
running=""
started_simulator=""

release() {
  local pid
  for pid in $running $helpers; do kill "$pid" 2>/dev/null; done
  [[ -n "$running" ]] && wait "$running" 2>/dev/null
  [[ -n "$started_simulator" ]] && xcrun simctl shutdown "$started_simulator" 2>/dev/null
}
trap release EXIT
trap 'exit 130' INT TERM

# In the background with a wait, because zsh runs a trap only after a foreground command has ended.
# Give it a program or a script: a function that calls run_stoppable itself would leave its program running.
run_stoppable() {
  "$@" &
  running=$!
  wait "$running"
  local code=$?
  running=""
  return $code
}

# simulator_id <name or id> [iOS version]   the newest system wins when several have the name
simulator_id() {
  xcrun simctl list devices available \
    | awk -v name="    $1 (" -v id="($1)" -v head="-- iOS ${2:-} --" -v any="${2:-any}" \
      '/^-- /{here = (any == "any" || $0 == head)} here && (index($0, name) == 1 || index($0, id))' \
    | tail -1 | grep -oE "[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}"
}

hold_simulator() {
  [[ "${CALORIEST_HELD_SIMULATOR:-}" == "$1" ]] && return 0
  local lock="/tmp/caloriest-simulator-$1.lock" holder
  : >> "$lock"
  if ! zsystem flock -t 0 -f holder "$lock" 2>/dev/null; then
    echo "Another test script is using the simulator $1, waiting for it."
    until zsystem flock -t 1 -f holder "$lock" 2>/dev/null; do :; done
  fi
  xcrun simctl list devices | grep "$1" | grep -q Booted || started_simulator="$1"
  if ! run_stoppable "$root/scripts/prepare-simulator.sh" "$1"; then
    echo "The simulator $1 did not start."
    return 1
  fi
  export CALORIEST_HELD_SIMULATOR="$1"
}

run_xcodebuild() {
  local action="$1" udid="$2" log="$3"
  shift 3
  run_stoppable xcodebuild "$action" \
    -project "$root/Caloriest.xcodeproj" -scheme Caloriest \
    -destination "platform=iOS Simulator,id=$udid" \
    -derivedDataPath "$build" \
    -clonedSourcePackagesDirPath "$build/SourcePackages" \
    "$@" > "$log" 2>&1
}

# One simulator on purpose: Xcode makes new clones for every run, and starting them costs more than they save.
run_plan() {
  local plan="$1" udid="$2" log="$3" action=test
  shift 3
  [[ -n "${CALORIEST_IS_BUILT:-}" ]] && action=test-without-building
  run_xcodebuild "$action" "$udid" "$log" -testPlan "$plan" -parallel-testing-enabled NO "$@"
}

any_test_ran() {
  grep -qE "Executed [1-9][0-9]* test" "$1"
}

# Counted from the tests: after a failure Xcode may start a new process, and its last total covers only that one.
print_totals() {
  local passed=$(grep -cE "Test Case '.*' passed \\(" "$1") failed=$(grep -cE "Test Case '.*' failed \\(" "$1")
  echo "$passed tests passed, $failed failed"
}

print_build_errors() {
  grep -E "\.swift:[0-9:]+ error:|xcodebuild: error:|^error:" "$1" | sort -u | head -20
}
