#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=2.44.1
expected=21ac9944b0ab546a07422dbed86f33dd2ebd76f8
tool_dir="$PWD/.tools/XcodeGen-$version"
mkdir -p .tools artifacts
if [ ! -d "$tool_dir" ]; then
  git clone --depth 1 --branch "$version" https://github.com/yonaskolb/XcodeGen.git "$tool_dir"
fi
actual=$(git -C "$tool_dir" rev-parse HEAD)
if [ "$actual" != "$expected" ]; then
  echo "XcodeGen commit mismatch. Inspect .tools manually; refusing to continue." >&2
  exit 1
fi
if [ -n "$(git -C "$tool_dir" status --porcelain --untracked-files=no)" ]; then
  echo "XcodeGen source has modifications; inspect before building." >&2
  exit 1
fi
swift build --package-path "$tool_dir" --configuration release --product xcodegen
"$tool_dir/.build/release/xcodegen" --version
"$tool_dir/.build/release/xcodegen" generate --spec ios/project.yml
