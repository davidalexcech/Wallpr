#!/bin/bash
set -euo pipefail

cd -- "$(dirname -- "$0")/.."
configuration="${1:-Debug}"
case "$configuration" in
    Debug|Release) ;;
    *) echo "Usage: bash scripts/build-dev.sh [Debug|Release]" >&2; exit 2 ;;
esac
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

xcodebuild -project Wallpr-Mac.xcodeproj -scheme Wallpr \
    -destination 'platform=macOS,arch=arm64' -configuration "$configuration" \
    -derivedDataPath "$work/DerivedData" CODE_SIGN_IDENTITY=- build

# Stage a complete, verified bundle before replacing the sole local build.
mkdir -p build
stage="$(mktemp -d build/.wallpr.XXXXXX)"
trap 'rm -rf -- "$work" "$stage/new.app"; rmdir "$stage" 2>/dev/null || true' EXIT
ditto "$work/DerivedData/Build/Products/$configuration/Wallpr.app" "$stage/new.app"
codesign --verify --deep --strict "$stage/new.app"
if [[ -e build/Wallpr.app ]]; then
    mv build/Wallpr.app "$stage/previous.app"
fi
if ! mv "$stage/new.app" build/Wallpr.app; then
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" build/Wallpr.app; fi
    exit 1
fi
rm -rf -- "$stage/previous.app"
echo "$configuration build: $PWD/build/Wallpr.app"
