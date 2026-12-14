cask "wallpr" do
  version "2.1"
  sha256 "2511906684347bdf2cde91f90778361160412f8f526c5fb538aed981d9edd6c0"

  url "https://github.com/davidalexcech/Wallpr/releases/download/v#{version}/Wallpr-#{version}-macOS-arm64.zip"
  name "Wallpr"
  desc "Native wallpaper studio for Mac"
  homepage "https://github.com/davidalexcech/Wallpr"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Wallpr.app"

  caveats <<~EOS
    Wallpr 2.1 is ad hoc signed and is not notarized. macOS may block it.
    Back up your library before switching from a newer Wallpr version.
  EOS
end
