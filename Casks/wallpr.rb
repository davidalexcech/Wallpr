cask "wallpr" do
  version "3.0"
  sha256 "c4e68e334510557abfaf47f0f9d89f511ffca67e2d27d10f2f7f59d5a91ea6de"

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
