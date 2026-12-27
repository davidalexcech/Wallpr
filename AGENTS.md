# Wallpr agent guide

Target Apple silicon, macOS 14+, Swift 6. Use `Wallpr-Mac.xcodeproj` and scheme `Wallpr`. CI uses Xcode 27.2.

- Check `git status --short` before editing. Preserve existing work. Start with the [code map](docs/ARCHITECTURE.md#find-the-code).
- Keep UI on the main actor, rendering and storage independent of SwiftUI, and expensive work off the main actor. Cancel stale previews and snapshot exports independently.
- Keep generation deterministic. Test CPU and Metal paths. Preserve archive IDs, validate before writing and never overwrite newer stores.
- Use native controls and Apple frameworks. Keep artwork prominent. Check keyboard access and both appearances.
- Keep user instructions in the README and [user guide](docs/USER-GUIDE.md). Update the architecture guide when behavior or formats change. Exclude builds, credentials, private data and `Python.zip` from Git.

## Checks

- `bash scripts/test-gradient.sh` covers rendering, editing, archives and exports. Use a Mac with Metal and HEIF available.
- `bash scripts/build-dev.sh` builds Debug. Add `Release` for an optimized build. Both replace `build/Wallpr.app`.
- `python3 -m unittest discover -s Tests -p 'test_*.py'` checks release tools. Run `git diff --check` and review the diff before finishing.

## Releases

See the [release checklist](checklists/RELEASE.md) and [build guide](.agents/skills/macos-build-test/SKILL.md).

- When the user says to release a specific version, that authorizes a public GitHub release of that version: review the changes since the previous release, write accurate release notes including actual testing and signing status, then run `python3 scripts/prepare-release.py VERSION NOTES_FILE`. Verify the app, commit the version, changelog, and notes on `main`, and push `main` and the matching `vVERSION` tag. Tagged CI publishes the release after all checks pass and updates the Homebrew cask from the verified public asset. Monitor both jobs and confirm the release and cask match. Do not invent verification results or publish a different version. Apple submission and repository visibility changes require separate authorization.
