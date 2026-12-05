---
name: macos-build-test
description: Build and verify Wallpr or diagnose a local or CI build failure.
---

# Verify Wallpr

Run `bash scripts/test-gradient.sh` for editor, rendering, library, or export changes. Run `bash scripts/test-history.sh` for legacy import changes.

For interactive development, open `Wallpr-Mac.xcodeproj` in Xcode 27.2 and run the **Wallpr** scheme.

## Signed build

```sh
xcodebuild -project Wallpr-Mac.xcodeproj -scheme Wallpr \
  -destination 'platform=macOS,arch=arm64' -configuration Release \
  -derivedDataPath build CODE_SIGN_IDENTITY=- build
```

Launch the app for changes to normal entry points. Keep signing enabled for sandbox and file access checks. Compare toolchain, SDK, CPU, and signing settings for CI-only failures. Record any OS or interaction that remains untested.

The [CI workflow](../../../.github/workflows/ci.yml) runs both test scripts and builds the app. Version tags also produce the app ZIP and checksum.
