#!/usr/bin/env bash
# yorh install: global setup. Safe to run again (idempotent).

install_usage() {
  cat <<'EOF'
Usage: yorh install [--yes] [--provider free|openrouter|deepseek] [--plan-model <m>] [--build-model <m>] [--skill-dir <path>] [--link] [--skip-skills]

  --yes               answer yes to every question (for scripts)
  --provider <name>   free (OpenCode's free models, for testing), openrouter or deepseek; remembered
  --plan-model <m>    override the planning model, e.g. opencode/iceman-free (remembered)
  --build-model <m>   override the building model (remembered)
  --skill-dir <path>  install yor-skill from a local clone instead of GitHub
  --link              with --skill-dir: symlink the skills (for editing them)
  --skip-skills       leave the installed skills alone
EOF
}

AGENTS_MARKER="Written by yorh install"

cmd_install() {
  local skill_dir="" link=0 skip_skills=0 plan_m="" build_m="" prov_given=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --yes|-y) YORH_ASSUME_YES=1; shift ;;
      --skill-dir) skill_dir="${2:-}"; [[ -n "$skill_dir" ]] || die "--skill-dir needs a path"; shift 2 ;;
      --link) link=1; shift ;;
      --provider) load_provider "${2:-}"; prov_given=1; shift 2 ;;
      --plan-model) plan_m="${2:-}"; [[ "$plan_m" == */* ]] || die "--plan-model needs provider/model"; shift 2 ;;
      --build-model) build_m="${2:-}"; [[ "$build_m" == */* ]] || die "--build-model needs provider/model"; shift 2 ;;
      --skip-skills) skip_skills=1; shift ;;
      -h|--help) install_usage; return 0 ;;
      *) install_usage >&2; die "unknown option: $1" ;;
    esac
  done
  [[ $link -eq 0 || -n "$skill_dir" ]] || die "--link needs --skill-dir <local clone>"
  [[ -n "$plan_m" ]] && PLAN_MODEL="$plan_m"
  [[ -n "$build_m" ]] && BUILD_MODEL="$build_m"

  local oc; oc="$(oc_dir)"

  step "Checking requirements"
  install_check_requirements

  step "Provider: $PROVIDER_NAME (plan $PLAN_MODEL, build $BUILD_MODEL)"

  step "Preparing opencode settings"
  render_fragment "$(yorh_rendered_fragment)"
  check_config_editable   # stops before anything changes if the config is JSONC or broken
  ok "settings rendered with absolute paths ($(yorh_rendered_fragment))"

  mkdir -p "$YOR_HOME/projects" "$YOR_HOME/vault/projects" "$YOR_HOME/backups" "$YOR_HOME/guards" "$YOR_HOME/state" "$oc"

  if [[ $skip_skills -eq 1 ]]; then
    step "Skills: skipped (--skip-skills)"
  else
    step "Installing yor-skill"
    install_skills "$skill_dir" "$link"
  fi

  step "Global AGENTS.md (Yor's identity)"
  install_global_agents_md

  step "opencode.json (models, agents, permissions)"
  install_merge_config
  printf '%s\n' "$YORH_PROVIDER" >"$YOR_HOME/state/provider"
  if [[ -n "$plan_m" || -n "$build_m" ]]; then
    printf 'provider=%s\nplan=%s\nbuild=%s\n' "$YORH_PROVIDER" "$PLAN_MODEL" "$BUILD_MODEL" >"$YOR_HOME/state/models"
  elif [[ $prov_given -eq 1 ]]; then
    rm -f "$YOR_HOME/state/models"   # new provider, its default models
  fi

  step "Done"
  cat <<EOF

Next:
  1. $(install_key_hint)
  2. yorh doctor                      check everything, including a tiny test call
  3. cd <your repo> && yorh init      per project

Planning:  switch to the yor-plan agent (Tab), run /yor-dev <id> --plan-only, approve.
Building:  switch to build, run /yor-dev <id>.
EOF
}

install_key_hint() {
  if [[ -z "$KEY_ENV" ]]; then
    printf 'Sign in:  opencode auth login opencode   (free models need no key)'
  else
    printf '%s key:  opencode auth login %s   (or export %s=... for terminal launches only)' "$PROVIDER_NAME" "$AUTH_NAME" "$KEY_ENV"
  fi
}

