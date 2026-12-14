---
name: macos-build-test
description: Build and verify Wallpr or diagnose a local or CI build failure.
---

# Verify Wallpr

Run commands from the repository root. Run `bash scripts/test-gradient.sh` for editor, rendering, library, or export changes, and `bash scripts/test-history.sh` for legacy history decoding changes. The rendering checks require access to Metal and the system HEIF encoder; a restricted sandbox can cause failures unrelated to the code.

For a local ad hoc signed Debug app, run `bash scripts/build-dev.sh`. It replaces `build/Wallpr.app` after a successful build and removes its temporary build intermediates. For interactive development, open `Wallpr-Mac.xcodeproj` in Xcode 27.2 and run the **Wallpr** scheme; Xcode uses its configured Derived Data location.

## CI release build

CI builds the Debug app for every run. On version tags it also builds and packages an ad hoc signed Release app in runner temporary storage. To reproduce the Release build without creating another local build folder:

```sh
xcodebuild -project Wallpr-Mac.xcodeproj -scheme Wallpr \
  -destination 'platform=macOS,arch=arm64' -configuration Release \
  -derivedDataPath "$TMPDIR/wallpr-release" CODE_SIGN_IDENTITY=- build
```

Remove the temporary Release build after use. Launch the app for changes to normal entry points. Keep signing enabled for sandbox and file access checks. Compare toolchain, SDK, CPU, and signing settings for CI-only failures. Record any OS or interaction that remains untested.

The [CI workflow](../../../.github/workflows/ci.yml) runs both test scripts and builds the app. Version tags also produce the app ZIP and checksum.
