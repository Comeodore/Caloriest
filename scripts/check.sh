#!/bin/zsh
# Builds once, then runs the unit tests, the pictures of the screens and the UI journeys.
# Usage: scripts/check.sh                       everything
#        scripts/check.sh quick                 everything without the UI journeys
#        scripts/check.sh TestClass[/test] ...  only these tests, whichever of the three plans they belong to
# Another simulator, by name or id, except for the pictures: CALORIEST_SIM="iPhone Air".
# Another build folder: CALORIEST_BUILD=/some/path.
set -u
source "${0:A:h}/testing.zsh"
sim="${CALORIEST_SIM:-iPhone 17e}"

units=()
pictures=()
journeys=()
parts=(unit pictures ui)
if [[ "${1:-}" == quick ]]; then
  if [[ $# -gt 1 ]]; then
    echo "\"quick\" stands alone: scripts/check.sh quick"
    exit 2
  fi
  parts=(unit pictures)
elif [[ $# -gt 0 ]]; then
  for test in "$@"; do
    file=$(cd "$root" && grep -rlE "class ${test%%/*}[: ]" CaloriestTests CaloriestUITests | head -1)
    case "$file" in
      CaloriestUITests/*) journeys+=("$test") ;;
      CaloriestTests/Snapshots/*) pictures+=("$test") ;;
      CaloriestTests/*) units+=("$test") ;;
      *) echo "No test class named ${test%%/*}."; exit 2 ;;
    esac
  done
  parts=(${units:+unit} ${pictures:+pictures} ${journeys:+ui})
fi

results=()
failed=0
check() {
  local name="$1" began=$SECONDS outcome=passed
  shift
  echo "== $name"
  "$@" || { outcome=FAILED; failed=1; }
  results+=("$name: $outcome, $((SECONDS - began)) s")
  [[ $outcome == passed ]]
}

build_all() {
  run_xcodebuild build-for-testing "$udid" "$build/build.log" && return 0
  print_build_errors "$build/build.log"
  echo "Full log: $build/build.log"
  return 1
}

udid=$(simulator_id "$sim")
if [[ -z "$udid" ]]; then
  echo "No simulator \"$sim\". Set CALORIEST_SIM to a name or an id from: xcrun simctl list devices available"
  exit 2
fi
hold_simulator "$udid" || exit 1

if check Build build_all; then
  export CALORIEST_IS_BUILT=1
  # One after another on purpose: at once they are not faster, and the UI journeys get slower.
  for part in $parts; do
    case $part in
      unit) check "Unit tests" run_stoppable "$root/scripts/unit-tests.sh" "${units[@]}" ;;
      pictures) check Pictures run_stoppable "$root/scripts/snapshots.sh" compare "${pictures[@]}" ;;
      ui) check "UI journeys" run_stoppable "$root/scripts/ui-tests.sh" "${journeys[@]}" ;;
    esac
  done
else
  results+=("Tests: not run, the build failed")
fi
[[ "${1:-}" == quick ]] && results+=("UI journeys: left out by \"quick\"")

echo
print -l "${results[@]}" "Total: $SECONDS s"
exit $failed
