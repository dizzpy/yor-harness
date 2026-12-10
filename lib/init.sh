#!/usr/bin/env bash
# yorh init: prepare the current git repo. Adds nothing git can see.

init_usage() {
  cat <<'EOF'
Usage: yorh init [--yes] [--slug <name>] [--regenerate]

Run inside a git repo. Creates ~/.yor/projects/<slug>/ and the vault folder,
writes the project manual (master copy in ~/.yor), links it into the repo as
.yor-agents.md and hides it from git via .git/info/exclude.

  --slug <name>   use this project name instead of the remote/folder name
  --regenerate    rebuild the manual from the repo (the old one is backed up)
  --yes           answer yes to every question
EOF
}

cmd_init() {
  local slug="" regen=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --yes|-y) YORH_ASSUME_YES=1; shift ;;
      --slug) slug="${2:-}"; [[ -n "$slug" ]] || die "--slug needs a name"; shift 2 ;;
      --regenerate) regen=1; shift ;;
      -h|--help) init_usage; return 0 ;;
      *) init_usage >&2; die "unknown option: $1" ;;
    esac
  done

  local root gitdir
  root="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not inside a git repo. cd into your project first."
  gitdir="$(git -C "$root" rev-parse --git-common-dir)"
  [[ "$gitdir" == /* ]] || gitdir="$root/$gitdir"
  [[ -n "$slug" ]] || slug="$(slug_from_repo "$root")"
  [[ "$slug" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "bad slug '$slug' (use a-z, 0-9 and -). Try: yorh init --slug <name>"

  local pdir="$YOR_HOME/projects/$slug" vdir="$YOR_HOME/vault/projects/$slug"
  local master="$pdir/AGENTS.md" link="$root/.yor-agents.md"

  step "Project $slug ($root)"
  init_check_same_project "$pdir" "$root"
  mkdir -p "$pdir" "$vdir"
  ok "$pdir"
  ok "$vdir"

  step "Project manual"
  if [[ -e "$master" && $regen -eq 0 ]]; then
    ok "using the existing master copy $master (rebuild with --regenerate)"
  else
    local draft; draft="$(mktemp)"
    init_render_manual "$root" "$slug" "$master" >"$draft"
    info ""
    sed 's/^/  │ /' "$draft"
    info ""
    if [[ -e "$master" ]]; then
      info "Changes to $master:"; show_diff "$master" "$draft"
    fi
    if confirm "Write this manual to $master?"; then
      [[ -e "$master" ]] && info "  backup: $(backup_file "$master")"
      cp "$draft" "$master"; ok "wrote $master"
    else
      rm -f "$draft"
      die "Stopped. Nothing written. (Edit the template or rerun.)"
    fi
    rm -f "$draft"
  fi

  step "Link into the repo"
  init_link "$master" "$link"

  step "Hide from git"
  init_exclude "$gitdir" ".yor-agents.md" ".yor-qa/"
  if git -C "$root" ls-files --error-unmatch .yor-agents.md >/dev/null 2>&1; then
    warn ".yor-agents.md is tracked by git in this repo; the exclude can't hide a tracked file"
  fi
  if [[ -n "$(git -C "$root" status --porcelain --ignored=no -- .yor-agents.md .yor-qa 2>/dev/null)" ]]; then
    warn "git status still shows Yor files; check $gitdir/info/exclude"
  else
    ok "git status shows no Yor files"
  fi
  if [[ -e "$root/AGENTS.md" ]]; then
    ok "the repo's own AGENTS.md is left alone; opencode loads both"
  fi

  printf 'repo=%s\nslug=%s\n' "$root" "$slug" >"$pdir/.yorh-project"

  step "Done"
  cat <<EOF

  Review and edit the manual:  $master
  First story:  open opencode here, switch to yor-plan (Tab), run /yor-dev <id> --plan-only
                (yor-dev creates project.yaml with you on its first run)
EOF
}

# Same slug used for a different repo? Fine when it's a re-clone (same remote); otherwise ask.
init_check_same_project() {
  local pdir="$1" root="$2" prev
  [[ -f "$pdir/.yorh-project" ]] || return 0
  prev="$(sed -n 's/^repo=//p' "$pdir/.yorh-project")"
  [[ -z "$prev" || "$prev" == "$root" ]] && return 0
  if [[ -d "$prev/.git" || -f "$prev/.git" ]] && [[ "$prev" != "$root" ]]; then
    warn "project $(basename "$pdir") is already linked to $prev"
    confirm "Use the same Yor project for $root too (e.g. a second clone)?" \
      || die "Stopped. Pick another name with: yorh init --slug <name>"
  else
    info "  $prev no longer exists; treating this as a re-clone"
  fi
}

init_link() {
  local master="$1" link="$2"
  if [[ -L "$link" ]]; then
    if [[ "$(readlink "$link")" == "$master" ]]; then ok ".yor-agents.md → $master"; return 0; fi
    warn ".yor-agents.md points to $(readlink "$link")"
    confirm "Point it to $master?" || die "Stopped."
    rm "$link"
  elif [[ -e "$link" ]]; then
    if cmp -s "$link" "$master"; then
      rm "$link"
    else
      warn "$link is a regular file that differs from the master copy"
      show_diff "$master" "$link"
      confirm "Replace it with a link to $master? (backed up first)" || die "Stopped."
      info "  backup: $(backup_file "$link")"
      rm "$link"
    fi
  fi
  if ln -s "$master" "$link" 2>/dev/null; then
    ok ".yor-agents.md → $master"
  else
    cp "$master" "$link"
    warn "symlink failed; copied instead. Rerun yorh init after editing the master copy."
  fi
}

init_exclude() {
  local gitdir="$1"; shift
  local ex="$gitdir/info/exclude" line
  mkdir -p "$gitdir/info"; touch "$ex"
  for line in "$@"; do
    if grep -qxF "$line" "$ex"; then ok "$line already excluded"; else
      [[ -s "$ex" && -n "$(tail -c1 "$ex")" ]] && printf '\n' >>"$ex"
      grep -qxF '# Yor (yorh init)' "$ex" || printf '# Yor (yorh init)\n' >>"$ex"
      printf '%s\n' "$line" >>"$ex"; ok "added $line to $ex"
    fi
  done
}

# ---- draft manual from what's in the repo --------------------------------------------------

init_render_manual() {
  local root="$1" slug="$2" master="$3" name stack commands map
  name="$(basename "$root")"
  stack="$(init_detect_stack "$root")"
  commands="$(init_detect_commands "$root")"
  map="$(init_detect_map "$root")"
  [[ -n "$stack" ]] || stack="- (fill in: language, framework, database, test tools)"
  [[ -n "$commands" ]] || commands="- (fill in: install, dev, test, lint, typecheck, build)"
  [[ -n "$map" ]] || map="- (fill in)"
  # Values go through the environment: macOS awk rejects newlines in -v.
  Y_SLUG="$slug" Y_MASTER="$master" Y_NAME="$name" Y_STACK="$stack" Y_COMMANDS="$commands" Y_MAP="$map" \
  awk '
    function rep(s, k, v,   i) {
      while ((i = index(s, k)) > 0) s = substr(s, 1, i - 1) v substr(s, i + length(k))
      return s
    }
    { if ($0 == "{{STACK}}") { print ENVIRON["Y_STACK"]; next }
      if ($0 == "{{COMMANDS}}") { print ENVIRON["Y_COMMANDS"]; next }
      if ($0 == "{{MAP}}") { print ENVIRON["Y_MAP"]; next }
      line = rep($0, "{{SLUG}}", ENVIRON["Y_SLUG"])
      line = rep(line, "{{MASTER}}", ENVIRON["Y_MASTER"])
      line = rep(line, "{{NAME}}", ENVIRON["Y_NAME"])
      print line }' "$YORH_ROOT/templates/project-AGENTS.md"
}

G=" <!-- guessed -->"

init_pkg_manager() {
  local r="$1"
  if [[ -f "$r/pnpm-lock.yaml" ]]; then echo pnpm
  elif [[ -f "$r/yarn.lock" ]]; then echo yarn
  elif [[ -f "$r/bun.lockb" || -f "$r/bun.lock" ]]; then echo bun
  elif [[ -f "$r/package-lock.json" ]]; then echo npm
  else echo npm; fi
}

init_detect_stack() {
  local r="$1" deps pm
  if [[ -f "$r/package.json" ]] && jq empty "$r/package.json" >/dev/null 2>&1; then
    pm="$(init_pkg_manager "$r")"
    deps="$(jq -r '((.dependencies // {}) + (.devDependencies // {})) | keys[]' "$r/package.json" 2>/dev/null)"
    local found="" d label
    for d in next react vue nuxt svelte @sveltejs/kit @angular/core express fastify @nestjs/core hono \
             prisma drizzle-orm typeorm mongoose tailwindcss typescript vitest jest @playwright/test cypress; do
      if printf '%s\n' "$deps" | grep -qxF "$d"; then
        case "$d" in
          @sveltejs/kit) label="SvelteKit" ;; @angular/core) label="Angular" ;; @nestjs/core) label="NestJS" ;;
          @playwright/test) label="Playwright" ;; drizzle-orm) label="Drizzle" ;; *) label="$d" ;;
        esac
        found="${found:+$found, }$label"
      fi
    done
    echo "- JavaScript/TypeScript, package manager: $pm$G"
    [[ -n "$found" ]] && echo "- Uses: $found$G"
  fi
  [[ -f "$r/pyproject.toml" || -f "$r/requirements.txt" ]] && echo "- Python$( [[ -f "$r/pyproject.toml" ]] && grep -q 'tool.poetry' "$r/pyproject.toml" && echo ' (Poetry)')$( [[ -f "$r/uv.lock" ]] && echo ' (uv)')$G"
  [[ -f "$r/go.mod" ]] && echo "- Go ($(sed -n 's/^module //p' "$r/go.mod" | head -n1))$G"
  [[ -f "$r/Cargo.toml" ]] && echo "- Rust$G"
  [[ -f "$r/pom.xml" ]] && echo "- Java (Maven)$G"
  [[ -f "$r/build.gradle" || -f "$r/build.gradle.kts" ]] && echo "- JVM (Gradle)$G"
  [[ -f "$r/composer.json" ]] && echo "- PHP (Composer)$G"
  [[ -f "$r/Gemfile" ]] && echo "- Ruby (Bundler)$G"
  [[ -f "$r/docker-compose.yml" || -f "$r/compose.yaml" || -f "$r/docker-compose.yaml" ]] && echo "- Docker Compose for local services$G"
  return 0
}

init_detect_commands() {
  local r="$1" pm run s
  if [[ -f "$r/package.json" ]] && jq empty "$r/package.json" >/dev/null 2>&1; then
    pm="$(init_pkg_manager "$r")"
    case "$pm" in npm) run="npm run" ;; *) run="$pm" ;; esac
    echo "- Install: \`$pm install\`$G"
    for s in dev start build test test:e2e e2e lint typecheck type-check format; do
      if jq -e --arg s "$s" '.scripts[$s] != null' "$r/package.json" >/dev/null 2>&1; then
        echo "- $s: \`$run $s\`$G"
      fi
    done
  fi
  if [[ -f "$r/Makefile" ]]; then
    local t; t="$(grep -E '^[a-zA-Z0-9_-]+:' "$r/Makefile" | cut -d: -f1 | grep -E '^(test|lint|build|dev|run|check|fmt|format)$' | tr '\n' ' ')"
    [[ -n "$t" ]] && echo "- Make targets: $t$G"
  fi
  [[ -f "$r/go.mod" ]] && echo "- Test: \`go test ./...\`$G"
  [[ -f "$r/Cargo.toml" ]] && echo "- Test: \`cargo test\`; lint: \`cargo clippy\`$G"
  [[ -f "$r/pyproject.toml" ]] && grep -q pytest "$r/pyproject.toml" 2>/dev/null && echo "- Test: \`pytest\`$G"
  return 0
}

init_detect_map() {
  local r="$1" d
  for d in "$r"/*/; do
    [[ -d "$d" ]] || continue
    d="$(basename "$d")"
    case "$d" in node_modules|dist|build|out|coverage|vendor|target|tmp|__pycache__) continue ;; esac
    echo "- \`$d/\`$G"
  done | head -n 15
  return 0
}
