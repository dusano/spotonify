#!/bin/bash
# Runs the unit tests of the generated Xcode project on an iPhone simulator.
# Usage: run_unittests_swift.sh <build_folder>

echo "===== [1/7] Toolchain check ====="
if ! command -v xcodebuild >/dev/null 2>&1 || ! xcodebuild -version; then
  echo "Error: Xcode is not installed or not selected (see xcode-select)."
  exit 69
fi
echo "Xcode path: $(xcode-select -p)"
if ! command -v python3 >/dev/null 2>&1; then
  echo "Error: python3 is not installed."
  exit 69
fi

echo "===== [2/7] Argument validation ====="
if [ -z "$1" ]; then
  echo "Error: No build folder provided."
  echo "Usage: $0 <build_folder>"
  exit 1
fi
if [ ! -d "$1" ]; then
  echo "Error: Build folder '$1' does not exist."
  exit 2
fi
SOURCE_FOLDER="$(cd "$1" && pwd)"
echo "Source folder: $SOURCE_FOLDER"

echo "===== [3/7] Working directory setup ====="
WORKING_FOLDER="/tmp/swift_$(basename "$SOURCE_FOLDER")"
trap 'rm -rf "$WORKING_FOLDER"' EXIT
rm -rf "$WORKING_FOLDER"
mkdir -p "$WORKING_FOLDER" || exit 2
echo "Working folder: $WORKING_FOLDER"

echo "===== [4/7] Copy the build ====="
cp -R "$SOURCE_FOLDER"/. "$WORKING_FOLDER" || exit 2

echo "===== [5/7] Enter the working directory ====="
cd "$WORKING_FOLDER" || exit 2
pwd

# xcodebuild silently resolves no packages when these paths are relative.
# Set PACKAGES_DIR to an absolute path to reuse packages downloaded earlier.
ROOT="$(pwd -P)"
PACKAGES_DIR="${PACKAGES_DIR:-$ROOT/.packages}"
echo "===== [6/7] Resolve packages into $PACKAGES_DIR ====="
set -x
xcodebuild -resolvePackageDependencies -project Spotonify.xcodeproj -scheme Spotonify \
  -clonedSourcePackagesDirPath "$PACKAGES_DIR" -packageCachePath "$ROOT/.package-cache"
INSTALL_EXIT=$?
{ set +x; } 2>/dev/null
if [ $INSTALL_EXIT -ne 0 ]; then
  echo "Error: package resolution failed with exit code $INSTALL_EXIT in $WORKING_FOLDER."
  exit $INSTALL_EXIT
fi

echo "===== [7/7] Run the tests ====="
# Set SIMULATOR_ID to choose a simulator; the default is an iPhone on the newest installed iOS.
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
set -x
xcodebuild test -project Spotonify.xcodeproj -scheme Spotonify \
  -destination "platform=iOS Simulator,id=$SIMULATOR_ID" \
  -derivedDataPath "$ROOT/.derived" -clonedSourcePackagesDirPath "$PACKAGES_DIR" -packageCachePath "$ROOT/.package-cache" \
  CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
TEST_EXIT=$?
{ set +x; } 2>/dev/null
echo "Summary: xcodebuild test exited with $TEST_EXIT (source $SOURCE_FOLDER, simulator $SIMULATOR_ID)"
exit $TEST_EXIT
