#!/bin/bash
set -euo pipefail

cd -- "$(dirname -- "$0")/.."
app="${1:?Usage: bash scripts/package-preview.sh /path/to/Wallpr.app [vX.Y.Z]}"
if [[ "$app" != /* ]]; then app="$PWD/$app"; fi
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; then
    echo "Expected a two- or three-part app version, got $version" >&2
    exit 1
fi
if [[ "${2:-v$version}" != "v$version" ]]; then
    echo "Tag $2 does not match app version $version" >&2
    exit 1
fi
if [[ ! -s "docs/releases/v$version.md" ]]; then
    echo "Missing release notes at docs/releases/v$version.md" >&2
    exit 1
fi

codesign --verify --deep --strict "$app"
xcrun lipo -verify_arch arm64 "$app/Contents/MacOS/Wallpr"
mkdir -p dist
cd dist
archive="Wallpr-$version-macOS-arm64.zip"
ditto -c -k --sequesterRsrc --keepParent "$app" "$archive"
shasum -a 256 "$archive" > "$archive.sha256"
shasum -a 256 -c "$archive.sha256"
