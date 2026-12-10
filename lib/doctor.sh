#!/usr/bin/env bash
# yorh doctor: green/red checklist of the whole setup.

doctor_usage() {
  cat <<'EOF'
Usage: yorh doctor [--offline]

  --offline   skip the test calls to the model provider
EOF
}

D_FAIL=0; D_WARN=0
d_ok()   { ok "$1"; }
d_bad()  { bad "$1"; [[ -n "${2:-}" ]] && printf '      %s\n' "$2" >&2; D_FAIL=$((D_FAIL + 1)); }
d_warn() { warn "$1"; [[ -n "${2:-}" ]] && printf '      %s\n' "$2" >&2; D_WARN=$((D_WARN + 1)); }

cmd_doctor() {
  local offline=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --offline) offline=1; shift ;;
      -h|--help) doctor_usage; return 0 ;;
      *) doctor_usage >&2; die "unknown option: $1" ;;
    esac
  done
  local oc file man
  oc="$(oc_dir)"; file="$(oc_config_file)"; man="$(yorh_manifest)"

  step "Tools"
  if command -v opencode >/dev/null 2>&1; then
    local v; v="$(opencode_version)"
    if version_ge "$v" "$OPENCODE_MIN"; then d_ok "opencode $v"; else d_bad "opencode $v is older than $OPENCODE_MIN" "opencode upgrade"; fi
  else
    d_bad "opencode not installed" "brew install opencode"
  fi
  command -v jq >/dev/null 2>&1 && d_ok "jq" || d_bad "jq missing" "brew install jq"
  command -v uv >/dev/null 2>&1 && d_ok "uv" || d_warn "uv missing (needed for memory and code map)" "brew install uv"

  step "Skills"
  local s ref want
  for s in $YOR_SKILLS; do
    if [[ -f "$oc/skills/$s/SKILL.md" ]]; then d_ok "$s$( [[ -L "$oc/skills/$s" ]] && echo " (linked → $(readlink "$oc/skills/$s"))")"
    else d_bad "$s missing in $oc/skills" "yorh install"; fi
  done
  ref="$(cat "$YOR_HOME/state/yor-skill.ref" 2>/dev/null || true)"
  want="$YOR_SKILL_REF"
  if [[ "$ref" == "$want" ]]; then d_ok "yor-skill $ref (pinned)"
  elif [[ "$ref" == local:* ]]; then d_warn "yor-skill from a local folder (${ref#local:}), pin is $want"
  else d_warn "yor-skill ${ref:-unknown}, pin is $want" "yorh install"; fi
  for s in "$HOME/.claude/skills" "$HOME/.agents/skills"; do
    [[ -e "$s/yor-dev" ]] && d_warn "a second copy of yor-dev is in $s (opencode may load either)" "remove $s/yor-dev $s/yor-qa $s/yor-fix"
  done

  step "Global AGENTS.md"
  if [[ -f "$oc/AGENTS.md" ]]; then
    if cmp -s "$oc/AGENTS.md" "$YORH_ROOT/templates/global-AGENTS.md"; then d_ok "$oc/AGENTS.md (Yor's version)"
    else d_warn "$oc/AGENTS.md differs from Yor's template (fine if you edited it)"; fi
  else
    d_bad "$oc/AGENTS.md missing" "yorh install"
  fi

  step "opencode config"
  doctor_config "$oc" "$file" "$man"

  step "Model login: $PROVIDER_NAME (provider: $YORH_PROVIDER)"
  doctor_key "$offline"

  step "Memory and code map"
  info "  Basic Memory and Graphify are not part of this version yet (phases 2 and 3)"

  if git rev-parse --show-toplevel >/dev/null 2>&1; then
    step "This repo"
    doctor_repo
  fi

  info ""
  if [[ $D_FAIL -gt 0 ]]; then
    printf '%s%d problem(s), %d warning(s).%s\n' "$C_RED" "$D_FAIL" "$D_WARN" "$C_0"; return 1
  fi
  printf '%sAll good%s (%d warning(s)).\n' "$C_GRN" "$C_0" "$D_WARN"
}

