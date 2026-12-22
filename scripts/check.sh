#!/bin/zsh
# Builds the app and runs the unit tests on one simulator, then the lint and format checks if their settings exist.
# Usage: scripts/check.sh [TestClass ...]
# Another simulator: CALORIEST_SIM="iPhone Air". Another build folder: CALORIEST_BUILD=/some/path.
set -u
root="${0:A:h:h}"
sim="${CALORIEST_SIM:-iPhone 17 Pro}"
build="${CALORIEST_BUILD:-$root/build}"
log="$build/check.log"
mkdir -p "$build"

udid=$(xcrun simctl list devices available | grep -E "^ +$sim \(" | tail -1 | grep -oE "[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}")
if [[ -z "$udid" ]]; then
  echo "No simulator named \"$sim\". Set CALORIEST_SIM to one of: xcrun simctl list devices available"
  exit 2
fi
was_booted=$(xcrun simctl list devices | grep "$udid" | grep -c Booted)
trap '[[ "$was_booted" == 0 ]] && xcrun simctl shutdown "$udid" 2>/dev/null' EXIT
trap 'exit 130' INT TERM

only=()
for class in "$@"; do only+=("-only-testing:CaloriestTests/$class"); done

failed=0
xcodebuild test \
  -project "$root/Caloriest.xcodeproj" -scheme Caloriest \
  -destination "platform=iOS Simulator,id=$udid" \
  -derivedDataPath "$build" \
  -clonedSourcePackagesDirPath "$build/SourcePackages" \
  -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO "${only[@]}" > "$log" 2>&1 || failed=1
grep -E "error:|failed \(|Executed [0-9]+ tests" "$log" | sort -u | tail -40

if [[ -f "$root/.swiftlint.yml" ]]; then
  (cd "$root" && swiftlint --strict --quiet) || failed=1
else
  echo "Lint skipped: .swiftlint.yml is not on this computer (it is git-ignored)."
fi
if [[ -f "$root/.swiftformat" ]]; then
  (cd "$root" && swiftformat --lint Caloriest CaloriestTests --quiet) || failed=1
else
  echo "Format check skipped: .swiftformat is not on this computer (it is git-ignored)."
fi

[[ $failed == 0 ]] && echo "All checks passed" || echo "Checks failed, full log: $log"
exit $failed
