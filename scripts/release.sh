#!/usr/bin/env bash
# Prepare a Homebrew release of Yor. Never pushes: prints the git commands for you to run.
#
#   scripts/release.sh v0.1.0 ~/Dev/homebrew-tap
#
# Before: versions.env has YORH_VERSION=0.1.0, ui/dist is built, everything is committed,
#         and the tag is pushed:  git tag v0.1.0 && git push origin main v0.1.0
# It writes <tap>/Formula/yorh.rb with the tarball's url and sha256.
set -euo pipefail

tag="${1:-}"; tap="${2:-}"
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "usage: scripts/release.sh vX.Y.Z <path to homebrew-tap clone>" >&2; exit 1; }
[[ -n "$tap" && -d "$tap" ]] || { echo "tap folder not found: ${tap:-<missing>}  (git clone https://github.com/dizzpy/homebrew-tap first)" >&2; exit 1; }
root="$(cd "$(dirname "$0")/.." && pwd)"
repo="dizzpy/yor-harness"

ver="$(sed -n 's/^YORH_VERSION=//p' "$root/versions.env")"
[[ "v$ver" == "$tag" ]] || { echo "versions.env says $ver, tag is $tag. Bump YORH_VERSION first." >&2; exit 1; }
[[ -z "$(git -C "$root" status --porcelain)" ]] || { echo "commit your changes first (git status is not clean)" >&2; exit 1; }
[[ -f "$root/ui/dist/yorh-ui.mjs" ]] || { echo "build the dashboard first: cd ui && npm run build" >&2; exit 1; }
git -C "$root" ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null \
  || { echo "tag $tag is not on GitHub yet:  git tag $tag && git push origin main $tag" >&2; exit 1; }

url="https://github.com/$repo/archive/refs/tags/$tag.tar.gz"
echo "Downloading $url"
sha="$(curl -fsSL "$url" | shasum -a 256 | cut -d' ' -f1)"
echo "sha256 $sha"

mkdir -p "$tap/Formula"
sed -e "s/__TAG__/$tag/" -e "s/__SHA256__/$sha/" "$root/packaging/homebrew/yorh.rb" >"$tap/Formula/yorh.rb"
echo "Wrote $tap/Formula/yorh.rb"

cat <<EOF

Check it, then publish:
  brew audit --strict --formula "$tap/Formula/yorh.rb"     (optional)
  cd "$tap" && git add Formula/yorh.rb && git commit -m "yorh $tag" && git push

Then on any Mac:
  brew install dizzpy/tap/yorh      (first time)
  brew upgrade yorh && yor          (updates)
EOF
