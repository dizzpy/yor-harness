# Homebrew formula for Yor. Published to the tap repo dizzpy/homebrew-tap as Formula/yorh.rb
# by scripts/release.sh, which fills in url and sha256 for a tagged release.
#
#   brew install dizzpy/tap/yorh
#   yor            # first run opens the setup wizard
class Yorh < Formula
  desc "Careful AI developer on top of opencode: plan, approve, build, prove"
  homepage "https://github.com/dizzpy/yor-harness"
  url "https://github.com/dizzpy/yor-harness/archive/refs/tags/__TAG__.tar.gz"
  sha256 "__SHA256__"
  license "MIT"
  head "https://github.com/dizzpy/yor-harness.git", branch: "main"

  depends_on "jq"
  depends_on "node"
  # opencode is not a hard dependency: Homebrew has both `opencode` and `opencode-v2`, which
  # conflict. The `yor` setup wizard installs `opencode` only if no opencode is found.

  conflicts_with "yor", because: "both install a `yor` command (the other one is an IaC tagger)"

  def install
    libexec.install "bin", "lib", "templates", "docs", "versions.env"
    (libexec/"ui/dist").install "ui/dist/yorh-ui.mjs"
    bin.install_symlink libexec/"bin/yorh"
    bin.install_symlink libexec/"bin/yorh" => "yor"
  end

  def caveats
    <<~EOS
      Yor is installed. Type this to finish setup (opencode, models, sign-in, check):

        yor

      After `brew upgrade yorh`, run `yor` once: it reapplies your settings.
    EOS
  end

  test do
    assert_match "yorh #{version}", shell_output("#{bin}/yorh version")
    assert_match "Usage: yor", shell_output("#{bin}/yor help")
  end
end