doctor_config() {
  local oc="$1" file="$2" man="$3"
  if [[ -e "$oc/opencode.jsonc" ]]; then
    d_bad "$oc/opencode.jsonc exists; yorh only manages opencode.json" "move the settings into opencode.json, or add $(yorh_rendered_fragment) by hand"
    return 0
  fi
  [[ -f "$file" ]] || { d_bad "$file missing" "yorh install"; return 0; }
  jq empty "$file" >/dev/null 2>&1 || { d_bad "$file is not valid JSON"; return 0; }
  [[ -f "$man" ]] || { d_bad "no install manifest ($man)" "yorh install"; return 0; }

  local missing
  missing="$(jq -n --slurpfile c "$file" --slurpfile m "$man" '
    [$m[0].permissions[] as $r | select(($c[0].permissions // []) | any(.[]; . == $r) | not)] | length')"
  if [[ "$missing" == "0" ]]; then d_ok "all $(jq '.permissions | length' "$man") Yor permission rules present"
  else d_bad "$missing Yor permission rule(s) missing from $file" "yorh install"; fi

  if jq -e '[.. | objects | select(has("resource")) | .resource | select(startswith("~") or test("__[A-Z_]+__"))] | length == 0' "$file" >/dev/null; then
    d_ok "permission paths are absolute"
  else
    d_bad "a permission pattern starts with '~' or has a placeholder" "yorh install"
  fi
  jq -e '(.instructions // []) | index(".yor-agents.md")' "$file" >/dev/null && d_ok "instructions include .yor-agents.md" \
    || d_bad "instructions entry .yor-agents.md missing" "yorh install"

  command -v opencode >/dev/null 2>&1 || return 0
  local agents
  if ! agents="$(opencode_effective_agents)"; then
    d_bad "opencode could not load the config (opencode --standalone debug agents failed)"; return 0
  fi
  local plan_model build_model
  plan_model="$(printf '%s' "$agents" | jq -r '.[] | select(.id == "yor-plan") | "\(.model.providerID)/\(.model.id)"')"
  build_model="$(printf '%s' "$agents" | jq -r '.[] | select(.id == "build") | "\(.model.providerID // "")/\(.model.id // "")"')"
  [[ "$plan_model" == "$PLAN_MODEL" ]] && d_ok "yor-plan agent on $plan_model" || d_bad "yor-plan agent ${plan_model:+on $plan_model }not as expected ($PLAN_MODEL)" "yorh install"
  [[ "$build_model" == "$BUILD_MODEL" ]] && d_ok "build agent on $build_model" || d_warn "build agent on ${build_model:-default}, expected $BUILD_MODEL"
  printf '%s' "$agents" | jq -e 'map(.id) | index("yor-planner")' >/dev/null && d_ok "yor-planner subagent defined" || d_bad "yor-planner subagent missing" "yorh install"

  local lost; lost="$(effective_lost_denies "$agents")"
  if [[ -z "$lost" ]]; then d_ok "every Yor deny rule wins after the merge (build, yor-plan)"
  else d_bad "deny rules overridden by later rules:" "$(printf '%s' "$lost" | head -n 5)"; fi
}

doctor_key() {
  local offline="$1" in_env=0 in_auth=0
  [[ -n "$KEY_ENV" && -n "${!KEY_ENV:-}" ]] && in_env=1
  if command -v opencode >/dev/null 2>&1 && opencode auth list 2>/dev/null | grep -qi "^$AUTH_NAME"; then in_auth=1; fi
  if [[ $in_auth -eq 1 ]]; then d_ok "$PROVIDER_NAME saved in opencode auth (works from the Dock too)"; fi
  if [[ $in_env -eq 1 ]]; then
    d_ok "$KEY_ENV set in this shell"
    [[ $in_auth -eq 1 ]] || d_warn "key only in your shell: opencode opened from the Dock won't see it" "opencode auth login $AUTH_NAME"
  fi
  if [[ $in_env -eq 0 && $in_auth -eq 0 ]]; then
    d_bad "no $PROVIDER_NAME login found" "opencode auth login $AUTH_NAME${KEY_ENV:+   (or export $KEY_ENV=...)}"
    return 0
  fi
  [[ "$offline" -eq 1 ]] && { info "  test calls skipped (--offline)"; return 0; }

  local m
  for m in "$BUILD_MODEL" "$PLAN_MODEL"; do
    if [[ $in_env -eq 1 ]]; then doctor_call_api "${m#*/}"
    else doctor_call_opencode "$m"; fi
  done
}

# 1-token request straight to the API. The key goes in through a pipe, never on the command line.
doctor_call_api() {
  local model="$1" code body
  body="$(mktemp)"
  code="$(printf 'Authorization: Bearer %s\n' "${!KEY_ENV}" | curl -sS -o "$body" -w '%{http_code}' --max-time 30 \
    -H @- -H 'Content-Type: application/json' \
    -d "{\"model\":\"$model\",\"max_tokens\":1,\"messages\":[{\"role\":\"user\",\"content\":\"hi\"}]}" \
    "$API_URL" 2>/dev/null || echo 000)"
  case "$code" in
    200) d_ok "test call: $model answers" ;;
    401) d_bad "test call: $model refused the key (401)" "check $KEY_ENV" ;;
    402) d_bad "test call: $model: insufficient balance (402)" "top up the $PROVIDER_NAME account" ;;
    400|404) d_bad "test call: $model not accepted ($code): $(jq -r '.error.message // empty' "$body" 2>/dev/null | head -c 160)" \
               "the model may have been renamed or retired; check $PROVIDER_NAME's model list and versions.env" ;;
    000) d_warn "test call: no answer from $API_URL (offline?)" ;;
    *) d_warn "test call: $model returned HTTP $code" ;;
  esac
  rm -f "$body"
}

