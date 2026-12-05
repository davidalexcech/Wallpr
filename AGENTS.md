# Wallpr agent guide

Wallpr is a native wallpaper studio for Apple silicon Macs. Use `Wallpr-Mac.xcodeproj`, scheme `Wallpr`, and the macOS 14 deployment target. CI uses Xcode 27.2.

## Start a task

1. Check `git status --short`. For “continue,” open [Next up](docs/IMPLEMENTATION-PLAN.md#next-up). For feature work, open the relevant row of the [feature map](docs/IMPLEMENTATION-PLAN.md#feature-map).
2. Read the matching source and test. Open the [legacy reference](checklists/PYTHON-MIGRATION.md) for import or prototype research and the [release checklist](checklists/RELEASE.md) for release work.
3. Run the affected check below. Update the [implementation checklist](docs/IMPLEMENTATION-PLAN.md#implemented) or [acceptance checklist](docs/IMPLEMENTATION-PLAN.md#acceptance-checklist) when its status changes.

## Implementation rules

- Keep editing on the canvas, generators in the sidebar, and the artwork prominent. Use native macOS controls and check keyboard access and both appearances for UI changes.
- Keep composition and rendering independent of SwiftUI. Run rendering and file work off the main actor. Cancel stale previews and snapshot exports independently.
- Preserve saved identifiers and legacy import behavior. Use versioned data, atomic writes, and sanitized fixtures. Prefer Apple frameworks. Keep local builds, signing material, private data, and `Python.zip` out of Git.

## Checks and releases

- App behavior and rendering: `bash scripts/test-gradient.sh`.
- Legacy import: `bash scripts/test-history.sh`.
- Signed app build: use the [build recipe](.agents/skills/macos-build-test/SKILL.md#signed-build).
- Push the verified revision to [davidalexcech/Wallpr](https://github.com/davidalexcech/Wallpr) on `main` when authorized. Verify the tag, version, notes, and CI assets for a draft. Public publishing, Apple submission, and visibility changes each require separate authorization.
