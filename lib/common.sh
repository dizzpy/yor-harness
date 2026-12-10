#!/usr/bin/env bash
# Shared helpers for yorh. Sourced, never run. Must work with macOS bash 3.2.

YOR_HOME="${YOR_HOME:-$HOME/.yor}"
YORH_ASSUME_YES="${YORH_ASSUME_YES:-0}"

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_RED=$'\033[31m'; C_GRN=$'\033[32m'; C_YLW=$'\033[33m'; C_DIM=$'\033[2m'; C_B=$'\033[1m'; C_0=$'\033[0m'
else
  C_RED=""; C_GRN=""; C_YLW=""; C_DIM=""; C_B=""; C_0=""
fi

info() { printf '%s\n' "$*"; }
step() { printf '%s==>%s %s\n' "$C_B" "$C_0" "$*"; }
ok()   { printf '  %s✓%s %s\n' "$C_GRN" "$C_0" "$*"; }
warn() { printf '  %s!%s %s\n' "$C_YLW" "$C_0" "$*" >&2; }
bad()  { printf '  %s✗%s %s\n' "$C_RED" "$C_0" "$*" >&2; }
die()  { printf '%syorh:%s %s\n' "$C_RED" "$C_0" "$*" >&2; exit 1; }

# opencode's global config folder (respects XDG_CONFIG_HOME).
oc_dir() { printf '%s/opencode' "${XDG_CONFIG_HOME:-$HOME/.config}"; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "$1 is required. ${2:-}"
}

# confirm "Question?" -> 0 for yes. Reads the terminal even under curl | bash.
confirm() {
  local q="$1" ans=""
  if [[ "$YORH_ASSUME_YES" == "1" ]]; then
    printf '%s [y/N] y (--yes)\n' "$q"; return 0
  fi
  if [[ -r /dev/tty ]] && { : </dev/tty; } 2>/dev/null; then
    printf '%s [y/N] ' "$q" >/dev/tty
    IFS= read -r ans </dev/tty || ans=""
  else
    printf '%s [y/N] no terminal, answering no (use --yes)\n' "$q"
    return 1
  fi
  [[ "$ans" == "y" || "$ans" == "Y" || "$ans" == "yes" ]]
}

timestamp() { date +%Y%m%d-%H%M%S; }

# backup_file <path> -> prints the backup path (one backup folder per run).
YORH_BACKUP_DIR=""
backup_file() {
  local src="$1" rel
  [[ -e "$src" ]] || return 0
  if [[ -z "$YORH_BACKUP_DIR" ]]; then
    YORH_BACKUP_DIR="$YOR_HOME/backups/$(timestamp)"
    mkdir -p "$YORH_BACKUP_DIR"
  fi
  rel="${src#/}"
  mkdir -p "$YORH_BACKUP_DIR/$(dirname "$rel")"
  cp -p "$src" "$YORH_BACKUP_DIR/$rel"
  printf '%s' "$YORH_BACKUP_DIR/$rel"
}

# show_diff <old> <new> : unified diff, coloured when possible.
show_diff() {
  if [[ -t 1 ]] && diff --help 2>/dev/null | grep -q -- '--color'; then
    diff -u --color=always "$1" "$2" || true
  else
    diff -u "$1" "$2" || true
  fi
}

# version_ge 2.4.2 2.0.0 -> 0 when $1 >= $2
version_ge() {
  local a b i x y
  IFS=. read -r -a a <<<"${1#v}"
  IFS=. read -r -a b <<<"${2#v}"
  for i in 0 1 2; do
    x="${a[$i]:-0}"; y="${b[$i]:-0}"
    x="${x%%[!0-9]*}"; y="${y%%[!0-9]*}"
    x="${x:-0}"; y="${y:-0}"
    if (( x > y )); then return 0; fi
    if (( x < y )); then return 1; fi
  done
  return 0
}

opencode_version() {
  opencode --version 2>/dev/null | head -n1 | sed -E 's/^[^0-9]*([0-9][0-9.]*).*/\1/'
}

lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# Slug for the current repo: remote name if there is one, else the folder name.
slug_from_repo() {
  local root="$1" url name
  url="$(git -C "$root" remote get-url origin 2>/dev/null || true)"
  # Only a real URL names the project; a local-path remote (e.g. ../x-origin.git) does not.
  if [[ "$url" == *://* || "$url" == *@*:* ]]; then
    name="${url##*/}"; name="${name##*:}"; name="${name%.git}"
  else
    name="$(basename "$root")"
  fi
  lower "$name" | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//'
}

# The opencode config file yorh manages. Stops on JSONC or invalid JSON.
oc_config_file() { printf '%s/opencode.json' "$(oc_dir)"; }

check_config_editable() {
  local dir file
  dir="$(oc_dir)"; file="$(oc_config_file)"
  if [[ -e "$dir/opencode.jsonc" ]]; then
    die "Found $dir/opencode.jsonc. yorh can't merge into a JSONC file (jq would drop your comments).
Add the settings in $(yorh_rendered_fragment) to it by hand, or rename it to opencode.json without comments, then rerun."
  fi
  if [[ -e "$file" ]] && ! jq empty "$file" >/dev/null 2>&1; then
    die "$file is not plain JSON (comments or a syntax error?). yorh won't rewrite it.
Fix it, or add the settings in $(yorh_rendered_fragment) by hand, then rerun."
  fi
}

yorh_rendered_fragment() { printf '%s/state/opencode.fragment.rendered.json' "$YOR_HOME"; }
yorh_manifest() { printf '%s/state/install-manifest.json' "$YOR_HOME"; }

YOR_SKILLS="yor-dev yor-qa yor-fix"

# Model provider: sets YORH_PROVIDER, PROVIDER_NAME, PLAN_MODEL, BUILD_MODEL, KEY_ENV, API_URL.
# load_provider [name]  (no name: the one saved by install, else DEFAULT_PROVIDER)
load_provider() {
  local p="${1:-}"
  [[ -n "$p" ]] || p="$(cat "$YOR_HOME/state/provider" 2>/dev/null || true)"
  [[ -n "$p" ]] || p="$DEFAULT_PROVIDER"
  case "$p" in
    deepseek)
      PROVIDER_NAME="DeepSeek"; KEY_ENV="DEEPSEEK_API_KEY"; AUTH_NAME="deepseek"
      API_URL="https://api.deepseek.com/chat/completions"
      PLAN_MODEL="$DEEPSEEK_PLAN_MODEL"; BUILD_MODEL="$DEEPSEEK_BUILD_MODEL" ;;
    openrouter)
      PROVIDER_NAME="OpenRouter"; KEY_ENV="OPENROUTER_API_KEY"; AUTH_NAME="openrouter"
      API_URL="https://openrouter.ai/api/v1/chat/completions"
      PLAN_MODEL="$OPENROUTER_PLAN_MODEL"; BUILD_MODEL="$OPENROUTER_BUILD_MODEL" ;;
    free)
      PROVIDER_NAME="OpenCode free models"; KEY_ENV=""; AUTH_NAME="opencode"; API_URL=""
      PLAN_MODEL="$FREE_PLAN_MODEL"; BUILD_MODEL="$FREE_BUILD_MODEL" ;;
    *) die "unknown provider '$p' (use free, openrouter or deepseek)" ;;
  esac
  YORH_PROVIDER="$p"
  # Model overrides saved by `yorh install --plan-model/--build-model` (only for this provider).
  local f="$YOR_HOME/state/models" sp sb sprov
  if [[ -z "${1:-}" && -f "$f" ]]; then
    sprov="$(sed -n 's/^provider=//p' "$f")"; sp="$(sed -n 's/^plan=//p' "$f")"; sb="$(sed -n 's/^build=//p' "$f")"
    if [[ "$sprov" == "$p" ]]; then
      [[ -n "$sp" ]] && PLAN_MODEL="$sp"
      [[ -n "$sb" ]] && BUILD_MODEL="$sb"
    fi
  fi
}
