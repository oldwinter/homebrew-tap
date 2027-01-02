cask "nekong" do
  version "0.1.0"
  sha256 "1b00b291cb37407474cf7aae84c70aeede72a7fc5a45eeb653d60c1ed9ab45a4"

  url "https://github.com/oldwinter/homebrew-tap/releases/download/nekong-v#{version}/Nekong-#{version}-arm64.dmg"
  name "Nekong"
  desc "Local-first Electron AI agent desktop app"
  homepage "https://github.com/oldwinter/nekong"

  livecheck do
    url :url
    regex(/^nekong-v?(\d+(?:\.\d+)+)$/i)
    strategy :github_releases
  end

  depends_on arch: :arm64
  depends_on :macos

  app "Nekong.app"

  zap trash: [
    "~/Library/Application Support/Nekong",
    "~/Library/Logs/Nekong",
  ]

  caveats <<~EOS
    Open the installed app with:
      open -a Nekong

    First launch walks through Language, Provider, and First workspace.

    This package is not notarized. If Gatekeeper blocks the first start,
    open System Settings > Privacy & Security and click Open Anyway
    (on older macOS, Control-click Nekong.app and choose Open).
  EOS
end
