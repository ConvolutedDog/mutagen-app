# Homebrew Cask template for Mutagen for macOS.
#
# After each GitHub `v*` release:
#   1. Copy MutagenApp-<version>.dmg.sha256 into `sha256` below.
#   2. Bump `version`.
#   3. Open a homebrew-cask PR (repo must be public).
#
# Artifact names must match `./build-script.sh release-artifacts <version>`.

cask "mutagen-app" do
  version "0.1.0"
  sha256 "REPLACE_WITH_DMG_SHA256"

  url "https://github.com/ConvolutedDog/mutagen-app/releases/download/v#{version}/MutagenApp-#{version}.dmg"
  name "Mutagen"
  desc "Native macOS front end for the Mutagen file sync and forwarding daemon"
  homepage "https://github.com/ConvolutedDog/mutagen-app"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: ">= :sonoma"
  # The Mutagen CLI is installed separately:
  #   brew install mutagen-io/mutagen/mutagen

  app "Mutagen.app"

  zap trash: [
    "~/Library/Application Support/MutagenApp",
    "~/Library/Preferences/io.mutagen.macapp.plist",
  ]
end
