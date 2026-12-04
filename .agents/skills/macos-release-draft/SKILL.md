---
name: macos-release-draft
description: Prepare a native macOS direct-distribution release for review, including the release candidate, Developer ID checks, notarization status, notes, and GitHub draft.
---

# Prepare a release draft

Use the repository's release checklist. The kit supplies one at root `checklists/RELEASE.md`.

1. Record the approved source commit and expected tag, app version and build number, supported macOS versions and CPU architectures, and intended channel and repository.
2. Check CI for the release commit. Verify the archive and record signing, notarization, stapling and clean install results when available. For missing checks, describe the blocker and the next required action.
3. Calculate SHA-256 for the final files and prepare release notes. Before any authorized draft upload, verify the existing remote tag matches the tested commit. Use a draft and explicit asset paths.
4. Present the exact tag, assets, checksums, audience and destination for review. Follow the repository's approval requirements for external actions and public release.
