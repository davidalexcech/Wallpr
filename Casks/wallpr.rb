cask "wallpr" do
  version "2.3"
  sha256 "0d881885baf6dac6f9b566a5de3e086528857223fa1bd09f8e8437fbd77c98ec"

  url "https://github.com/davidalexcech/Wallpr/releases/download/v#{version}/Wallpr-#{version}-macOS-arm64.dmg"
  name "Wallpr"
  desc "Native wallpaper studio for Mac"
  homepage "https://github.com/davidalexcech/Wallpr"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Wallpr.app"

  caveats <<~EOS
    Wallpr releases may be ad hoc signed and not notarized. macOS may block them.
    Check the release notes for signing details.
    Wallpr 2.3 cannot open saved data from earlier versions.
    Back up your library before upgrading or downgrading.
  EOS
end
