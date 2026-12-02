#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p artifacts
if [ -e artifacts/SimulatorTests.xcresult ] || [ -e artifacts/Payload ] || [ -e artifacts/CantoLearning-unsigned.ipa ]; then
  echo "Previous artifacts exist. Move them aside before this run; no files were deleted." >&2
  exit 1
fi
{
  date -u
  sw_vers
  printf 'Runner image: %s / %s\n' "${ImageOS:-local}" "${ImageVersion:-local}"
  xcode-select -p
  xcodebuild -version
  swift --version
  node --version
  git rev-parse --verify HEAD 2>/dev/null || printf '%s\n' 'Local checkout has no commit yet.'
} > artifacts/toolchain.txt
node tools/validate-fixtures.mjs | tee artifacts/fixture-validation.log
node --test tests/*.test.mjs service/tests/*.test.mjs | tee artifacts/portable-tests.log
swift test 2>&1 | tee artifacts/swift-tests.log
bash scripts/bootstrap-macos.sh 2>&1 | tee artifacts/project-generation.log
xcrun simctl list devices available --json > artifacts/simulators.json
sdk=$(xcrun --sdk iphonesimulator --show-sdk-version)
simulator=$(node tools/select-simulator.mjs artifacts/simulators.json "$sdk")
printf 'Selected iPad simulator: %s (SDK %s)\n' "$simulator" "$sdk" >> artifacts/toolchain.txt
xcrun simctl bootstatus "$simulator" -b 2>&1 | tee artifacts/simulator-boot.log
xcodebuild test -project ios/CantoLearning.xcodeproj -scheme CantoLearning \
  -destination "platform=iOS Simulator,id=$simulator" \
  -parallel-testing-enabled NO \
  -derivedDataPath build/simulator -resultBundlePath artifacts/SimulatorTests.xcresult \
  CODE_SIGNING_ALLOWED=NO 2>&1 | tee artifacts/simulator-build-test.log
xcodebuild build -project ios/CantoLearning.xcodeproj -scheme CantoLearning \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath build/device CODE_SIGNING_ALLOWED=NO \
  2>&1 | tee artifacts/device-build.log
app="$PWD/build/device/Build/Products/Release-iphoneos/CantoLearning.app"
test -d "$app"
test -f "$app/CantoLearning"
/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist" >> artifacts/toolchain.txt
lipo -info "$app/CantoLearning" | tee artifacts/device-architectures.txt
lipo -verify_arch arm64 "$app/CantoLearning"
mkdir artifacts/Payload
ditto "$app" artifacts/Payload/CantoLearning.app
(cd artifacts && /usr/bin/zip -qry CantoLearning-unsigned.ipa Payload)
unzip -t artifacts/CantoLearning-unsigned.ipa > artifacts/ipa-integrity.txt
shasum -a 256 artifacts/CantoLearning-unsigned.ipa > artifacts/ipa-sha256.txt
printf '%s\n' 'Unsigned arm64 package only. SideStore signing and physical installation remain unverified.' > artifacts/INSTALL-STATUS.txt
