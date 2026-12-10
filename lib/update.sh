#!/usr/bin/env bash
# yorh update: get the latest harness, then rerun install (skills at the new pin, config re-merged).

cmd_update() {
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    echo "Usage: yorh update [install options]   (pulls the harness, then runs yorh install)"; return 0
  fi
  # Installed with Homebrew: let brew replace the files, then reapply settings with the new version.
  if [[ "$YORH_ROOT" == */Cellar/yorh/* ]]; then
    step "Updating with Homebrew"
    brew upgrade yorh || warn "brew upgrade reported a problem (maybe already the latest)"
    exec "$(brew --prefix)/bin/yorh" install "$@"
  fi
  step "Updating the harness in $YORH_ROOT"
  if git -C "$YORH_ROOT" rev-parse --git-dir >/dev/null 2>&1 && git -C "$YORH_ROOT" remote get-url origin >/dev/null 2>&1; then
    if [[ -n "$(git -C "$YORH_ROOT" status --porcelain)" ]]; then
      warn "$YORH_ROOT has local changes; not pulling. Reinstalling from the files as they are."
    else
      local before after
      before="$(git -C "$YORH_ROOT" rev-parse HEAD)"
      git -C "$YORH_ROOT" pull --ff-only --quiet || die "git pull failed in $YORH_ROOT"
      after="$(git -C "$YORH_ROOT" rev-parse HEAD)"
      if [[ "$before" == "$after" ]]; then ok "already the latest"; else ok "updated ${before:0:7} → ${after:0:7}"; fi
    fi
  else
    warn "$YORH_ROOT is not a git clone; reinstalling from the files as they are"
  fi
  # Run the (possibly new) code.
  exec "$YORH_ROOT/bin/yorh" install "$@"
}
