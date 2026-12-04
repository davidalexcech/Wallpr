---
name: macos-build-test
description: Build or test a native macOS Xcode app and diagnose local or GitHub Actions failures involving schemes, destinations, toolchains, or signing.
---

# Build and test a macOS app

1. Read the repo instructions. Identify the Xcode container, shared scheme, test plan if used, and deployment target. Check `xcodebuild -version` and list schemes on the correct container if needed.
2. Reproduce with the project's usual check. For a project file, start with `xcodebuild -project App.xcodeproj -scheme App -destination 'platform=macOS' test`. Use `-workspace` for a workspace. Use `build` separately when isolating a compile failure.
3. For CI-only failures, compare Xcode versions, installed SDKs, runner architecture, dependencies and signing requirements. Keep unsigned CI overrides specific to tests that can actually run unsigned.
4. Address the first actionable error and rerun the affected check. Report the command, outcome and any capabilities or target platforms still untested.
