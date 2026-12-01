# Yor: project context and roadmap

_Reference notes from the planning session on 1 Dec 2026. Read this before continuing work on yor-skill or yor-harness._

---

## 1. What Yor is

A personal, low-cost AI development system for daily work (office projects first, solo projects later). It replaces "tell the agent to build feature X and hope" with a real development cycle:

> read the story → ask questions → plan → **human approves** → build → test with evidence → hand over → remember

**Goals**
- Cheaper than a Claude Code subscription (pay per use with DeepSeek)
- Same or better workflow quality, using existing tools; no harness written from scratch
- Works across 3–4 projects at once without mixing them
- The human stays in control: approval stops, and git is always run by the human
- Built as **separate components** that are each useful on their own

**Two layers**
| Layer | What | Status |
|---|---|---|
| **yor-skill** | The skills + rules (dev, QA, fix). Works alone in any SKILL.md agent | ✅ v0.1.0 published |
| **yor-harness** | The full setup around it: engine, cost gate, memory, code graph, plugins | ⏳ planned, after the pilot |

---

## 2. Decisions made

| Topic | Decision |
|---|---|
| Name | **Yor** (character pick). Skill repo: `yor-skill`. Skills prefixed `yor-` |
| OS | macOS |
| Model | **DeepSeek V4.1 Flash only** for now (cheap, 1M context, sees images, Anthropic- and OpenAI-compatible API). GLM-5.3 was considered as a second-opinion QA model; parked |
| Harness / engine | **OpenCode** (open source, any model, reads `~/.claude/skills`, plan/build agents, sub-agents, MCP, permissions). Claude Code + DeepSeek's Anthropic endpoint is the fallback |
| Telegram | Not now; a plugin later |
| Figma, Playwright browser, other MCP servers | Optional plugins, installed later |
| Agents | Keep it small: one lead agent; sub-agents only for parallel reading and splitting larger builds |
| Git | Yor may fetch, branch and switch. **Never** commit, push, merge, rebase, reset or stash. It gives ready-to-paste commands |
| Base branch | Default `development`, override with `--from <branch>`; ask when unsure |
| Project folder | **No Yor files inside projects.** Everything lives in `~/.yor`. Only exception: `.yor-qa/` QA scratch, listed in `.git/info/exclude` |
| Code graph | Graphify, but its output stored outside the project |
| Memory | Obsidian vault, one folder per project plus `_global` |
| Safety | `rules.md` (soft) + permission guards in the agent config (hard) |
| Command name for the harness CLI | **Open.** `yor` is already taken on Homebrew (an infrastructure-tagging tool) |

---

## 3. yor-skill v0.1.0 (done)

**Repo:** https://github.com/dizzpy/yor-skill · tag `v0.1.0` · MIT · 10 commits

**Install**
```bash
curl -fsSL https://raw.githubusercontent.com/dizzpy/yor-skill/main/install.sh | bash
# OpenCode only:   ... | bash -s -- --target opencode
# Other agents:    npx skills add dizzpy/yor-skill -g
# Editing skills:  git clone … && ./install.sh --link
```

**Repo layout**
```
yor-skill/
├── README.md  CHANGELOG.md  LICENSE  .gitignore  install.sh
├── guards/
│   ├── claude-code.settings.json      deny git commit/push/…, rm -rf, sudo, DB reset; ask for installs/docker
│   └── opencode.permissions.json      same, as OpenCode bash permission patterns
└── skills/
    ├── yor-dev/
    │   ├── SKILL.md
    │   ├── reference/  rules.md, yor-setup.md, project.example.yaml, story-anatomy.md,
    │   │               srs-lookup.md, engineering-standards.md, verify-checks.md
    │   ├── templates/  plan.md, summary.md, qa-handoff.md, pr-description.md
    │   └── examples/   sample-plan-and-summary.md   (fictional "Acme Bookings")
    ├── yor-qa/
    │   ├── SKILL.md
    │   ├── reference/  test-runner-qa.md, security-probes.md
    │   ├── templates/  qa-report.md, bug.md, manual-test-guide.md
    │   └── examples/   sample-bugs.md
    └── yor-fix/
        ├── SKILL.md
        └── templates/  fix-plan.md, fix-summary.md
```
`yor-qa` and `yor-fix` read the rules and setup from `yor-dev`, so **all three are always installed together**.

