#!/bin/bash
# Runs the conformance tests against the generated app on an iPhone simulator (install-inline variant).
# Usage: run_conformance_tests_swift.sh <build_folder> <conformance_tests_folder>
# Optional: PACKAGES_DIR (absolute path of downloaded packages), SIMULATOR_ID.

banner() { echo "===== [$1/8] $2 (install-inline) ====="; }

banner 1 "Toolchain check"
if ! command -v xcodebuild >/dev/null 2>&1 || ! xcodebuild -version; then
  echo "Error: Xcode is not installed or not selected (see xcode-select)."
  exit 69
fi
echo "Xcode path: $(xcode-select -p)"
if ! command -v python3 >/dev/null 2>&1; then
  echo "Error: python3 is not installed."
  exit 69
fi

banner 2 "Argument validation"
if [ -z "$1" ] || [ -z "$2" ] || [ ! -d "$1" ] || [ ! -d "$2" ]; then
  echo "Error: two existing folders are required, got '$1' and '$2'."
  echo "Usage: $0 <build_folder> <conformance_tests_folder>"
  exit 69
fi

banner 3 "Resolve folders"
SOURCE_FOLDER="$(cd "$1" && pwd)"
CONFORMANCE_TESTS_FOLDER="$(cd "$2" && pwd)"
echo "Build folder: $SOURCE_FOLDER"
echo "Conformance tests folder: $CONFORMANCE_TESTS_FOLDER"

banner 4 "Working directory setup"
WORKING_FOLDER="/tmp/swift_conformance_$(basename "$SOURCE_FOLDER")"
STARTED_SIMULATOR=""
cleanup() {
  [ -n "$STARTED_SIMULATOR" ] && xcrun simctl shutdown "$STARTED_SIMULATOR"
  rm -rf "$WORKING_FOLDER"
}
trap cleanup EXIT
rm -rf "$WORKING_FOLDER"
mkdir -p "$WORKING_FOLDER/app" "$WORKING_FOLDER/tests" || exit 69
echo "Working folder: $WORKING_FOLDER"

banner 5 "Copy the build and the tests"
# Xcode writes into a project folder, so the tests are copied to keep the original unchanged.
cp -R "$SOURCE_FOLDER"/. "$WORKING_FOLDER/app" || exit 69
cp -R "$CONFORMANCE_TESTS_FOLDER"/. "$WORKING_FOLDER/tests" || exit 69

banner 6 "Enter the working directory and start a simulator"
cd "$WORKING_FOLDER" || exit 69
ROOT="$(pwd -P)"
PACKAGES_DIR="${PACKAGES_DIR:-$ROOT/.packages}"
if [ -z "$SIMULATOR_ID" ]; then
  SIMULATOR_ID="$(xcrun simctl list devices available --json | python3 -c '
import json, re, sys
found = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    match = re.search(r"SimRuntime\.iOS-(\d+)-(\d+)", runtime)
    if match and int(match[1]) >= 17:
        found += [((int(match[1]), int(match[2])), d["udid"]) for d in devices if d["name"].startswith("iPhone")]
print(max(found)[1] if found else "")')"
fi
if [ -z "$SIMULATOR_ID" ]; then
  echo "Error: No iPhone simulator with iOS 17 or newer is available."
  exit 69
fi
echo "Simulator: $(xcrun simctl list devices | grep "$SIMULATOR_ID")"
if ! xcrun simctl list devices | grep "$SIMULATOR_ID" | grep -q Booted; then
  xcrun simctl boot "$SIMULATOR_ID" || exit 69
  STARTED_SIMULATOR="$SIMULATOR_ID"
fi
DESTINATION="platform=iOS Simulator,id=$SIMULATOR_ID"

banner 7 "Build the app and the tests at the same time, packages in $PACKAGES_DIR"
set -x
xcodebuild build -project app/Spotonify.xcodeproj -scheme Spotonify -configuration Debug \
  -destination "$DESTINATION" -derivedDataPath "$ROOT/.derived-app" \
  -clonedSourcePackagesDirPath "$PACKAGES_DIR" -packageCachePath "$ROOT/.package-cache" \
  CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= SPOTIFY_CLIENT_ID=conformance > app-build.log 2>&1 &
APP_BUILD=$!
xcodebuild build-for-testing -project tests/SpotonifyConformanceTests.xcodeproj \
  -scheme SpotonifyConformanceTests -destination "$DESTINATION" \
  -derivedDataPath "$ROOT/.derived-tests" > tests-build.log 2>&1 &
TESTS_BUILD=$!
wait $APP_BUILD; APP_EXIT=$?
wait $TESTS_BUILD; TESTS_EXIT=$?
{ set +x; } 2>/dev/null
cat app-build.log tests-build.log
if [ $APP_EXIT -ne 0 ] || [ $TESTS_EXIT -ne 0 ]; then
  echo "Error: the app build exited with $APP_EXIT and the tests build with $TESTS_EXIT."
  [ $APP_EXIT -ne 0 ] && exit $APP_EXIT
  exit $TESTS_EXIT
fi
xcrun simctl bootstatus "$SIMULATOR_ID" || exit 69
xcrun simctl install "$SIMULATOR_ID" .derived-app/Build/Products/Debug-iphonesimulator/Spotonify.app || exit $?

banner 8 "Run the conformance tests"
set -x
xcodebuild test-without-building -project tests/SpotonifyConformanceTests.xcodeproj \
  -scheme SpotonifyConformanceTests -destination "$DESTINATION" \
  -derivedDataPath "$ROOT/.derived-tests" 2>&1 | tee test.log
TEST_EXIT=${PIPESTATUS[0]}
{ set +x; } 2>/dev/null
if ! grep -qE "Executed [1-9][0-9]* tests?" test.log; then
  echo "Error: no conformance tests were run."
  [ $TEST_EXIT -eq 0 ] && TEST_EXIT=1
fi
echo "Summary (install-inline): xcodebuild test-without-building exited with $TEST_EXIT (build $SOURCE_FOLDER, tests $CONFORMANCE_TESTS_FOLDER, working folder $WORKING_FOLDER, simulator $SIMULATOR_ID)"
exit $TEST_EXIT
