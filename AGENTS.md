# Wallpr agent guide

Wallpr is a native wallpaper studio for Apple silicon Macs. Use `Wallpr-Mac.xcodeproj`, scheme `Wallpr`, and the macOS 14 deployment target. CI uses Xcode 27.2.

## Start a task

1. Check `git status --short` and preserve existing work.
2. Use the matching row of [Find the code](docs/ARCHITECTURE.md#find-the-code) to locate the source and tests. Consult the [legacy reference](checklists/PYTHON-MIGRATION.md) for prototype work and the [release checklist](checklists/RELEASE.md) for releases.
3. Run the affected checks and update the code guide when behavior or data formats change.

## Implementation rules

- Keep editing on the canvas, generators in the sidebar, and the artwork prominent. Use native macOS controls and check keyboard access and both appearances for UI changes.
- Keep composition and rendering independent of SwiftUI. Run rendering and file work off the main actor. Cancel stale previews and snapshot exports independently.
- Preserve saved identifiers and legacy history decoding behavior. Use versioned data, atomic writes, and sanitized fixtures. Prefer Apple frameworks. Keep local builds, signing material, private data, and `Python.zip` out of Git.

## Checks and releases

- App behavior and rendering: `bash scripts/test-gradient.sh`.
- Legacy history decoding: `bash scripts/test-history.sh`.
- Development build: `bash scripts/build-dev.sh` produces `build/Wallpr.app`. Use the [build guide](.agents/skills/macos-build-test/SKILL.md) for signing and CI details.
- Push the verified revision to [davidalexcech/Wallpr](https://github.com/davidalexcech/Wallpr) on `main` when authorized. Verify the tag, version, notes, and CI assets for a draft. Public publishing, Apple submission, and visibility changes each require separate authorization.
