#!/bin/bash
set -euo pipefail

cd -- "$(dirname -- "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

xcodebuild -project Wallpr-Mac.xcodeproj -scheme Wallpr \
    -destination 'platform=macOS,arch=arm64' -configuration Debug \
    -derivedDataPath "$work/DerivedData" CODE_SIGN_IDENTITY=- build

# Keep the previous app if the build fails; build intermediates live in temporary storage.
mkdir -p build
rm -rf -- build/Wallpr.app
ditto "$work/DerivedData/Build/Products/Debug/Wallpr.app" build/Wallpr.app
echo "Development build: $PWD/build/Wallpr.app"
