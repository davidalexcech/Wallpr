# GitHub setup

Proposed destination is the private repository `davidalexcech/Wallpr` with `main` as its default branch.

- [ ] Confirm the destination, initial commit and repository visibility with the owner before creating the remote or pushing.
- [ ] Push `main` and verify the first **Wallpr macOS CI** run.
- [ ] Require the `verify` check on `main` if supported by the repository plan.
- [ ] Follow the [release checklist](RELEASE.md) for each tagged version.

CI uses [GitHub's Xcode 27 runner](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md) and selects Xcode 27.2. The tag job uploads a prospective package and checksum as workflow artifacts.
