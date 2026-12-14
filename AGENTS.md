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
- Keep `README.md` a welcoming landing page for visitors and users. Put contributor, maintainer, build, CI, and release procedures in the code guide or checklists rather than the README.

## Checks and releases

- App behavior and rendering: `bash scripts/test-gradient.sh`.
- Legacy history decoding: `bash scripts/test-history.sh`.
- Development build: `bash scripts/build-dev.sh` produces `build/Wallpr.app`. Use the [build guide](.agents/skills/macos-build-test/SKILL.md) for signing and CI details.
- When the user says to release a specific version, that authorizes a public GitHub release of that version: review the changes since the previous release, write accurate release notes including actual testing and signing status, then run `python3 scripts/prepare-release.py VERSION NOTES_FILE`. Verify the app, commit the version, changelog, and notes on `main`, and push `main` and the matching `vVERSION` tag. Tagged CI publishes the release after all checks pass and updates the Homebrew cask from the verified public asset. Monitor both jobs and confirm the release and cask match. Do not invent verification results or publish a different version. Apple submission and repository visibility changes require separate authorization.
