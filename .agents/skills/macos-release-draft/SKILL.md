---
name: macos-release-draft
description: Verify and attach CI-built Wallpr assets to an authorized GitHub release draft.
---

# Wallpr release draft

Follow the [release checklist](../../../checklists/RELEASE.md). Version tags cause CI to build and upload an ad hoc signed preview ZIP and checksum; retrieve those artifacts rather than keeping release builds in the working tree. Verify the tag and commit, app version and build number, ZIP checksum, signature, CPU, and minimum system version. Record the tested hardware, OS, and distribution limits in the versioned notes. After an authorized upload, verify the draft status and both attachment digests. A draft does not authorize public publication or an Apple submission.
