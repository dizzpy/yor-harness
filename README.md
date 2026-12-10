# Yor

**A careful AI developer on top of [opencode](https://opencode.ai).** Yor reads the story, asks questions, plans, waits for your approval, builds, proves it with real test output, and hands you the git commands. It never commits or pushes for you.

```
 ██╗   ██╗ ██████╗ ██████╗
 ╚██╗ ██╔╝██╔═══██╗██╔══██╗
  ╚████╔╝ ██║   ██║██████╔╝     plan · build · prove
   ╚██╔╝  ██║   ██║██╔══██╗
    ██║   ╚██████╔╝██║  ██║
    ╚═╝    ╚═════╝ ╚═╝  ╚═╝
```

Yor is configuration and skills, not a new agent: no fork and no agent code of its own. It brings:

- **A story workflow**: `/yor-dev`, `/yor-qa`, `/yor-fix` from [yor-skill](https://github.com/dizzpy/yor-skill).
- **Two models**: a stronger one to plan (`yor-plan` agent) and a cheaper one to build (`build` agent). Free models for testing, OpenRouter or DeepSeek for real work.
- **Guard rails**: no commits, pushes, `rm -rf`, `sudo` or `.env` reads, enforced by opencode's permission rules.
- **A terminal dashboard**: type `yor`.

macOS only for now.

## Install

On a new Mac, one line:

```bash
curl -fsSL https://raw.githubusercontent.com/dizzpy/yor-harness/main/install.sh | bash
```

It installs Homebrew if needed, then Yor, node, jq, and opencode (if you don't have it yet). If you already use Homebrew:

```bash
brew install dizzpy/tap/yorh
```

Then type:

```bash
yor
```

The first run opens the **setup wizard**:

```
✓ Models ── ✓ Install ── ● Sign in ── ○ Check ── ○ Ready
```

1. Pick models: **Free** (start here, no key), **OpenRouter** or **DeepSeek**.
2. Install: skills, Yor's identity and rules, with live progress.
3. Sign in: opens opencode's own sign-in. Your key is stored by opencode, not by Yor.
4. Check: a health check with one tiny test call per model.

Run it again any time with `yor setup`.

**Update:** `brew upgrade yorh`, then `yor` (it reapplies your settings).
**Uninstall:** `yor uninstall` (removes only what Yor added, keeps `~/.yor`), then `brew uninstall yorh`.

## Use it

```bash
cd ~/work/my-project
yor            # dashboard → "Set up this repo" (first time) → "Start opencode here"
```

In opencode:

1. Press **Tab** to the `yor-plan` agent and run `/yor-dev 2.5 --plan-only`. Yor reads the story, asks questions, creates the branch and writes a plan. It can't edit project files here.
2. Approve the plan, press **Tab** to `build`, and run `/yor-dev 2.5`. Yor builds, runs the checks and gives you commit commands.
3. `/yor-qa 2.5` tests the story and writes a bug file. `/yor-fix BUG-2.5-001` writes a failing test first, then fixes the bug.

> Planning runs in its own agent because one opencode run stays on one model. A later yor-skill release will call the `yor-planner` subagent (already set up) from the Plan phase, so one run will be enough.

## The dashboard

Type `yor` in any terminal.

| Screen | What it shows |
|---|---|
| 1 Home | Logo, quick actions (start opencode here, set up this repo, health, models, projects), this folder and branch, your projects, tips |
| 2 Status | The health check as a checklist. `r` rechecks, `t` rechecks with test calls |
| 3 Models | The current models. Switch provider, or pick any model opencode knows (type to filter) |
| 4 Projects | Every Yor project. Enter opens its manual, profile and reports |
| 5 Help | Daily flow, keys, where things live |

Keys: `1-5` or `tab` switch screens, `h` home, `↑↓` move, `enter` open, `esc` back, `q` quit.

## Models

| Provider | Plan (`yor-plan`) | Build (`build`) | Sign in |
|---|---|---|---|
| `free` | `opencode/nemotron-3.5-super-vl-free` | `opencode/nemotron-3.5-lightning-free` | OpenCode account |
| `openrouter` | `openrouter/deepseek/deepseek-v4-pro` | `openrouter/deepseek/deepseek-v4.1-flash` | OpenRouter key |
| `deepseek` | `deepseek/deepseek-v4-pro` | `deepseek/deepseek-flash` | DeepSeek key |

Switch on the dashboard's Models screen, or:

```bash
yor install --provider deepseek
yor install --plan-model opencode/iceman-free --build-model opencode/flint-v1.1-free   # any model: opencode models
```

Free models are weaker and may log prompts: use them to try the workflow, not on private code.

## Where things live

| What | Where |
|---|---|
| opencode settings, Yor's identity, skills | `~/.config/opencode/` (`opencode.json`, `AGENTS.md`, `skills/`) |
| Per-project manual, profile, plans, reports | `~/.yor/projects/<project>/` |
| Memory notes (coming) | `~/.yor/vault/` |
| Backups of every file Yor replaced | `~/.yor/backups/` |
| Inside your repo | only `.yor-agents.md`, a link to the manual, hidden from git via `.git/info/exclude` |

## What `yor install` changes, and how it stays safe

- It adds models, the `yor-plan` and `yor-planner` agents, `instructions: [".yor-agents.md"]` and Yor's permission rules to `opencode.json`, and writes Yor's identity to `AGENTS.md`.
- Every change is shown as a diff and confirmed first, and the old file is backed up. The wizard and `--yes` skip the question, but the backup is still made.
- Everything added is recorded in `~/.yor/state/install-manifest.json`. `yor uninstall` removes exactly that and restores your earlier model and `AGENTS.md`.
- Your own models, agents, MCP servers and rules are kept. Reruns don't duplicate anything.
- opencode applies the **last matching rule**, so Yor's rules go at the end. `install` and `doctor` ask opencode for its effective rules and report any deny that a later rule overrides.
- An `opencode.jsonc` file, or one with comments, is never rewritten: Yor stops and tells you what to add by hand.

**Permissions are best effort, not a sandbox.** They match patterns against tool calls and commands. They catch the common mistakes, but a confused model can get around a pattern, for example with a script. Review diffs, keep backups, and keep only a small balance on paid API accounts.

## Commands

```
yor                         the dashboard (same as yorh, yorh ui); first run: setup wizard
yor setup                   the setup wizard again
yor install [--provider free|openrouter|deepseek] [--plan-model m] [--build-model m] [--yes]
yor init [--slug name] [--regenerate]      set up the current repo
yor doctor [--offline]      health check
yor update                  update (brew upgrade, or git pull for a clone) and reapply
yor uninstall [--yes]       remove what Yor added (keeps ~/.yor)
yor version
```

`yor` and `yorh` are the same command. If the unrelated Homebrew tool `yor` is installed, use `yorh`.

## Develop

```bash
git clone https://github.com/dizzpy/yor-harness ~/Dev/yor-harness
~/Dev/yor-harness/install.sh          # links this clone as yor/yorh; edits take effect at once
```

| Change | Where |
|---|---|
| Install, init, doctor, permissions, models | `lib/*.sh`, `templates/opencode.fragment.json`, `versions.env` |
| Yor's identity and global rules | `templates/global-AGENTS.md` |
| Dashboard and setup wizard | `ui/src/` (TypeScript, [Ink](https://github.com/vadimdemedes/ink)) |
| How Yor works on a story | the [yor-skill](https://github.com/dizzpy/yor-skill) repo |

- **Shell scripts:** must run on macOS's bash 3.2 and use `jq` for JSON.
- **Dashboard:** `cd ui && npm install && npm run typecheck && npm run build`, then commit `ui/dist/yorh-ui.mjs`. The built file is committed so users need only Node, not npm.
- **Risky changes:** try them in a scratch home, e.g. `HOME=/tmp/yt yor install --yes`.

More: [docs/GUIDE.md](docs/GUIDE.md) (full guide) · [docs/eval-tasks.md](docs/eval-tasks.md) (checks to rerun after changes).

### Release

1. Set `YORH_VERSION` in `versions.env`, build the dashboard, then commit.
2. `git tag v0.1.0 && git push origin main v0.1.0`
3. `scripts/release.sh v0.1.0 ~/Dev/homebrew-tap` writes `Formula/yorh.rb` with the download URL and checksum. Commit and push the tap repo `dizzpy/homebrew-tap`.

## Roadmap

- **Memory:** Basic Memory on an Obsidian vault in `~/.yor/vault`, for decisions, lessons and session notes.
- **Code map:** Graphify, code only, stored in `~/.yor`.
- **More skills:** quick fix, review, refactor, docs, cost report.

## License

MIT
