class OldwinterGreet < Formula
  desc "Simple greeting CLI for oldwinter"
  homepage "https://github.com/oldwinter/homebrew-tap"
  url "https://github.com/oldwinter/homebrew-tap/archive/refs/tags/v0.2.0.tar.gz"
  sha256 "8be22cb466b5a803d879751729f5383109ffbb35e841c01027d6831cb243e1b4"
  license "MIT"
  head "https://github.com/oldwinter/homebrew-tap.git", branch: "main"

  def install
    bin.install "scripts/oldwinter-greet"
  end

  def caveats
    <<~EOS
      This formula and the oldwinter-greet cask both install the same binary.
      Uninstall this formula before switching to the cask:
        brew uninstall oldwinter/tap/oldwinter-greet
        brew install --cask oldwinter/tap/oldwinter-greet
    EOS
  end

  test do
    assert_match "0.2.0", shell_output("#{bin}/oldwinter-greet --version")
    assert_match "Hi, codex!", shell_output("#{bin}/oldwinter-greet codex")
  end
end