install_check_requirements() {
  [[ "$(uname -s)" == "Darwin" ]] && ok "macOS" || warn "not macOS: yorh is built and tested on macOS only"
  require_cmd jq "Install it: brew install jq"
  require_cmd git
  require_cmd curl
  require_cmd tar
  if ! command -v opencode >/dev/null 2>&1; then
    die "opencode is not installed. Install it with:  brew install opencode   (or see https://opencode.ai), then rerun."
  fi
  local v; v="$(opencode_version)"
  version_ge "$v" "$OPENCODE_MIN" || die "opencode $v is too old: yorh writes the v2 config format (needs >= $OPENCODE_MIN). Run: opencode upgrade"
  ok "opencode $v, jq, git"
  command -v uv >/dev/null 2>&1 && ok "uv (for memory and code map, later)" || warn "uv not found; needed later for Basic Memory and Graphify (brew install uv)"
}

# install_skills <local-dir|""> <link 0|1>
install_skills() {
  local src="$1" link="$2" oc dest tmp="" s from ref
  oc="$(oc_dir)"; dest="$oc/skills"
  mkdir -p "$dest"

  if [[ -n "$src" ]]; then
    src="$(cd "$src" && pwd)" || die "no such folder: $1"
    ref="local:$src"
  else
    tmp="$(mktemp -d)"
    info "  downloading $YOR_SKILL_REPO@$YOR_SKILL_REF"
    curl -fsSL "https://codeload.github.com/$YOR_SKILL_REPO/tar.gz/$YOR_SKILL_REF" | tar -xz -C "$tmp" \
      || { rm -rf "$tmp"; die "download of $YOR_SKILL_REPO@$YOR_SKILL_REF failed"; }
    src="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -n1)"
    ref="$YOR_SKILL_REF"
  fi
  [[ -f "$src/skills/yor-dev/SKILL.md" ]] || { [[ -n "$tmp" ]] && rm -rf "$tmp"; die "$src does not look like yor-skill (no skills/yor-dev/SKILL.md)"; }

  for s in $YOR_SKILLS; do
    from="$src/skills/$s"
    [[ -d "$from" ]] || die "yor-skill is missing skills/$s"
    if [[ $link -eq 1 ]]; then
      if [[ -L "$dest/$s" && "$(readlink "$dest/$s")" == "$from" ]]; then ok "$s (linked)"; continue; fi
      install_replace_skill "$dest/$s"
      ln -s "$from" "$dest/$s"
      ok "$s → $from (symlink)"
    else
      if [[ -d "$dest/$s" && ! -L "$dest/$s" ]] && diff -rq "$from" "$dest/$s" >/dev/null 2>&1; then ok "$s (up to date)"; continue; fi
      install_replace_skill "$dest/$s"
      cp -R "$from" "$dest/$s"
      ok "$s"
    fi
  done

  rm -rf "$YOR_HOME/guards.new"; mkdir -p "$YOR_HOME/guards.new"
  cp "$src"/guards/* "$YOR_HOME/guards.new/" 2>/dev/null || true
  rm -rf "$YOR_HOME/guards"; mv "$YOR_HOME/guards.new" "$YOR_HOME/guards"
  printf '%s\n' "$ref" >"$YOR_HOME/state/yor-skill.ref"
  [[ -n "$tmp" ]] && rm -rf "$tmp"
  ok "skills in $dest (yor-skill $ref); guard files copied to $YOR_HOME/guards"

  for other in "$HOME/.claude/skills" "$HOME/.agents/skills"; do
    if [[ -e "$other/yor-dev" ]]; then
      warn "another copy of yor-dev is in $other (opencode reads that folder too). Remove it to avoid two versions:  $other/yor-dev $other/yor-qa $other/yor-fix"
    fi
  done
}

# Move an existing skill out of the way (backed up, never just deleted).
install_replace_skill() {
  local p="$1" b
  if [[ -L "$p" ]]; then rm "$p"; return 0; fi
  [[ -e "$p" ]] || return 0
  if [[ -z "$YORH_BACKUP_DIR" ]]; then YORH_BACKUP_DIR="$YOR_HOME/backups/$(timestamp)"; mkdir -p "$YORH_BACKUP_DIR"; fi
  b="$YORH_BACKUP_DIR/skills"; mkdir -p "$b"
  mv "$p" "$b/"
  info "  previous $(basename "$p") moved to $b/"
}

install_global_agents_md() {
  local f tpl prev_state
  f="$(oc_dir)/AGENTS.md"; tpl="$YORH_ROOT/templates/global-AGENTS.md"
  prev_state="$YOR_HOME/state/global-agents-md.original"
  if [[ ! -e "$f" ]]; then
    cp "$tpl" "$f"; ok "wrote $f"
    [[ -e "$prev_state" ]] || printf 'none\n' >"$prev_state"
    return 0
  fi
  if cmp -s "$f" "$tpl"; then ok "$f already up to date"; return 0; fi
  info "Changes to $f:"
  show_diff "$f" "$tpl"
  if ! confirm "Replace $f with Yor's version?"; then
    warn "kept your $f (Yor's version: $tpl)"
    return 0
  fi
  local b; b="$(backup_file "$f")"
  info "  backup: $b"
  # Remember the user's own original once, so uninstall can put it back.
  if [[ ! -e "$prev_state" ]] && ! grep -q "$AGENTS_MARKER" "$f"; then
    printf '%s\n' "$b" >"$prev_state"
  fi
  cp "$tpl" "$f"; ok "wrote $f"
}

install_merge_config() {
  local file man work
  file="$(oc_config_file)"; man="$(yorh_manifest)"
  work="$(mktemp -d)"
  merge_config "$( [[ -e "$file" ]] && printf '%s' "$file" )" "$(yorh_rendered_fragment)" \
    "$( [[ -e "$man" ]] && printf '%s' "$man" )" "$work/opencode.json" "$work/manifest.json"
  apply_config_change "$work/opencode.json" "yorh install"
  cp "$work/manifest.json" "$man"
  rm -rf "$work"
  ok "manifest: $man"
  install_verify_effective
}

# Ask opencode itself how it reads the merged config: our agents exist, our denies win.
install_verify_effective() {
  local out
  if ! out="$(opencode_effective_agents)"; then
    warn "could not ask opencode to load the config (opencode debug agents failed). Run: yorh doctor"
    return 0
  fi
  if ! printf '%s' "$out" | jq -e 'map(.id) | index("yor-plan")' >/dev/null 2>&1; then
    warn "opencode did not load the yor-plan agent. Run: yorh doctor"
    return 0
  fi
  local lost; lost="$(effective_lost_denies "$out")"
  if [[ -n "$lost" ]]; then
    bad "some deny rules are overridden by later rules in the merged config:"
    printf '%s\n' "$lost" | sed 's/^/      /' >&2
  else
    ok "opencode loads the config; every deny rule wins in build and yor-plan"
  fi
}

# opencode's own view of the agents, from the merged config (private server, no background service).
opencode_effective_agents() {
  local tmp; tmp="$(mktemp -d)"
  ( cd "$tmp" && opencode --standalone debug agents 2>/dev/null )
  local rc=$?; rmdir "$tmp" 2>/dev/null || true
  return $rc
}

# For each deny rule yorh added, find the last rule in the agent's effective list that matches
# it (same or "*" action, same or "*" resource). If that last rule isn't a deny, report it.
effective_lost_denies() {
  local agents_json="$1"
  printf '%s' "$agents_json" | jq -r --slurpfile m "$(yorh_manifest)" '
    ($m[0].permissions | map(select(.effect == "deny"))) as $denies
    | .[] | select(.id == "build" or .id == "yor-plan") | . as $a
    | $denies[] as $d
    | [ $a.permissions[] | select((.action == $d.action or .action == "*") and (.resource == $d.resource or .resource == "*")) ]
    | last
    | select(. != null and .effect != "deny")
    | "\($a.id): \($d.action) \($d.resource) deny is overridden by \(.action) \(.resource) \(.effect)"'
}
