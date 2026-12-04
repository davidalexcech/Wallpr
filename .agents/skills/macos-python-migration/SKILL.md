---
name: macos-python-migration
description: Migrate a legacy Python app or workflow to native macOS Swift while checking behavior and user data compatibility.
---

# Port a Python workflow to Swift

Use the repository's migration checklist if present, or consult root `checklists/PYTHON-MIGRATION.md` when copied with this kit.

1. Inventory entry points, dependencies, background work, integrations and data locations. Identify which Python behaviors, formats and failure modes are part of the app's contract.
2. Capture expected output and failure cases from a local legacy baseline using sanitized fixtures. Compare structured data semantically when byte equality is irrelevant.
3. Port one user workflow at a time. Preserve old data through read-only import or a reversible migration that leaves an original copy available. Add parity checks around the Swift boundary.
4. Verify launch, ordinary use, errors and upgrade or import scenarios. Keep the legacy implementation available until the owner accepts parity and the data migration.
