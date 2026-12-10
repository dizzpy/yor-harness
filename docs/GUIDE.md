# Yor: the full guide

## 1. What exists today

| Part | Status | Where |
|---|---|---|
| `yorh` install / init / doctor / update / uninstall | ✅ Phase 1, built | this repo |
| Models: free (testing), OpenRouter, DeepSeek | ✅ | `yorh install --provider …` |
| Skills `/yor-dev`, `/yor-qa`, `/yor-fix` | ✅ v0.1.0 | the separate **yor-skill** repo |
| Dashboard: type `yor` (Ink) | ✅ | `ui/` in this repo |
| **Memory: Obsidian + Basic Memory** | ⏳ Phase 2, not built | will use `~/.yor/vault` (the empty folder is already created) |
| **Code map: Graphify** | ⏳ Phase 3, not built | will write to `~/.yor/projects/<slug>/graph/` |
| More skills, cost report | ⏳ Phase 4 | yor-skill repo |

So Obsidian and Graphify are not installed or wired in yet. You can open `~/.yor/vault` in Obsidian today, but it stays empty until Phase 2 teaches the skills to write there.

## 1b. Install on a new Mac
```bash
curl -fsSL https://raw.githubusercontent.com/dizzpy/yor-harness/main/install.sh | bash   # or: brew install dizzpy/tap/yorh
yor            # setup wizard: models → install → sign in → check
```
With Homebrew, Yor's files live in `$(brew --prefix)/Cellar/yorh/<version>/libexec` and `yor`/`yorh` are in `$(brew --prefix)/bin`.

## 2. Where everything lives on your Mac

```
~/Dev/yor-harness/                 THIS REPO: the installer and config (you code here)
~/.local/bin/yorh                  link to ~/Dev/yor-harness/bin/yorh

~/.config/opencode/                opencode's global config (written by yorh install)
  opencode.json                    models, agents (yor-plan, yor-planner), permission rules
  AGENTS.md                        Yor's identity, sent on every turn
  skills/yor-dev, yor-qa, yor-fix  copies of yor-skill at the pinned tag

~/.yor/                            Yor's own data (never inside a project)
  projects/<slug>/AGENTS.md        project manual (master); repo has .yor-agents.md → this
  projects/<slug>/project.yaml     yor-skill profile, made on the first /yor-dev run
  projects/<slug>/reports/         plans, summaries, QA reports, bugs
  projects/<slug>/state/           phase checkpoints
  vault/                           Obsidian vault (Phase 2)
  state/                           install manifest, chosen provider/models (don't edit)
  backups/<time>/                  every file yorh replaced
  guards/                          yor-skill's original guard files

~/Dev/<your project>/              your code; only .yor-agents.md (git-ignored) is added
```

## 3. Where you code what

There are **two repos**. Pick by what you want to change:

| You want to change… | Repo | Files |
|---|---|---|
| How Yor behaves in a story (phases, questions, plan format, QA checks) | **yor-skill** | `skills/yor-*/SKILL.md`, `reference/`, `templates/` |
| Install, init, doctor, models, permissions, MCP servers | **yor-harness** | `lib/*.sh`, `templates/opencode.fragment.json`, `versions.env` |
| Yor's identity / global rules | yor-harness | `templates/global-AGENTS.md` |
| The terminal dashboard | yor-harness | `ui/src/` |

### Working on the skills (yor-skill)
```bash
git clone https://github.com/dizzpy/yor-skill ~/Dev/yor-skill
yorh install --skill-dir ~/Dev/yor-skill --link   # opencode now uses your clone directly
# edit ~/Dev/yor-skill/skills/yor-dev/SKILL.md → restart opencode → try it on a practice repo
# release: tag v0.2.0 in yor-skill, then set YOR_SKILL_REF=v0.2.0 in yor-harness/versions.env
```

### Working on the harness (this repo)
Edits take effect at once (`~/.local/bin/yorh` points here). After changing `templates/` or `versions.env`, run `yorh install` to re-merge; it shows a diff first. Test risky changes in a scratch home:
```bash
HOME=/tmp/yt yorh install --yes --skill-dir ~/Dev/yor-skill
```
Dashboard (`ui/`): React + Ink in TypeScript. Screens in `ui/src/screens/`, shared list/viewer in `ui/src/components.tsx`, reading Yor's state in `ui/src/lib/`. It never changes files itself: it runs `yorh` commands. Build: `cd ui && npm install && npm run typecheck && npm run build`, then commit `ui/dist/yorh-ui.mjs`.

Rules: bash 3.2 compatible (macOS default), `jq` for JSON, never overwrite without diff + backup.

## 4. Daily use

```bash
cd ~/Dev/<project>
yorh init                      # once per project (or after a re-clone)
opencode
#  Tab → yor-plan   /yor-dev 2.5 --plan-only     reads, asks, branches, writes the plan
#  approve, Tab → build   /yor-dev 2.5           builds and tests, gives you commit commands
#  /yor-qa 2.5  ·  /yor-fix BUG-2.5-001
```
Switch models any time: `yorh install --provider free|openrouter|deepseek` (`--plan-model`, `--build-model` to pick others). Check everything: `yorh doctor`.

Tip: keep a small practice repo with a couple of stories (one with a planted bug) to try changes on before using real projects.

## 5. Phase 2: memory (Obsidian + Basic Memory)

Goal: the skills write decisions, lessons and short session notes into `~/.yor/vault`, and you read and edit them in Obsidian.

1. **You:** `brew install --cask obsidian`, open folder `~/.yor/vault` as a vault.
2. **yor-harness** (`lib/install.sh`, `templates/opencode.fragment.json`):
   - install Basic Memory with `uv tool install basic-memory`, register `~/.yor/vault` as its project;
   - add its MCP server under `mcp.servers` in the fragment (the merge already handles `mcp.servers` and uninstall removes it);
   - seed `templates/vault/` (`_global/preferences.md`, `projects/_template/decisions.md`, `lessons.md`, `sessions/`);
   - `doctor`: check the MCP server starts.
   (Check Basic Memory's current CLI and MCP command in its docs before writing this.)
3. **yor-skill v0.2** (`skills/*/SKILL.md`, Memory phase): write `projects/<slug>/decisions.md`, `lessons.md`, `sessions/YYYY-MM-DD-story-<id>.md` through Basic Memory; plain markdown files when it's down. Read relevant notes in the Read phase. Same release: the Plan phase calls the `yor-planner` subagent.
4. Bump `YOR_SKILL_REF` to `v0.2.0`, `yorh install`, test on a practice repo: a note appears in Obsidian.

## 6. Phase 3: code map (Graphify)

1. **yor-harness:** `uv tool install graphifyy` (two y's) in install; `graphify-mcp` in `mcp.servers`; `yorh init` builds the first graph into `~/.yor/projects/<slug>/graph/`, **code only** (no docs/PDF pass, which costs tokens).
2. **yor-skill:** Setup phase runs `graphify --update`; Read/Verify use `query_graph` / `affected` for impact and regression scope.
3. Measure 2–3 practice tasks with and without it; keep it only if it saves turns.

## 7. Commands

```
yorh install [--provider free|openrouter|deepseek] [--plan-model m] [--build-model m] [--yes]
yorh init [--slug name] [--regenerate]
yorh doctor [--offline]
yor                         the dashboard (same as yorh, yorh ui)
yorh update | uninstall | version
```
