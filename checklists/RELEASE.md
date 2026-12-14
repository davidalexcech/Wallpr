# Wallpr release workflow

When a version is requested, inspect the changes since the previous release and write accurate Markdown notes in a temporary file. Start with `# Wallpr VERSION` and include a `## What’s new` section with bullet points, requirements, saved-data compatibility, actual testing and signing status. Do not claim checks that were not performed.

Run `python3 scripts/prepare-release.py VERSION NOTES_FILE`. It writes `docs/releases/vVERSION.md`, updates the changelog, bumps the app version and increments the build number. Review the diff, run the relevant local checks, commit to `main`, and push `main` and the matching `vVERSION` tag. Do not overwrite an existing version or tag.

Tagged CI runs history, rendering and the Release build in parallel. Once all pass, it verifies the package and publishes a GitHub release with the versioned notes and DMG/checksum. The disk image contains the app and an Applications shortcut. The Homebrew workflow verifies the latest public release's image and GitHub digest, then updates the cask on `main`. It also runs when a release is published manually; it can be retried from Actions using the published tag. Confirm both jobs and the release assets after a version request.

The current CI artifact is ad hoc signed and not notarized. The release notes must say so. Developer ID signing, Hardened Runtime, notarization, stapling, and a clean Gatekeeper install require separate setup; do not claim those checks without performing them. Apple submission requires separate authorization.
