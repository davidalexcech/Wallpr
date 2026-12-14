cask "wallpr" do
  version "2.2"
  sha256 "2d743e8d0a644ce613af1e01b413eb0c610e7ebbb5cada639c4a73c60aa9e886"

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
    Back up your library before switching from a newer Wallpr version.
  EOS
end
