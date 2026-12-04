# Wallpr release checklist

## Prepare each version

- [ ] Increment `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in the Xcode project.
- [ ] Update `CHANGELOG.md` and add `docs/releases/vX.Y.Z.md`.
- [ ] Verify the source commit’s CI and smoke-test the new build.
- [ ] For public direct distribution, sign with Developer ID and hardened runtime, notarize, staple the app, and verify a clean Gatekeeper install. Record results for each supported OS and architecture before asking for publishing approval.

## Package and review

- [ ] Confirm the destination, revision and tag with the owner before pushing a tag. Push the approved `vX.Y.Z` tag. The workflow verifies the tag matches the app version and that the version's release notes exist.
- [ ] Download the tag workflow artifact. Verify the checksum with `shasum -a 256 -c Wallpr-X.Y.Z-macOS-arm64.zip.sha256` from the extracted folder.
- [ ] For a notarized build, package the signed and stapled app with `bash scripts/package-preview.sh /path/to/Wallpr.app vX.Y.Z` and use the resulting ZIP and checksum from `dist/`.
- [ ] Confirm the exact tag, notes, files, audience and destination with the owner before uploading the GitHub draft. Use `gh release create --draft --prerelease --verify-tag --notes-file docs/releases/vX.Y.Z.md vX.Y.Z <zip> <sha256>` on the approved remote for a preview.
- [ ] Publish only after owner approval for the exact public tag, destination, visibility and assets. Record the release URL and final verification.
