cask "hintcap" do
  version :latest
  sha256 :no_check

  url "https://github.com/atiarch/hintcap/releases/latest/download/Hintcap.zip"
  name "Hintcap"
  desc "Teaches keyboard shortcuts and trackpad gestures at the moment they help"
  homepage "https://github.com/atiarch/hintcap"

  auto_updates true
  depends_on macos: :golden_gate

  app "Hintcap.app"

  uninstall quit: "io.github.atiarch.hintcap"

  zap trash: "~/Library/Preferences/io.github.atiarch.hintcap.plist"
end
