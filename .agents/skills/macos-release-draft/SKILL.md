---
name: macos-release-draft
description: Verify and attach CI-built Wallpr assets to an authorized GitHub release draft.
---

# Wallpr release draft

Follow the [release workflow](../../../checklists/RELEASE.md). The user has authorized public GitHub releases when they request a specific version; tagged CI publishes the verified ad hoc signed DMG and checksum and updates the Homebrew cask. Record the tested hardware, OS, and distribution limits in the versioned notes and verify the resulting release and cask. If a draft is explicitly requested, do not push a release tag through the automatic publishing workflow. Apple submission still requires separate authorization.
