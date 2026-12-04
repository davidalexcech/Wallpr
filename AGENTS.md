# Repository instructions

## Project settings

- Xcode container and shared scheme — `Wallpr-Mac.xcodeproj`, `Wallpr`
- Build destination — `platform=macOS,arch=arm64`
- Minimum deployment target and CPU — macOS 14.0, Apple silicon for the preview
- Sources, tests and data — `Wallpr-Mac/`, `Tests/Fixtures/`, `bash scripts/test-history.sh`. Legacy history is selected through the file picker and read in place.
- CI runner and Xcode selection — `xcode-27`, Xcode 27.2
- Distribution — internal ad-hoc preview. Public direct distribution requires owner approval and Developer ID notarization.

## Development

- Inspect the existing project and run the relevant baseline before changing it. Preserve user-facing behavior, stored data and existing public interfaces unless the task calls for a change.
- Use the existing Swift, SwiftUI and AppKit patterns. Add dependencies, capabilities or entitlements only when required by the app. Explain any implications for signing, privacy or deployment.
- Keep changes reviewable. Report affected files, checks run, results and remaining gaps. Share the Xcode scheme and make local and CI checks use the same container and scheme. Keep signing enabled for checks that depend on platform capabilities.
- Keep keys, tokens, certificates, provisioning profiles, production data and local build output out of source control. Use sanitized fixtures.

## GitHub and distribution

- Obtain authorization before creating a remote, pushing code, pushing a tag, uploading release assets or submitting software to Apple. Confirm the exact repository and revision for each authorized action. Default new repositories to private.
- Prepare release notes, checksums and a draft for review. Obtain explicit owner approval for the exact tag, assets, destination and visibility before public publishing. Confirm any repository visibility change separately.
