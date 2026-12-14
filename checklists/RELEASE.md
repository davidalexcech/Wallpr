# Wallpr release checklist

## Prepare the version

- [ ] Set the app version and build number in the Xcode project. Update the changelog and a versioned file in `docs/releases/`.
- [ ] Test the app and confirm the exact revision and destination for the authorized push. Push `main` and the matching version tag.
- [ ] Check the tagged CI run and download its preview artifact (the app ZIP and SHA-256 file). Verify the checksum, Apple silicon binary, minimum system version, and signature. Record the tested OS and launch result. CI artifacts are ad hoc signed previews, not notarized public releases.

## Draft and publish

- [ ] For an authorized draft, verify the repository, tag, versioned notes, intended audience, and CI asset hashes. Create it using `gh release create --draft --verify-tag --notes-file "$notes_file" "$tag" "$zip" "$sha256"` using the matching notes, tag, and CI artifacts; add `--prerelease` when a preview is requested. Verify the draft status and attachment digests.
- [ ] After a release is published, update `Casks/wallpr.rb` to its public version and archive SHA-256. Verify the download and cask before pushing the update; never point the public cask at a draft asset.
- [ ] For a public download, obtain Developer ID signing, hardened runtime, notarization, stapling, and a clean Gatekeeper install. Record which macOS versions and Macs were tested.
- [ ] Obtain separate approval for public publishing and verify the published release URL and files.