doctor_call_opencode() {
  local model="$1" tmp out
  tmp="$(mktemp -d)"
  # --standalone: a fresh server with the current config and logins (the background one may be stale).
  if out="$(cd "$tmp" && opencode run --standalone --archived --model "$model" "Reply with the single word OK." 2>&1)" \
     && ! printf '%s' "$out" | grep -q '^Error:'; then
    d_ok "test call through opencode: $model answers"
  else
    d_bad "test call through opencode: $model failed" "$(printf '%s' "$out" | grep -v '^$' | tail -n 1)"
  fi
  rm -rf "$tmp"
}

doctor_repo() {
  local root slug master link ex gitdir
  root="$(git rev-parse --show-toplevel)"
  link="$root/.yor-agents.md"
  if [[ ! -e "$link" && ! -L "$link" ]]; then
    d_warn "not initialised for Yor" "yorh init"; return 0
  fi
  if [[ -L "$link" ]]; then
    master="$(readlink "$link")"
    [[ -f "$master" ]] && d_ok ".yor-agents.md → $master" || d_bad ".yor-agents.md points to a missing file ($master)" "yorh init"
  else
    d_warn ".yor-agents.md is a copy, not a link; rerun yorh init after editing the master"
  fi
  gitdir="$(git -C "$root" rev-parse --git-common-dir)"; [[ "$gitdir" == /* ]] || gitdir="$root/$gitdir"
  ex="$gitdir/info/exclude"
  if grep -qxF ".yor-agents.md" "$ex" 2>/dev/null && grep -qxF ".yor-qa/" "$ex" 2>/dev/null; then d_ok "hidden from git ($ex)"
  else d_bad ".yor-agents.md / .yor-qa/ not in $ex" "yorh init"; fi
  if [[ -n "$(git -C "$root" status --porcelain -- .yor-agents.md .yor-qa 2>/dev/null)" ]]; then
    d_bad "git status shows Yor files"
  fi
}
