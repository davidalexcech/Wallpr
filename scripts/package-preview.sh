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
build="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Contents/Info.plist")"
minimum="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$app/Contents/Info.plist")"
expected_build="$(sed -nE 's/.*"CURRENT_PROJECT_VERSION": "([0-9]+)".*/\1/p' Wallpr-Mac.xcodeproj/project.xcproj)"
expected_minimum="$(sed -nE 's/.*"MACOSX_DEPLOYMENT_TARGET": "([0-9.]+)".*/\1/p' Wallpr-Mac.xcodeproj/project.xcproj)"
if [[ -z "$expected_build" || -z "$expected_minimum" || "$build" != "$expected_build" || "$minimum" != "$expected_minimum" ]]; then
    echo "Build or minimum macOS version does not match the project." >&2
    exit 1
fi

codesign --verify --deep --strict "$app"
xcrun lipo -verify_arch arm64 "$app/Contents/MacOS/Wallpr"
work="$(mktemp -d)"
mounted=false
cleanup() {
    if $mounted && ! hdiutil detach "$work/mount" -quiet; then
        echo "Could not detach the test image at $work/mount." >&2
        return
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
mkdir -p "$work/staging" "$work/mount"
ditto "$app" "$work/staging/Wallpr.app"
ln -s /Applications "$work/staging/Applications"
archive="Wallpr-$version-macOS-arm64.dmg"
hdiutil create -quiet -volname Wallpr -fs HFS+ -format UDZO \
    -srcfolder "$work/staging" "$work/$archive"
hdiutil verify -quiet "$work/$archive"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$work/mount" "$work/$archive"
mounted=true
[[ -L "$work/mount/Applications" && "$(readlink "$work/mount/Applications")" == /Applications ]]
codesign --verify --deep --strict "$work/mount/Wallpr.app"
hdiutil detach -quiet "$work/mount"
mounted=false
mkdir -p dist
cd dist
ditto "$work/$archive" "$archive"
shasum -a 256 "$archive" > "$archive.sha256"
shasum -a 256 -c "$archive.sha256"
