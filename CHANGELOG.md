# Changelog

## 0.1.0 (unreleased)
- `yorh install`: installs yor-skill (pinned `v0.1.0`), writes the global `AGENTS.md`, and merges models, the `yor-plan` and `yor-planner` agents, instructions and permission rules into `opencode.json` (opencode v2 format). Records every change in a manifest; diff, confirm and backup before each change; stops on JSONC.
- `yorh init`: project manual drafted from the repo, master copy in `~/.yor/projects/<slug>/`, linked as `.yor-agents.md`, hidden through `.git/info/exclude`.
- `yorh doctor`: tools, skills, config, effective rule order (asks opencode), key (env or opencode auth), test calls, repo state.
- `--provider free|openrouter|deepseek` and `--plan-model`/`--build-model` on install (remembered); doctor checks the matching key and makes its test calls through that provider (fresh `--standalone` server).
- `yorh ui`: Ink dashboard (status, models, projects and reports, help), bundled into one file; needs Node 22+.
- One-line install: Homebrew formula (`brew install dizzpy/tap/yorh`, installs `yor` and `yorh`, depends on opencode, node, jq) and `install.sh` that installs Homebrew first when needed. `scripts/release.sh` prepares the tap formula.
- Setup wizard on first `yor` (or `yor setup`): models, live install, sign-in hand-off to opencode, check. Reapplies settings after an upgrade.
- `yorh update`, `yorh uninstall` (removes only what the manifest lists).
