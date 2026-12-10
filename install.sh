#!/usr/bin/env bash
# Yor installer (macOS).
#
# New Mac, one line (installs Homebrew if needed, then Yor):
#   curl -fsSL https://raw.githubusercontent.com/dizzpy/yor-harness/main/install.sh | bash
# Same thing if you already have Homebrew:
#   brew install dizzpy/tap/yorh
# Then type `yor`: the setup wizard does the rest.
#
# Developer mode, from a clone (edits take effect at once):
#   ./install.sh            links this clone's bin/yorh as yorh and yor, then opens setup
set -euo pipefail

TAP_FORMULA="${YORH_FORMULA:-dizzpy/tap/yorh}"
BIN="$HOME/.local/bin"

say()  { printf '\033[1;35m==>\033[0m %s\n' "$*"; }
fail() { printf '\033[31merror:\033[0m %s\n' "$*" >&2; exit 1; }

[[ "$(uname -s)" == "Darwin" ]] || fail "Yor is for macOS."

here=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

# ---------------------------------------------------------------- developer mode (from a clone)
if [[ -n "$here" && -x "$here/bin/yorh" && -d "$here/.git" ]]; then
  say "Developer mode: linking this clone ($here)"
  mkdir -p "$BIN"
  ln -sf "$here/bin/yorh" "$BIN/yorh"
  other="$(command -v yor 2>/dev/null || true)"
  if [[ -z "$other" || "$other" == "$BIN/yor" ]]; then ln -sf "$here/bin/yorh" "$BIN/yor"; else
    echo "Note: $other already exists, so only 'yorh' was linked."; fi
  case ":$PATH:" in *":$BIN:"*) ;; *) echo "Add to ~/.zshrc:  export PATH=\"\$HOME/.local/bin:\$PATH\"" ;; esac
  if [[ $# -gt 0 ]]; then exec "$here/bin/yorh" install "$@"; fi
  if [[ -t 1 && -r /dev/tty ]]; then exec "$here/bin/yorh" setup </dev/tty; fi
  exec "$here/bin/yorh" install
fi

# ---------------------------------------------------------------- normal install (Homebrew)
cat <<'EOF'

   ██╗   ██╗ ██████╗ ██████╗
   ╚██╗ ██╔╝██╔═══██╗██╔══██╗
    ╚████╔╝ ██║   ██║██████╔╝     plan · build · prove
     ╚██╔╝  ██║   ██║██╔══██╗
      ██║   ╚██████╔╝██║  ██║
      ╚═╝    ╚═════╝ ╚═╝  ╚═╝

EOF

find_brew() {
  command -v brew 2>/dev/null && return 0
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do [[ -x "$b" ]] && { echo "$b"; return 0; }; done
  return 1
}

if ! brew_bin="$(find_brew)"; then
  say "Installing Homebrew (it will ask for your Mac password)"
  [[ -r /dev/tty ]] || fail "Homebrew's installer needs a terminal. Open Terminal and run this again."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/tty
  brew_bin="$(find_brew)" || fail "Homebrew did not install. See https://brew.sh"
  # Make brew available in new terminals (what Homebrew's own "next steps" say to do).
  line="eval \"\$($brew_bin shellenv)\""
  grep -qsF "$line" "$HOME/.zprofile" || printf '\n%s\n' "$line" >>"$HOME/.zprofile"
fi
eval "$("$brew_bin" shellenv)"

say "Installing Yor and what it needs (node, jq)"
brew install "$TAP_FORMULA"
if ! command -v opencode >/dev/null 2>&1; then
  say "Installing opencode"
  brew install opencode
fi

cat <<'EOF'

  ✓ Yor is installed.

  Now type:   yor

  It opens the setup wizard: pick models, sign in, check. Takes about a minute.
  (If `yor` is not found, open a new terminal window first.)

EOF
