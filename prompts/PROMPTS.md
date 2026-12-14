# Copy and paste prompts

Fill bracketed fields before use. The prompts request local work unless you add explicit authorization for a named remote action.

## Start or assess a native app

> Read AGENTS.md and [app brief path]. Inspect [project folder] and identify the Xcode container, scheme, deployment target and tests. If the folder has no app yet, use the smallest native macOS app that meets [first user workflow]. Prefer the existing conventions, or SwiftUI for a new app. Implement the first end-to-end slice, run its local checks and report what works and what still needs a decision.

## Implement a feature

> Implement [user-facing change] in [project]. Acceptance criteria are [observable outcomes]. Reuse existing patterns, keep stored data compatible and cover [edge case] with the smallest meaningful check. Run the relevant local tests and give me the diff summary and exact results.

## Implement a Wallpr workflow

> Read AGENTS.md and docs/ARCHITECTURE.md. Review the matching behavior in Python.zip. Implement [one workflow] with native macOS conventions. Use sanitized fixtures for compatibility checks and document any intended differences.

## Diagnose an Xcode or CI failure

> Use $macos-build-test. Reproduce [symptom] with the shared scheme. Compare the local and CI Xcode versions, destination, CPU and signing settings. Find the first actionable error, make a focused fix and rerun the failing check. Report the exact command and outcome.

## Prepare a private repository and CI

> Check the current Git root, branch, remote, staged files and reachable history for material that should stay local. Prepare a clean initial commit proposal and adapt the macOS CI template to [container], [scheme] and [default branch]. Show the proposed private [OWNER/REPO] and exact first push command for review. Keep work local until I authorize the remote action.

## Prepare release review

> Use $macos-release-draft for [version] built from [commit]. Check CI, version/build metadata, packaging, supported architectures and install/upgrade behavior. Prepare notes, SHA-256 checksums and the owner approval request for [channel] and [destination]. Show the proposed tag and draft commands. Keep GitHub and Apple actions pending until authorized.
