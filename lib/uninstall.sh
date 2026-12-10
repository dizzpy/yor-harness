#!/usr/bin/env bash
# yorh uninstall: undo exactly what install added. Keeps ~/.yor (profiles, reports, vault).

cmd_uninstall() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --yes|-y) YORH_ASSUME_YES=1; shift ;;
      -h|--help) echo "Usage: yorh uninstall [--yes]   (keeps ~/.yor)"; return 0 ;;
      *) die "unknown option: $1" ;;
    esac
  done
  local oc file man s
  oc="$(oc_dir)"; file="$(oc_config_file)"; man="$(yorh_manifest)"

  step "opencode.json"
  if [[ -f "$man" && -f "$file" ]]; then
    check_config_editable
    local work; work="$(mktemp -d)"
    unmerge_config "$file" "$man" "$work/opencode.json"
    apply_config_change "$work/opencode.json" "remove only what yorh added"
    rm -rf "$work"
    rm -f "$man"
  else
    ok "nothing to remove (no manifest or no config)"
  fi

  step "Skills"
  for s in $YOR_SKILLS; do
    if [[ -L "$oc/skills/$s" ]]; then rm "$oc/skills/$s"; ok "removed link $s"
    elif [[ -d "$oc/skills/$s" ]]; then rm -r "${oc:?}/skills/$s"; ok "removed $s"
    fi
  done
  rm -f "$YOR_HOME/state/yor-skill.ref"

  step "Global AGENTS.md"
  uninstall_agents_md "$oc/AGENTS.md"

  step "Done"
  cat <<EOF
  Kept $YOR_HOME (project manuals, reports, vault, backups).
  Repos you initialised still have a .yor-agents.md link (git-ignored); delete it if you like.
  To remove the command itself:  rm ~/.local/bin/yorh
EOF
}

uninstall_agents_md() {
  local f="$1" st="$YOR_HOME/state/global-agents-md.original" orig tpl="$YORH_ROOT/templates/global-AGENTS.md"
  [[ -e "$f" ]] || { ok "not present"; return 0; }
  orig="$(cat "$st" 2>/dev/null || true)"
  if [[ -n "$orig" && "$orig" != "none" && -f "$orig" ]]; then
    info "Your original AGENTS.md (from $orig) will be put back:"
    show_diff "$f" "$orig"
    if confirm "Restore it?"; then cp "$orig" "$f"; ok "restored your original $f"; rm -f "$st"; fi
    return 0
  fi
  if cmp -s "$f" "$tpl"; then
    rm "$f"; ok "removed $f"
  else
    warn "$f was edited since install"
    if confirm "Delete it anyway? (backed up first)"; then
      info "  backup: $(backup_file "$f")"; rm "$f"; ok "removed $f"
    fi
  fi
  rm -f "$st"
}