### `/yor-dev <story>`: 9 phases
1. **Setup**: find the story files; check for uncommitted changes; fetch; create `feat/story-<id>-<slug>` from `origin/<base>`; ask if the branch exists or the base is unclear
2. **Read**: Dev story, QA story, SRS (relevant IDs only), docs, memory, design, existing code; gates: dependencies, design, scope, conflicts, **impact**, **migration risk**
3. **Plan ✋**: understanding, questions, files, before → after, coverage, risks, commit plan, size. **Hard stop for approval**
4. **Build**: data → domain → routes → UI → text → tests. Size M/L: the lead builds the foundation, then 2–3 builders in parallel, each owning its own files
5. **Verify**: lint, types, unit, story e2e, **regression (affected areas)**, dependency audit, secret scan, axe accessibility, query check, migration check, diff vs plan, **fresh reviewer**
6. **Ready for QA**: check drift behind the base (the human syncs), self-review the diff, update docs, write `qa-handoff.md` and `pr-description.md`
7. **Summary**: real results table, how to check it, docs and migration notes, checklist
8. **Handover**: small commits, one per concern, plus the push command. **The human runs them**
9. **Memory**: progress, decisions, lessons

Flags: `--from <branch>` · `--branch <name>` · `--plan-only` · `--quick` · `--skip-e2e`

