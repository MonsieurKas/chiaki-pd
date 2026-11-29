cask "chiaki-pd" do
  arch arm: "arm64", intel: "amd64"

  version "1.9.0"
  sha256 arm:   "ea63939ec3f63ef5e31c3300bf9c14909201fa5dd7c3d9d16f7bf7137ddc417f",
         intel: "7a5e5c044d94bbd129864585fc0ab74080140e90fb02b74b14de36367569103e"

  url "https://github.com/MonsieurKas/chiaki-pd/releases/download/v#{version}/chiaki-pd-macos_#{arch}-Release.zip",
      verified: "github.com/chiaki-pd/chiaki-pd/"
  name "chiaki-pd"
  desc "PlayStation remote play client next-generation"
  homepage "https://monsieurkas.github.io/chiaki-pd/"

  livecheck do
    url "https://github.com/MonsieurKas/chiaki-pd/releases"
  end

  app "chiaki-pd.app"

  zap trash: [
    "~/Library/Application Support/Chiaki-pd",
    "~/Library/Preferences/com.chiaki.Chiaki-pd.plist",
  ]

  caveats do
    requires_rosetta
  end
end