### `/yor-qa <story | PR | branch>`: 8 phases
Find the build → read (including the dev's handoff note, impact, flaky list) → **test plan ✋** → run: static, unit, dev e2e, QA scripts, **regression**, **security probes** (IDOR, roles, signed out, double submit, validation, uploads, OTP/message rate limits, session expiry, XSS, data leaks, audit), axe, NFRs, visual → results (exit criteria only ticked when proven) → bug file → manual guide + verdict (including regression) → memory (flaky tests)

Flags: `--retest` · `--only TC-…` · `--full-regression` · `--no-visual`

### `/yor-fix <bug | story>`
Find the bug and branch → **reproduce first with a failing test** → **fix plan ✋** → smallest fix → verify (the bug test, the QA cases, regression, a security probe if relevant) → mark `Fixed (awaiting commit)` (only QA marks Verified) → one commit command per bug → memory

Flags: `--all-open` · `--severity critical,high` · `--plan-only`

### Rules (`skills/yor-dev/reference/rules.md`)
1. Git: read and branch only
2. No destructive actions (rm -rf, DB reset, editing merged migrations, sudo)
3. Never start or stop services; ask the human
4. Never print secrets; mask personal data
5. No new packages without asking
6. Build only the approved plan; a new question means stop and ask
7. Never claim an unseen pass; never weaken, skip or delete tests
8. Yor files go in `~/.yor` only (except `.yor-qa/`)
9. No flag overrides a rule or an approval stop
10. When unsure, ask

A project's `extra_rules` can **add** rules, never remove them.

### Where files live
```
~/.yor/
├── guards/                         copies of the guard configs
└── projects/<slug>/
    ├── project.yaml                project profile (paths, commands, logins, rules, integrations)
    ├── reports/story-<id>/         plan, summary, qa-handoff, pr-description, qa-report, bugs, fix plans
    ├── state/story-<id>.json       phase checkpoints
    └── memory/                     decisions, lessons, progress, flaky-tests
```
The profile is created by the first run, with the human: it inspects the repo, proposes values marked `# guessed`, and writes only after confirmation.

---

## 4. Next: the pilot (Step 0)

Do this before building any of the harness.

1. Install OpenCode; connect DeepSeek V4.1 Flash with an API key
2. Install yor-skill; merge the guards; check that `git commit` is refused
3. NTC project: `/yor-dev 2.5 --plan-only` → review the generated `project.yaml` and the plan
4. Full run: `/yor-dev 2.5` → `/yor-qa 2.5` → `/yor-fix …` → `/yor-qa 2.5 --retest`
5. Also test on OpenCode: does `/yor-dev` work as a command, or does it need "use the yor-dev skill…"?
6. Check the OpenCode guard patterns actually block commands in your version

### Problem log (fill this in during the pilot)
| # | Skill / phase | What happened | Expected | Severity | Fix idea |
|---|---|---|---|---|---|
| 1 | | | | | |

Also note: **cost per story** (from the DeepSeek dashboard), time per phase, and steps that felt slow or pointless.

Output of the pilot → **yor-skill v0.2** + the requirements for yor-harness.

---

## 5. yor-harness roadmap

### Architecture
```
You (terminal)
   │
   ▼
OpenCode + yor-skill ──► yor-gate (credit limit) ──► DeepSeek V4.1 Flash
   │
   ├──► ~/.yor            profiles, graph, reports, state
   ├──► ~/YorVault        memory (Obsidian)
   └──► your project      code only, no Yor files
```

### Pieces
| # | Piece | Does | Built on |
|---|---|---|---|
| 1 | **yor-harness core** | One install: OpenCode + DeepSeek config + yor-skill + guards merged automatically + `~/.yor` layout. Commands: `install`, `init` (per project), `doctor`, `update` | Shell script + OpenCode config |
| 2 | **yor-gate** | Cost limits per story, day and month; warns at 80%, pauses at 100% (raise or stop); the agent cannot change the limits; logs every call. Adds `/yor-usage` | LiteLLM proxy (has budgets) or a small custom proxy |
| 3 | **yor-memory** | Obsidian vault (`_global/` + `projects/<slug>/`), Excalidraw for diagrams. Adds `/yor-onboard` (first read of a project → memory) and `/yor-memory` | Obsidian + markdown |
| 4 | **yor-graph** | Graphify per project, stored in `~/.yor/projects/<slug>/graph/`, refreshed at the start of each skill (instead of a git hook in the repo); MCP tools `query_graph`, `affected` | Graphify + its MCP server |
| 5 | **Plugins** | `add figma`, `add playwright`, `add telegram`; each optional | MCP servers |

### Order
1. Pilot → yor-skill v0.2
2. yor-harness core
3. yor-gate (money safety net, before daily use)
4. yor-memory, then yor-graph
5. Plugins when needed

### `/yor-usage` (comes with yor-gate)
Spend today / month / per project / per story / per phase vs. the limits; cache hit rate; peak vs off-peak split; most expensive steps; saving tips. Flags: `--today`, `--month`, `--project`, `--story`, `--export csv`.

### Credit limit design
- Limits in config: per story, per day, per month (`limit set month 15`)
- 80% → warning; 100% → pause and ask the human
- The agent has no permission to edit the limits
- Backstop: keep only a small top-up balance on the DeepSeek account

---

## 6. Open decisions (answer after the pilot)

1. **Harness command name:** `yorh`, `yor-harness`, or `yorx` (`yor` is taken on Homebrew)
2. **Repo layout:** one `yor-harness` repo that pulls in yor-skill (recommended), or one repo per piece
3. **Gate:** LiteLLM (ready-made, a Python service) or a tiny custom proxy (recommended: LiteLLM first)
4. **Vault location:** `~/YorVault` or an existing Obsidian vault
5. **Second model for QA review** (GLM-5.3 / GLM-5.3-Flash) later, or DeepSeek only

---

## 7. Parked ideas

**Flags not chosen for yor-dev v1:** `--resume` (state is already saved, so easy to add), `--budget <$>` (needs yor-gate), `--no-split`, `--dry-run`

**QA flags not chosen:** `--browsers all`, `--report-only`

**Future skills:** `/yor-release` (release checklist across stories, cross-browser smoke tests, changelog), `/yor-hotfix`, `/yor-status`, `/yor-onboard`, `/yor-memory`

**Later setup:** Hermes Agent as an "office manager" layer (Telegram, scheduled jobs, several projects), delegating coding to OpenCode

**Design quality:** add a strong design skill (spacing scale, font pairs, colour rules, examples) plus a screenshot-and-critique step, so DeepSeek's UI output gets closer to Claude's

---

## 8. Useful facts (as of Dec 2026; check before relying on them)

**DeepSeek V4.1 Flash**
- API model name `deepseek-flash`; 1M context; up to 384K output; tool calling; vision
- Price (official, off-peak): $0.15 / 1M input, $0.60 / 1M output, $0.003 cached input; **peak hours cost double**
- V4-Pro was retired; its requests go to V4.1 Flash
- Anthropic-compatible endpoint: `https://api.deepseek.com/anthropic`

**Claude Code on DeepSeek** (fallback engine)
```bash
export ANTHROPIC_BASE_URL=https://api.deepseek.com/anthropic
export ANTHROPIC_AUTH_TOKEN=<DeepSeek API key>
export ANTHROPIC_MODEL=deepseek-flash[1m]
export ANTHROPIC_DEFAULT_OPUS_MODEL=deepseek-flash[1m]
export CLAUDE_CODE_SUBAGENT_MODEL=deepseek-flash
```
Docs: https://api-docs.deepseek.com/quick_start/agent_integrations/claude_code

**OpenCode**
- 75+ model providers, including DeepSeek
- Built-in Build and Plan agents (Tab to switch); sub-agents General, Explore and Scout; custom agents as markdown files
- Skills loaded from `.opencode/skills/`, `~/.config/opencode/skills/`, `~/.claude/skills/` and `~/.agents/skills/`
- Permissions per tool and per bash command pattern (allow / ask / deny)
- Telegram bridge exists: grinev/opencode-telegram-bot
- Docs: https://opencode.ai/docs/agents/ · https://opencode.ai/docs/skills/

**Graphify** (https://github.com/Graphify-Labs/graphify)
- Install: `uv tool install graphifyy` then `graphify install --platform opencode`
- Code parsed locally with tree-sitter (about 40 languages); docs and PDFs through a model pass
- Output: `graph.html`, `GRAPH_REPORT.md`, `graph.json`; `--wiki` for a markdown wiki
- MCP server `graphify-mcp`: `query_graph`, `shortest_path`, `affected`
- Updates: `--update` (changed files only); `graphify hook install` (Yor will refresh it itself instead)

**Hermes Agent** (Nous Research): always-on agent; Telegram, Discord and Slack; scheduled jobs; skills; sub-agents; any model. https://hermes-agent.nousresearch.com/docs

**OpenClaw** (formerly Clawdbot / Moltbot): Gateway + agent loop + file memory (`MEMORY.md`, `SOUL.md` …) + skills. Watch out: malicious skills have written into memory files before, so only install skills you've read.

**Skills CLI:** `npx skills add <owner>/<repo> -g` installs skills from a GitHub repo for many agents.

---

## 9. How agents work (short recap)

- **Model** = the brain (reads and writes text). **Harness** = the program that gives it tools (Read, Write, Edit, Bash, Grep, sub-agents, MCP).
- The loop: the model asks for a tool → the harness runs it → the result goes back → repeat until done.
- File edits are exact find-and-replace (`Edit`) or patches (`apply_patch`).
- Skills = folders with a `SKILL.md`, loaded when relevant; they tell the agent how to do one kind of task well.
- Claude's better-looking UIs come mostly from training plus design guidance; a design skill and a screenshot review loop close much of the gap for other models.
