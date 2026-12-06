# context-engineering-kit

> **Automated context preservation for Claude Code, Cursor, Grok, Codex, OpenCode, Antigravity, and Warp — across sessions, devices, and subscriptions.**

Hooks, skills, and scripts that keep your context alive through compaction, device switches, and subscription changes. **One logic core** under `.claude/hooks/`; thin adapters for each runtime.

Works in **Claude Cowork**, **Claude Code Desktop**, **Claude Code CLI**, **Cursor IDE**, **Grok Build**, **Codex**, **OpenCode**, **Antigravity**, and **Warp**.

🌐 **[Landing page & full docs →](https://musicofthings.github.io/context-engineering-kit/)**  
📦 **[Download plugin zip (v4.1.0) →](https://github.com/musicofthings/context-engineering-kit/releases/latest)** — for Cowork or Desktop Plugin upload  
📐 **[Runtime capability matrix →](docs/runtime-capability-matrix.md)**  
📝 **[Release notes (v4.1.0) →](docs/RELEASE_NOTES_4.1.0.md)** — runtime claims now re-checked against the docs they cite · [v4.0.1](docs/RELEASE_NOTES_4.0.1.md) · [v4.0.0](docs/RELEASE_NOTES_4.0.0.md) · [v3.6.0](docs/RELEASE_NOTES_3.6.0.md) · [v3.5.0](docs/RELEASE_NOTES_3.5.0.md) · [v3.4.0](docs/RELEASE_NOTES_3.4.0.md) · [v3.3.0](docs/RELEASE_NOTES_3.3.0.md) · [v3.2.0](docs/RELEASE_NOTES_3.2.0.md) · [v3.1.2](docs/RELEASE_NOTES_3.1.2.md) · [v3.1.1](docs/RELEASE_NOTES_3.1.1.md) · [v3.1.0](docs/RELEASE_NOTES_3.1.0.md) · [v3.0.1](docs/RELEASE_NOTES_3.0.1.md) · [v3.0.0](docs/RELEASE_NOTES_3.0.0.md)

---

## What's new in v4.1.0

**The kit now re-reads the vendor pages its capability claims cite.** v4.0.1
found a month-old error in those claims by hand; every automated check in the
repo had been green throughout, because all of them were internally consistent
by construction and none ever looked outside it.
`python scripts/check_runtime_doc_drift.py` fetches all six runtime hook docs,
extracts the events each one documents, and compares that set against
`config/runtime_events.json` — reporting both events the registry invented and
events a vendor shipped that nobody has looked at. The five missing runtime docs
joined the weekly refresh pipeline, reading their URLs from the registry so each
one keeps a single home. A false claim fails CI; a vendor moving ahead of us is
loud but not red, because a job that reddens for that is a job that gets muted.
Offline fixtures, including a replay of the v4.0.1 Antigravity case, are suite 9
of `eval_all_runtimes.sh`.
See [`docs/RELEASE_NOTES_4.1.0.md`](docs/RELEASE_NOTES_4.1.0.md).

## What's new in v3.4.0

Phase 4 of the [v4.0 plan](docs/PLAN_v4_universal_runtime.md): **`cek-mcp`, the
universal floor** (**Option H** below). A stdlib-only stdio MCP server exposing
the kit's state to any agent that speaks the protocol — Warp, Cline, Continue,
Goose, Zed, and Antigravity CLI, where it is the *only* way to write a handover
at all. Weaker than hooks by construction: the model must choose to call a tool,
so there is no guaranteed save at 85%. Verified against the official
`@modelcontextprotocol/inspector`.
See [`docs/RELEASE_NOTES_3.4.0.md`](docs/RELEASE_NOTES_3.4.0.md) and
[`docs/mcp-setup.md`](docs/mcp-setup.md).

## What's new in v3.3.0

Phase 2 of the [v4.0 plan](docs/PLAN_v4_universal_runtime.md): **opencode
support** (**Option G** below). Its plugin API is JavaScript/TypeScript rather
than a JSON hook file, so `.opencode/plugins/cek.ts` translates each event into
the Claude-shaped JSON the shared core already reads — there is still one logic
core. opencode is the only runtime where the kit can write the live handover
into the **compaction prompt itself**, rather than writing it beside the
conversation and hoping the summariser keeps it.
See [`docs/RELEASE_NOTES_3.3.0.md`](docs/RELEASE_NOTES_3.3.0.md).

## What's new in v3.2.0

Phase 1 of the [v4.0 plan](docs/PLAN_v4_universal_runtime.md). The per-runtime
event table existed in three hand-synced copies and only one of them validated
anything — and Cursor was absent from that one. There is now a single registry,
[`config/runtime_events.json`](config/runtime_events.json), carrying a `source`
URL and `verified` date per runtime. The generator, `cek_runtime_supports()` and
the capability matrix all read it, and `.cursor/hooks.json` is generated rather
than hand-written. Codex and Grok configs came out byte-identical.
See [`docs/RELEASE_NOTES_3.2.0.md`](docs/RELEASE_NOTES_3.2.0.md).

## What's new in v3.1.2

Re-verified Codex and Grok against their current docs. Neither event set has
drifted — but Grok also reads `.cursor/hooks.json`, "including Cursor's
camelCase event names", which this repo claimed it did not. Every Grok session
was running the kit twice. Fixed, with evals. Also documents Antigravity CLI
compatibility and its limits (**Option I** below), and Codex's hook-output
spilling. See [`docs/RELEASE_NOTES_3.1.2.md`](docs/RELEASE_NOTES_3.1.2.md).

## What's new in v3.1.1

Phase 0 of the [v4.0 plan](docs/PLAN_v4_universal_runtime.md) — core fixes, no
new runtimes. `session_handover.md` stopped growing by ~10 lines of duplicated
scaffold on every regeneration; the handover lock moved out of the repo root,
where it had been leaving a permanent untracked file in every project; four
writers that bypassed the containment guard now go through it; `StopFailure`
reads the field the payload actually carries. See
[`docs/RELEASE_NOTES_3.1.1.md`](docs/RELEASE_NOTES_3.1.1.md).

## What's new in v3.1.0

Every gap the v3.0.0 notes listed as known is now closed.

- **Grok verified** against `docs.x.ai/build/features/hooks`. Its event set was
  right; two inferences were not. The payload is **camelCase**, so the shared
  core read empty on every field and `guard-dangerous.sh` never saw the command
  it inspects — the adapter now normalises it. `PreToolUse` is Grok's only
  blocking event, and the `|| true` that swallowed its exit 2 is gone.
- `SessionEnd` no longer commits on `/clear` and `/resume`. State is still saved
  on both.
- `AGENTS.md` is runtime-neutral, and `init-cek` never overwrites one that has
  real content.
- CI packages the plugin and drives it from an unrelated project — 20 new checks.
- Codex `Interrupt` wired.

## What's new in v3.0.1

Patch. Kit state could still be written outside a project — `$HOME`, or Claude
Code's own `~/.claude/` config directory — because the containment guard was
only consulted by `state_write()` while seven other writers went straight to
disk, and the Python half of the kit had no guard at all. Both halves now share
one check. See [`docs/RELEASE_NOTES_3.0.1.md`](docs/RELEASE_NOTES_3.0.1.md).

## What's new in v3.0.0

**Breaking:** `hooks/hooks.json` is the single hook source. The repo's
`.claude/settings.json` no longer declares hooks, so opening this repo directly
(rather than installing the plugin) no longer double-fires every event.

- `WorktreeCreate` unwired — configuring it *replaces* `git worktree` and the
  handler must print the new worktree path, so a logging handler broke
  `claude --worktree` for every plugin install
- Codex: `.codex-plugin/plugin.json` added; the adapter propagates blocking
  exit `2`; the three events Codex does not implement are gone; `SessionEnd`
  respects the 3-second cap
- `AGENTS.md` is tracked under that exact name, so Codex finds it on Linux
- SessionEnd work detaches instead of being killed by the 1.5-second budget
- Skill frontmatter uses `when_to_use` / `argument-hint` (the old keys were
  silently dropped); model IDs moved to `claude-opus-5`
- Cursor: session context is injected via `additional_context`, the real
  context percentage comes from `preCompact`, and `beforeReadFile` now enforces
  the `.env` rule

Full detail, upgrade steps and known gaps:
[`docs/RELEASE_NOTES_3.0.0.md`](docs/RELEASE_NOTES_3.0.0.md). The review behind
this release is [`docs/sota-compatibility-review-2026-09.md`](docs/sota-compatibility-review-2026-09.md).

## What's new in v2.7.0

- **Real auto-save at usage thresholds (Phase A).** At 85% / 92%, the kit **writes** `session_handover.md` (and optionally `session_sync --save`) — it no longer only injects “please run /handover” for the model to obey.
- **Subagent-safe lifecycle (Phase B).** Mid-flight subagents are tracked with ids + grace window; SessionStart preserves active counts and snapshots state before a usage-window reset instead of zeroing children mid-flight.
- **Multi-runtime adapters (Phase C).** Shared `scripts/cek_runtime.sh`; portable `.codex/hooks.json` + `.grok/hooks/cek-hooks.json` (no machine-absolute paths); Cursor `_common.sh` uses the same bootstrap. Grok wires `PermissionDenied`; Claude settings use `${CLAUDE_PROJECT_DIR:-.}`.
- **Real usage signal preference.** `usage-tracker` mirrors rate-limit / forecast metrics into `state.json`; `usage-sentinel` prefers fresh `usage-forecast.json` (`rl_5h_pct`) over wall-clock session age.
- **CI quality gate.** `.github/workflows/cek-quality.yml` runs syntax checks, `generate_runtime_hooks.py --check`, `check_sync`, and Phase A/B/C evals on push/PR.
- **Evals.** `scripts/eval_usage_lifecycle.sh` (29 scenarios) and `scripts/eval_phase_c.sh` (28 checks).

## What's new in v2.6.0

- Five new hook events (`StopFailure`, `InstructionsLoaded`, `FileChanged`, session-title on `SessionStart`).
- Prompt caching strategy documented for CLAUDE.md stable prefix.
- PermissionRequest schema, sentinel WARN path, statusLine path, and Actions pin fixes.
- Default models: Sonnet 5 / Opus 4.8.

Release notes: [`docs/RELEASE_NOTES_2.7.0.md`](docs/RELEASE_NOTES_2.7.0.md).

## What's new in v2.5.0

- Cursor IDE adapters, unified `resolve_state_dir.sh`, worktree `state.scope`, lock-guarded writes, Agent SDK resume capture, `hook_once` de-dupe, usage clock fix, hooks flowchart docs.

---

## What problem does it solve?

| Problem | This kit's solution |
|---------|-------------------|
| Context window fills up, Claude forgets everything | `PreCompact` hook saves full state before compaction |
| Can't resume where you left off after `/compact` | `PostCompact` hook re-injects critical context automatically |
| Switching devices loses task state | `session_sync.sh` commits state to git — pull and resume anywhere |
| Switching Pro → Max → API loses continuity | Same git repo, same `session_handover.md`, same state |
| No visibility into token/cost burn rate | `/token-status` and `/usage-forecast` with live window metrics |
| Tedious manual model switching | `/model-switch auto` analyses your task and picks Haiku/Sonnet/Opus |
| Context rot from undifferentiated compaction | `/compact-smart` preserves code, decisions, and task state at higher fidelity |
| Hard to hand work off to a fresh session | `/handover` generates a structured `session_handover.md` in one command |
| Dangerous commands allowed silently | `guard-dangerous.sh` blocks `rm -rf /`, `rm -rf .`, quoted `$HOME`, and production config writes |
| New repos need manual context-kit setup | `auto_activate_new_repos` bootstraps any new git project automatically |
| Worktrees fragment/clobber session state | All hooks resolve state through one helper; `state.scope` controls branch vs. worktree behaviour, writes are lock-guarded |
| Can't find the exact session to `--resume` | SessionStart records the SDK `session_id` + transcript path; handover prints the exact resume command and the cwd caveat |
| Using Cursor instead of Claude Code | `.cursor/hooks.json` adapters exec the same kit scripts — state tracking, dangerous-command guard, compaction snapshots all work |
| Usage window resets mid-subagent | Phase B preserves running counts (grace); auto-saves handover before reset |
| Model ignores “run /handover” injects | Phase A **executes** handover at 85%/92% — not model-dependent |
| Using Grok or Codex | Portable `.grok/` / `.codex/` adapters dispatch into the same `.claude/hooks` core |

---

## Installation & Capability Tiers

The kit categorises agent runtimes into three distinct capability tiers based on vendor runtime architecture:

1. **Tier 1 — Automatic (Full Hooks):** Lifecycle hooks fire automatically on session start/end, tool execution, and context compaction (Claude Code, Cursor, Codex, Grok Build, opencode). Handover and state preservation require zero agent initiative.
2. **Tier 2 — Hybrid (Hooks + MCP):** Hooks protect commands and track invocations, but vendor lacks compaction events (Antigravity CLI/IDE). Compaction saves are supplemented on-demand via `cek-mcp`.
3. **Tier 3 — On-Request / Read-Only (Rules + MCP / Skills):** Runtime lacks lifecycle hooks entirely (Warp, Cline, Continue, Goose, Zed, or Claude Cowork). Agents follow project rules (`WARP.md` / `AGENTS.md`) and call `cek-mcp` tools or slash skills on request.

| Runtime | Tier | How to Install | Skills / Commands | Lifecycle Hooks | Best For |
|---------|:----:|----------------|-------------------|-----------------|----------|
| **Claude Cowork** | Tier 3 | Upload zip ([Option A](#option-a--download-the-plugin-zip-cowork-or-desktop)) | `/context-engineering-kit:*` | Skills only (no shell) | Chat context |
| **Claude Code Desktop** | Tier 1 | Upload zip ([Option A](#option-a--download-the-plugin-zip-cowork-or-desktop)) | `/context-engineering-kit:*` and `/<skill>` | ✅ 30 of 34 events | Always-on desktop |
| **Claude Code CLI** | Tier 1 | Clone + `setup.sh` ([Option B](#option-b--claude-code-cli-installed-plugin-full-hooks)) | `/context-engineering-kit:handover` and `/handover` | ✅ 30 of 34 events | Terminal workflows |
| **Cursor IDE** | Tier 1 | Open repo (`.cursor/`) ([Option D](#option-d--cursor-ide-project-hooks)) | Chat / scripts | ✅ 12 of 21 events | Cursor agents |
| **Grok Build** | Tier 1 | Clone; `/hooks-trust` ([Option E](#option-e--grok-build)) | Skills if mirrored | ✅ 14 of 14 events | Grok TUI |
| **Codex** | Tier 1 | Open repo (`.codex/`) ([Option F](#option-f--codex)) | `$handover` / `/skills` | ✅ 12 of 14 events | Codex CLI |
| **opencode** | Tier 1 | Clone repo (`.opencode/`) ([Option G](#option-g--opencode)) | Injected in compaction | ✅ 5 of 20 events | Open-source terminal |
| **Antigravity CLI / IDE** | Tier 2 | `generate_runtime_hooks.py` ([Option I](#option-i--antigravity-cli--ide-agy)) | MCP tools / prose | ⚠️ 5 of 6 events | Google Antigravity |
| **Warp & MCP Clients** | Tier 3 | `cek_mcp.py` + rules ([Option H](#option-h--any-mcp-client-warp-cline-continue-goose-zed-)) | `cek-mcp:*` tools | ❌ None (Rules + MCP) | Warp terminal & IDEs |

Full event support table: [`docs/runtime-capability-matrix.md`](docs/runtime-capability-matrix.md).

> **Reading the Lifecycle Hooks column.** `N of M` means the kit binds N of the
> M lifecycle events that runtime documents — not that the runtime has N. The
> unbound ones are listed, with reasons, under *Deliberately unused* in the
> capability matrix. `bash scripts/check_sync.sh` asserts every N against
> the shipped hook configs, so these cannot drift silently. Since v4.1.0
> `python scripts/check_runtime_doc_drift.py` additionally re-reads each
> runtime's own doc and asserts M against it, so neither N nor M rests on a
> claim nobody has re-checked.

> **Cowork vs. Claude Code:** the same zip works for both Cowork and Claude Code Desktop because the plugin format is identical. The difference is what runs — Cowork executes the **skills** (`/handover`, `/token-status`, etc.) but doesn't run the **hooks** (which need a shell environment). Claude Code runs both.

---

## Option A — Download the plugin zip (Cowork or Desktop)

The easiest path. One zip works in both **Claude Cowork** and **Claude Code Desktop**.

### Step 1 — Get the zip

**Either** download the prebuilt zip from the [latest GitHub release](https://github.com/musicofthings/context-engineering-kit/releases/latest):

```
context-engineering-kit-4.0.0.zip
```

**Or** build it from source (requires Python 3):

```bash
git clone https://github.com/musicofthings/context-engineering-kit.git
cd context-engineering-kit
python scripts/package_plugin.py
# → writes context-engineering-kit-4.0.0.zip in the project root
```

The packaging script reads the version from `.claude-plugin/plugin.json` and excludes git history, runtime session state, audit logs, and caches automatically. Per-runtime bundles can also be emitted via `python scripts/package_plugin.py --runtime all`.

### Step 2a — Upload to Claude Cowork

1. Open Cowork → **Settings** → **Plugins** (or **Skills** → **Add plugin**)
2. Click **Upload plugin** → select `context-engineering-kit-4.0.0.zip`
3. Confirm install — the eight skills appear as `/context-engineering-kit:*` commands
4. Type `/context-engineering-kit:handover` in any conversation to use it

> Cowork installs only enable the **skills** layer (the slash commands). Hooks, auto-save, usage sentinel, and git-sync are no-ops in Cowork because there's no shell environment. For the full hook-driven experience, use Claude Code (Option B or C below).

### Step 2b — Upload to Claude Code Desktop

1. Open **Claude Code Desktop** → click **Customize** (bottom-left gear) → **Upload Plugin**
2. Select `context-engineering-kit-4.0.0.zip` and restart Claude Code
3. Verify in any project:
   ```
   /context-engineering-kit:context-health
   ```

### Prerequisites for Desktop (not needed for Cowork)

- Claude Code desktop app (latest)
- `jq`, `bash`, `git` on PATH
- `python3` or `python` (v3.x) — the kit auto-detects the right command
- `feedparser` for morning brief: `pip install feedparser` (optional)

### Skills in Cowork / Desktop mode

All skills are namespaced with the plugin name:

```
/context-engineering-kit:context-health     ← run this first after install
/context-engineering-kit:handover
/context-engineering-kit:token-status
/context-engineering-kit:compact-smart
/context-engineering-kit:model-switch
/context-engineering-kit:session-sync
/context-engineering-kit:usage-forecast
/context-engineering-kit:morning-brief
```

### Auto-activation on new repos

By default the plugin bootstraps `session_handover.md` and `state.json` in any new git project on first open. To configure:

```json
// config/plugin_settings.json
{
  "auto_activate_new_repos": true,
  "features": {
    "session_tracking":  true,
    "usage_sentinel":    true,
    "auto_execute_handover": true,
    "morning_brief":     false,
    "tool_failure_log":  true,
    "subagent_tracking": true
  },
  "skip_repos": ["/path/to/repo-to-skip"],
  "state": { "scope": "auto" }
}
```

Set `auto_activate_new_repos: false` to disable entirely, or add individual project paths to `skip_repos`. See [Branch & worktree state scope](#branch--worktree-state-scope) for `state.scope`. At 85%/92% usage, `auto_execute_handover` writes `session_handover.md` automatically (see `config/usage_budget.json` → `auto_save`).

### Configure subscription type

Edit `config/usage_budget.json` inside the plugin directory, or set an environment variable in Claude Code's settings:

```json
{
  "env": {
    "CEK_SUBSCRIPTION_TIER": "max"
  }
}
```

Valid tiers: `pro` | `max` | `api` | `team`

---

## Option B — Claude Code CLI (installed plugin, full hooks)

Use this if you run `claude` from the terminal. Install the repository as a Claude
Code plugin so its single `hooks/hooks.json` manifest is loaded; this avoids the
duplicate hook registration that occurs when the same hooks are copied into
`.claude/settings.json`.

### Prerequisites

- Claude Code CLI: `npm install -g @anthropic-ai/claude-code`
- `bash`, `git`, `jq` (`brew install jq` / `apt install jq`)
- `python3` or `python` (v3.x) — auto-detected
- `feedparser` for morning brief: `pip install feedparser`

### Install steps

```bash
# 1. Clone (or fork if you want to customise)
git clone https://github.com/musicofthings/context-engineering-kit.git my-project
cd my-project

# 2. Install the plugin, then run its local setup
claude plugin install .
bash setup.sh          # Mac / Linux
bash.exe setup.sh      # Windows Git Bash (no-admin)
```

`setup.sh` will:
- Check all dependencies
- Make hook scripts executable
- Initialise `state.json` with your machine's hostname
- Set `subscription_type` in `config/usage_budget.json`
- Confirm the plugin hook manifest is installed

```bash
# 3. Set subscription type in config/usage_budget.json
#    or export the env var:
export CEK_SUBSCRIPTION_TIER=max   # pro | max | api | team

# 4. Launch
claude          # Mac / Linux
claude.cmd      # Windows no-admin

# 5. Verify
/context-health
```

### Skills in CLI mode

Plugin skills are namespaced:

```
/context-engineering-kit:context-health      ← run this first to verify the install
/context-engineering-kit:handover
/context-engineering-kit:token-status
/context-engineering-kit:compact-smart
/context-engineering-kit:model-switch
/context-engineering-kit:session-sync
/context-engineering-kit:usage-forecast
/context-engineering-kit:morning-brief
```

---

## Option D — Cursor IDE (project hooks)

Use this if you work in **Cursor** rather than Claude Code. The kit ships a
`.cursor/hooks.json` manifest and thin adapter scripts that translate Cursor's
hook events and stdin JSON into the shape the kit's existing `.claude/hooks/*.sh`
scripts expect — so you get the same `state.json`, `session_handover.md`, git
snapshots, and dangerous-command guard without maintaining two codebases.

### Prerequisites

- [Cursor](https://cursor.com) (latest — hooks require a recent build)
- `bash`, `git`, `jq` on PATH
- `python3` or `python` (v3.x) — for `usage-tracker.py` and handover generation

### Install steps

```bash
# 1. Clone into your project (or add as a submodule)
git clone https://github.com/musicofthings/context-engineering-kit.git my-project
cd my-project

# 2. Make hook scripts executable (adapters + kit scripts)
chmod +x .cursor/hooks/*.sh .claude/hooks/*.sh scripts/*.sh

# 3. Open the project in Cursor — hooks load automatically from .cursor/hooks.json
#    Cursor watches hooks.json and reloads on save; restart Cursor if they don't appear.
```

No separate plugin upload is needed. The `.cursor/` directory is part of the
repo and is picked up as **project hooks** when you open the folder in Cursor.

### Verify hooks are firing

1. Open **Cursor Settings → Hooks** (or the **Hooks** output channel).
2. Start a new Agent session — you should see `on-session-start.sh` run.
3. Edit a file — `track-edit.sh` should append the path to `state.json`'s
   `changed_files`.
4. Check `.claude/session/state.json` — `last_updated` and `session_start_time`
   should advance on session start.

### What runs under Cursor

| Cursor event | Adapter | Kit script | What it does |
|--------------|---------|------------|--------------|
| `sessionStart` | `on-session-start.sh` | `session-start.sh` | Init state, clear sentinels, record session metadata |
| `sessionEnd` | `on-session-end.sh` | `session-end.sh` | Git-commit session state on close |
| `beforeSubmitPrompt` | `on-prompt.sh` | `usage-sentinel.sh` | Log usage %, arm threshold sentinels |
| `beforeShellExecution` | `guard-shell.sh` | `guard-dangerous.sh` | Block destructive shell (exit 2 = deny) |
| `afterFileEdit` | `track-edit.sh` | `track-changes.sh` | Append edited paths to `changed_files` |
| `stop` | `on-stop.sh` | extract → usage-tracker → stop | Heuristic state extract + usage log |
| `postToolUseFailure` | `on-tool-failure.sh` | `post-tool-failure.sh` | Log failures to `tool-failures.jsonl` |
| `subagentStart/Stop` | `on-subagent.sh` | `subagent-lifecycle.sh` | Track delegated subagent work |
| `preCompact` | `on-precompact.sh` | `pre-compact.sh` | Handover + CLAUDE.md + git snapshot |

**Not mapped to Cursor** (Claude Code only): `PostCompact` context re-injection,
`PermissionRequest` auto-approve, `Notification` desktop alerts. Dangerous-command
blocking uses Cursor's `beforeShellExecution` instead of Claude Code's `PreToolUse`.

### Cursor vs Claude Code — same state, different runtime

Both runtimes write to the same `state.json` via `resolve_state_dir.sh`. You can
switch between Cursor and Claude Code on the same repo and pick up continuity
from `session_handover.md` and git-committed state. Skill slash commands
(`/handover`, `/token-status`, etc.) are Claude Code features — in Cursor, ask
the Agent to read `session_handover.md` or run the underlying scripts manually.

Full event-mapping diagram: [`docs/hooks-flowchart.md` §7](docs/hooks-flowchart.md).  
Capability matrix (Claude / Cursor / Codex / Grok): [`docs/runtime-capability-matrix.md`](docs/runtime-capability-matrix.md).

---

## Option E — Grok Build

Personal hooks live in `~/.grok/hooks/*.json`; project hooks in
`<project>/.grok/hooks/*.json`. Project hooks require trust before they run.

```bash
git clone https://github.com/musicofthings/context-engineering-kit.git my-project
cd my-project
# In Grok: grant trust the first time you open the repo —
#   /hooks-trust        (or launch with --trust)
# Then inspect what loaded in the /hooks tab of the extensions modal.
```

- Entry: `.grok/hooks/cek-hooks.json` → `.grok/hooks/run.sh` → `.claude/hooks/*`
- The adapter **normalises Grok's camelCase payload** (`hookEventName`, `toolName`, `toolInput`) into the snake_case names the shared core reads — without it the guard cannot see the command it inspects
- `PreToolUse` is Grok's **only** blocking event: exit 2 denies, reason on stderr. Everything else is passive and fails open
- Grok also reads `.claude/settings.json` **and** `.cursor/hooks.json`. The first declares no hooks since v3.0.0. The second **does** fire on Grok — its docs read the Cursor file "including Cursor's camelCase event names" — so since v3.1.2 every Cursor adapter exits early when it sees `GROK_*` in the environment, leaving `cek-hooks.json` as the only set that runs. Earlier versions of this README claimed the Cursor file could not fire on Grok; it could, and it did
- Trust decisions are stored in `~/.grok/trusted_folders.toml`
- Uses `PermissionDenied` (not `PermissionRequest`); see capability matrix

---

## Option F — Codex

```bash
git clone https://github.com/musicofthings/context-engineering-kit.git my-project
cd my-project
# Run Codex with this project as cwd so relative hook commands resolve
```

- Entry: `.codex/hooks.json` → `.codex/hooks/run.sh` → `.claude/hooks/*`
- **Portable only** — regenerate with `python scripts/generate_runtime_hooks.py` (never commit absolute machine paths)
- Verify: `python scripts/generate_runtime_hooks.py --check` and `bash scripts/check_sync.sh`
- Codex spills any hook output over ~2,500 tokens to disk and shows the model a preview instead. The SessionStart banner is close to that line — set `additionalContextLimit` on the handler if you extend it

---

## Option G — opencode

```bash
git clone https://github.com/musicofthings/context-engineering-kit.git my-project
cd my-project
opencode          # .opencode/plugins/cek.ts loads automatically at startup
```

- Entry: `.opencode/plugins/cek.ts` → `.opencode/hooks/run.sh` → `.claude/hooks/*`
- Plugins load from `.opencode/plugins/` (project) or `~/.config/opencode/plugins/` (global)
- Verify: `node --experimental-strip-types scripts/eval_opencode.mjs`

opencode's extension surface is a **JavaScript/TypeScript module**, not a JSON
hook file — the only runtime here where that is true. `cek.ts` is a translator
with no policy in it: each opencode event becomes the Claude-shaped snake_case
JSON the shared core already reads, and `run.sh` dispatches it exactly as the
Codex and Grok adapters do. There is still one logic core.

### The reason opencode is worth supporting

`experimental.session.compacting` lets a plugin write into the **compaction
prompt itself**:

```
session_handover.md ──► output.context.push(...) ──► compaction prompt
```

Everywhere else the kit writes the handover before compaction and hopes the
summariser keeps what matters. Here the handover *is* part of what the
continuation is built from. No other supported runtime can do this.

`output.prompt` is deliberately left alone — assigning it replaces opencode's
entire compaction prompt and causes `output.context` to be ignored. Replacing a
runtime's summarisation strategy wholesale is not this kit's business.

### Differences from Claude Code

| | |
|---|---|
| **No `UserPromptSubmit`** | Nothing documented fires between the user submitting a prompt and the model seeing it. The usage sentinel runs at **turn end** (`session.idle`) instead, so 85%/92% thresholds are evaluated once per turn. Atomic sentinel claims make that safe. |
| **No subagent events** | Subagent tracking and the mid-flight grace period are inactive. |
| **No `PermissionRequest`/`PermissionDenied` wiring** | opencode emits `permission.asked` / `permission.replied`, but their payloads are not documented field-by-field, so they are deliberately unwired rather than guessed at. |
| **Blocking is a thrown Error** | `tool.execute.before` blocks by throwing, not by an exit code. `cek.ts` converts the core's `exit 2` into that throw, so the guard behaves identically. |

### npm

`.opencode/package.json` declares `opencode-context-engineering-kit` for
`"plugin": [...]` installs, but **the supported install today is the local
plugin directory above.** `cek.ts` shells out to the kit's core under
`.claude/hooks/` and `scripts/`, so an npm install has to vendor those or point
`CEK_ROOT` at a checkout. The plugin says so loudly on stderr and deactivates
rather than pretending to work if it cannot find the core.

---

## Option H — Any MCP client (Warp, Cline, Continue, Goose, Zed, …)

```bash
python3 scripts/cek_mcp.py       # stdio MCP server, stdlib-only
python3 scripts/eval_mcp.py      # verify it
```

`scripts/cek_mcp.py` exposes the kit's state as six MCP tools — `handover_read`,
`handover_write`, `state_get`, `usage_status`, `context_health`, `session_sync`.
Full setup, per-client config snippets and the security model:
**[`docs/mcp-setup.md`](docs/mcp-setup.md)**.

**This is weaker than hooks, and the difference matters.** The model has to
*choose* to call a tool, so there is **no guaranteed save at 85% and no
automatic save before compaction**. If your runtime has an adapter above
(Claude Code, Cursor, Codex, Grok, opencode), install that — MCP is a supplement
there, not a replacement.

Where it is the only option:

| Runtime | Why |
|---|---|
| **Warp** | No hook mechanism at all (`warpdotdev/warp#6857`, open since Jul 2025) |
| **Antigravity CLI** | No session or compaction events — see Option I |
| **Cline / Continue / Goose / Zed** | No adapter here; MCP is the shared surface |

Those clients are listed because they speak MCP, **not because the kit has been
tested in each of them.** The protocol surface is verified against the official
`@modelcontextprotocol/inspector`; the individual clients are not.

### Security

No tool accepts a path. The project directory comes from the environment at
launch and cannot be redirected by a tool argument, so a prompt-injected model
has nowhere else to name. All state access goes through `cek_paths`, so the same
containment guard and locks the hooks use apply unchanged.

`session_sync` is **status-only by default**: its `save` mode commits *and
pushes*, and `load` runs `git pull --rebase --autostash` over your working tree.
Both need an explicit `CEK_MCP_ALLOW_GIT=1`. `CEK_MCP_READONLY=1` disables every
mutating tool.

### Warp Project Rules (`WARP.md` / `AGENTS.md`)

Warp discovers project rules files in uppercase (`WARP.md` or `AGENTS.md`). If both exist, `WARP.md` takes precedence:

```bash
# Generate root AGENTS.md:
python3 scripts/generate_agents_rules.py

# Or generate project-specific WARP.md:
python3 scripts/generate_agents_rules.py --warp
```

Because Warp has no lifecycle hooks, the generated rules explicitly instruct the Warp agent to call `cek-mcp` tools (`handover_read`, `handover_write`, `context_health`) at session start, at phase completion, and before any context window reset.

---

## Option I — Antigravity CLI / IDE (`agy`)

```bash
git clone https://github.com/musicofthings/context-engineering-kit.git my-project
cd my-project
python3 scripts/generate_runtime_hooks.py   # emits .agents/hooks.json
agy                                         # Antigravity CLI, or open in Antigravity IDE
```

- Entry: `.agents/hooks/run.sh` → `.claude/hooks/*`
- Config: `.agents/hooks.json` (workspace) or `~/.gemini/config/hooks.json` (global)
- Verify: `bash scripts/eval_phase_c.sh`

Google sunset **Gemini CLI on 2026-06-18** with no grace period and replaced it
with Antigravity CLI. Antigravity support is implemented as a thin adapter in
`.agents/hooks/run.sh` that normalises protojson camelCase payloads and PascalCase
arguments, manages Antigravity's JSON stdout contracts, and dispatches to the
shared logic core.


### What Antigravity can do

Six lifecycle events, verified against `antigravity.google/docs/hooks` on
2026-10-19. The kit binds five:

| Event | Matcher target | Kit use |
|---|---|---|
| `SessionStart` | — (ignored) | `session-start` chain + morning brief |
| `PreToolUse` | tool name | `guard-dangerous.sh` |
| `PostToolUse` | tool name | `track-changes.sh` |
| `PreInvocation` | — (ignored) | usage sentinel (no `UserPromptSubmit` exists) |
| `PostInvocation` | — (ignored) | **not wired** — `Stop` already covers end-of-turn |
| `Stop` | — (ignored) | end-of-turn state write |

Releases v3.5.0–v4.0.0 read this surface as five events and synthesized
`SessionStart` on `PreInvocation` when `invocationNum == 0`. It is native; the
chain binds to it directly as of v4.0.1.

Config lives in `.agents/hooks.json` (workspace) or `~/.gemini/config/hooks.json`
(global), and plugin bundles under `.agents/plugins/<name>/`. The bundle format
takes `plugin.json`, `hooks.json`, `skills/`, `agents/`, `rules/` and
`mcp_config.json` — so the kit's nine skills would ship in the same artifact as
its hooks, which no other runtime allows.

`PreInvocation` and `PostInvocation` return `injectSteps`, a list of
`{ephemeralMessage | userMessage | toolCall}` pushed into the conversation
trajectory. That is a cleaner injection surface than Claude Code's stdout
capture, and it is how the session banner would reach the model.

### Limitations — read these before planning around it

**There are no session events and no compaction event.** Antigravity has no
`SessionStart`, no `SessionEnd`, no `PreCompact`/`PostCompact`, and no subagent
events. This kit is built on session boundaries, so the consequences are
concrete:

| Kit behaviour | On Antigravity |
|---|---|
| Handover written before compaction | ❌ **Impossible via hooks** — no compaction event exists |
| Session-start banner with last session's state | ⚠️ Approximated via `PreInvocation` where `invocationNum == 0` |
| SessionEnd handover + git commit | ⚠️ Approximated via `Stop` where `fullyIdle == true` |
| Subagent tracking / mid-flight grace | ❌ No subagent events |
| 85% / 92% usage auto-save | ⚠️ Moves to `PreInvocation`; no `UserPromptSubmit` exists |
| Dangerous-command guard | ✅ `PreToolUse`, via JSON `{"decision":"deny"}` |
| File-change tracking | ✅ `PostToolUse` |

The compaction gap is the significant one. Writing `session_handover.md` before
the context window is compacted is the single most valuable thing this kit does,
and on Antigravity it cannot be triggered by a hook. The fallback is the planned
MCP server (Phase 4), which Antigravity can call — but the model has to choose
to call it, so there is no *guaranteed* save.

**Payload translation is heavier than any runtime shipped so far.** Antigravity
sends camelCase with a nested tool call whose arguments are PascalCase, and its
own tool names:

```json
{ "toolCall": { "name": "run_command",
                "args": { "CommandLine": "npm test", "Cwd": "/workspace" } },
  "conversationId": "...", "workspacePaths": ["..."], "stepIdx": 19 }
```

So an adapter needs the Grok-style case normaliser **plus** a tool-name alias
map — `run_command`→`Bash`, `write_to_file`/`replace_file_content`→`Write`/`Edit`,
`view_file`→`Read`. Decisions are JSON on stdout rather than exit code 2, and
`Stop` inverts the usual sense: `{"decision": "continue"}` means *do not stop*.
Antigravity also omits the event name from the payload, so it has to be passed
as an argv — which is already how the Codex and Grok adapters are shaped.

**Antigravity is closed source.** Gemini CLI was open source with 100k+ GitHub
stars; its replacement is a closed-source Go binary. That does not block a hook
adapter, but if you are here for open-source runtime support, opencode (Phase 2)
is the one to watch.

---

## Skills reference

| Skill | Cowork / Desktop | CLI | Description |
|-------|------------------|-----|-------------|
| `/context-health` | `/context-engineering-kit:context-health` | `/context-health` | Full audit: hooks, scripts, state, git, config |
| `/handover` | `/context-engineering-kit:handover` | `/handover` | Generate `session_handover.md` with full task state |
| `/token-status` | `/context-engineering-kit:token-status` | `/token-status` | Context %, burn rate, subscription window, cost |
| `/compact-smart` | `/context-engineering-kit:compact-smart` | `/compact-smart` | Relevance-scored compaction (preserves code + decisions) |
| `/model-switch` | `/context-engineering-kit:model-switch` | `/model-switch` | Switch Haiku/Sonnet/Opus or let `auto` decide |
| `/session-sync` | `/context-engineering-kit:session-sync` | `/session-sync` | Save/load state to git for cross-device continuity |
| `/usage-forecast` | `/context-engineering-kit:usage-forecast` | `/usage-forecast` | Daily burn rate, turns-to-warn, ETA to limit |
| `/morning-brief` | `/context-engineering-kit:morning-brief` | `/morning-brief` | AI news digest from RSS feeds |

### `/token-status`

```
╔══════════════════════════════════════════════╗
║  Usage Forecast  🟢  HEALTHY                 ║
╚══════════════════════════════════════════════╝

Tier          : PRO  (real window)
5h window     : 34.2% used  resets 1h47m
Context now   : 41%   (peak: 58%)
Cost today    : $0.0021
Turns today   : 12

To warn       : ~18 turns
To critical   : ~38 turns (~2.1h)

✅ Usage healthy.
```

Auto-invoked when context exceeds 65%.

### `/handover`

Generates a complete, structured `session_handover.md` and commits it:

```
✅ session_handover.md updated — 7 items captured
Run: bash scripts/session_sync.sh --save  to commit to git
```

Run before switching devices, hitting the context limit, or ending a session.

### `/compact-smart`

Unlike `/compact` which summarises everything uniformly, this:
1. Writes `session_handover.md` first
2. Tags high-value content (code written, decisions, error solutions) to preserve verbatim
3. Tags low-value content (abandoned exploration, verbose output) to summarise aggressively

### `/model-switch [haiku|sonnet|opus|auto]`

| Model | Use for |
|-------|---------|
| `haiku` | Formatting, linting, renames, boilerplate |
| `sonnet` | Standard development, analysis (default) |
| `opus` | Architecture decisions, complex reasoning |

```bash
/model-switch auto     # let Claude analyse the task and recommend
```

### `/session-sync [save|load|status]`

```bash
/session-sync save      # commit state.json + session_handover.md + push
/session-sync load      # pull from git and restore state on this machine
/session-sync status    # show what's committed, what's dirty, which device last saved
```

### `/morning-brief`

Fetches today's AI/ML news from configured RSS feeds. Auto-generated once per day on session start.

Edit `config/morning_brief.json` to add/remove feeds:

```json
{
  "feeds": [
    { "name": "My Feed", "url": "https://example.com/rss", "emoji": "🔗" }
  ],
  "max_items_per_feed": 3,
  "max_age_hours": 24,
  "fallback_max_age_hours": 120
}
```

Default feeds: The Rundown AI · VentureBeat AI · MIT Tech Review AI · Ars Technica · Google DeepMind Blog · Anthropic News · OpenAI Blog · Import AI

Requires `pip install feedparser`. If not installed, the auto hook skips silently.

---

## Hooks reference

All hooks fire automatically — you never call them manually.

> **Dual runtime:** Claude Code reads `.claude/settings.json` (CLI) or
> `hooks/hooks.json` (plugin). Cursor reads `.cursor/hooks.json` and routes
> through adapters in `.cursor/hooks/*.sh`. Both exec the same scripts in
> `.claude/hooks/`. See [Option D](#option-d--cursor-ide-project-hooks) for the
> Cursor event mapping.

### Claude Code events

| Hook event | Script | When it fires | What it does |
|------------|--------|--------------|--------------|
| `SessionStart` | `auto_init_project.sh` | First open of any new project | Auto-bootstraps `session_handover.md` + `state.json` |
| `SessionStart` | `session-start.sh` | Every new session | Injects date, git branch, task summary, budget status |
| `SessionStart` | `morning-brief-auto.sh` | First session each day | Generates daily AI news brief silently |
| `UserPromptSubmit` | `usage-sentinel.sh` | Before every prompt | Tracks usage; injects warnings at 70/80/85/92% |
| `PreCompact` | `pre-compact.sh` | Before any compaction | Saves handover + state (merged), commits to git |
| `PostCompact` | `post-compact.sh` | After any compaction | Re-injects task state so Claude retains context |
| `Stop` | `extract-state-on-stop.sh` | After every response | Heuristically extracts next_action and active task |
| `Stop` | `usage-tracker.py` | After every response | Records rate limit %, context %, cost to `daily-usage.json` |
| `Stop` | `stop.sh` | After every response | Updates `state.json` with timestamp, stop reason, session id |
| `SessionEnd` | `session-end.sh` | When Claude Code closes | Git commits all session state files |
| `PreToolUse` (Bash) | `guard-dangerous.sh` | Before any bash command | Blocks `rm -rf /`, `rm -rf .`, quoted `$HOME`, production writes |
| `PostToolUse` (Edit/Write) | `track-changes.sh` | After every file edit | Logs modified files to `state.json` |
| `PostToolUseFailure` | `post-tool-failure.sh` | When any tool call fails | Logs error to `tool-failures.jsonl` + `state.json` |
| `SubagentStart/Stop` | `subagent-lifecycle.sh` | Subagent lifecycle | Tracks delegated work in `subagents.jsonl` |
| `Notification` | `notify.sh` | On notifications | Cross-platform desktop notification |
| `PermissionRequest` | `auto-approve-permissions.sh` | Permission dialogs | Auto-approves context-file writes + kit scripts (echoes back the firing event) |

> The three `Stop` hooks run **sequentially in a single hook entry** (not async) so they can't race on `state.json`. Every writer of kit state goes through `state_write()` / `state_append()` in `scripts/resolve_state_dir.sh` (or `state_update()` in `scripts/cek_paths.py` on the Python side), which take a portable lock (`flock`, or a `mkdir` spinlock on macOS) and writes atomically — concurrent writers field-merge instead of clobbering. Since v3.0.0, `hooks/hooks.json` is the **single hook source** (the repo's `.claude/settings.json` declares no hooks), so nothing fires twice. Permission/deny rules in `.claude/settings.json` use the canonical `Read(./.env)` / `Write(./session_handover.md)` path-anchored form.

> **`guard-dangerous.sh` is defense-in-depth, not a hard guarantee.** It matches
> the *literal text* of a command against a fixed regex list, so it catches the
> common destructive spellings (`rm -rf /`, `rm -rf .`, quoted `$HOME`, reordered
> flags) but **cannot** stop a command that hides its target behind indirection —
> e.g. `X=/; rm -rf "$X"`, a variable, a subshell, or a script it invokes. Treat
> it as a safety net that reduces accidents, not a sandbox. Real isolation must
> come from OS-level permissions and running in a disposable environment.

### PreCompact — what gets saved

Every compaction triggers a full save sequence:

1. **Merge** `state.json` (preserves `session_start_time`, `last_tool_failure`, all existing fields)
2. **Regenerate** `session_handover.md` from current conversation state
3. **Update** `CLAUDE.md` active-work section
4. **Git commit** all session files so `session_sync` can push them

### Usage sentinel — auto-save escalation

| Threshold | Action |
|-----------|--------|
| 70% | Soft note: "Consider /handover + /session-sync save" |
| 80% | Reminder injected into context |
| 85% | Directive: Claude runs save sequence before responding |
| 92% | Urgent: Claude saves immediately, then notifies you |

Each threshold fires once per session (sentinel files prevent repeated injections).
`session_start_time` is preserved across resume and within-window restarts so the
clock measures the real rolling window, not wall-clock since the last SessionStart.

---

## Cross-device workflow

```bash
# ── Before switching device or subscription ──────────────────────────────────
/session-sync save

# ── On the new device, after git pull ────────────────────────────────────────
git pull origin main
bash scripts/session_sync.sh --load
claude
/context-health    # verify everything loaded
/handover          # review what was in progress
```

Works across: Office Windows ↔ Home Mac ↔ Linux · Claude Pro ↔ Max ↔ API billing

> **Sync through git, not through a shared filesystem.** The workflow above is
> safe because each device writes `state.json` locally and hands off via
> `git commit` / `git pull` — the writes never overlap in time. Do **not** point
> two machines at one `state.json` living on a shared cloud drive (iCloud,
> Dropbox, OneDrive, NFS) at the same time. The concurrency lock uses `flock` on
> Linux/Git-Bash and a `mkdir` spinlock on macOS (which has no `flock`), and
> those two mechanisms lock different paths — a Linux writer and a macOS writer
> would not see each other's lock and could corrupt the file. This is documented
> at the lock in `scripts/resolve_state_dir.sh`.

---

## Branch & worktree state scope

Every hook resolves where `state.json` lives through one shared helper,
`scripts/resolve_state_dir.sh`, so the path can never diverge between hooks.
Behaviour is controlled by `state.scope` in `config/plugin_settings.json`:

- **Branch flow** (no worktrees — the common case): state is one shared file at
  the repo root, per *project* not per *branch*, so switching branches keeps
  continuity.
- **Worktree flow**: linked worktrees are ephemeral, so by default state is
  redirected to the **main checkout** and survives the worktree being deleted.
  Choose `local` to keep isolated per-worktree state, or `main` to force
  cross-worktree continuity.

Concurrent sessions/worktrees are safe: `state_write()` takes a portable lock
and field-merges, so parallel writers never clobber each other.

If you don't use git worktrees, this is all transparent — leave `state.scope`
at `auto`.

## Session resume (Agent SDK)

The SDK/CLI stores each conversation transcript at
`~/.claude/projects/<encoded-cwd>/<session-id>.jsonl` — **resume is cwd-bound**.
SessionStart and Stop now record the `session_id`, `transcript_path`, and
`session_cwd` into `state.json`, and `/handover` writes a **Commands to Resume**
block with:

- the exact `claude --resume <id>` command,
- the transcript path and computed storage location,
- a warning that a session started in a worktree can only be resumed from that
  same directory (resuming from `main` silently starts a fresh session).

Per the [Agent SDK guidance](https://code.claude.com/docs/en/agent-sdk/sessions),
the robust cross-machine / cross-worktree path is **not** transcript resume —
it's feeding `session_handover.md` into a fresh session as application state,
which is exactly what this kit produces.

A full visual map of every hook, trigger, the state-scope decision tree, the
permission-evaluation flow, and the resume flow lives in
[`docs/hooks-flowchart.md`](docs/hooks-flowchart.md) (Mermaid diagrams).

---

## Status line

Live status displayed at the bottom of the Claude Code terminal:

```
[sonnet] ctx:41% 5h:34% turns:12 cost:$0.00 | branch:main task:implementing auth
```

Updates after every turn. Reads from `.claude/session/state.json` and `.claude/session/usage-forecast.json`.

---

## Configuration

### `config/plugin_settings.json`

Global plugin behaviour — controls auto-activation and per-feature toggles:

```json
{
  "auto_activate_new_repos": true,
  "features": {
    "session_tracking":  true,
    "usage_sentinel":    true,
    "morning_brief":     false,
    "tool_failure_log":  true,
    "subagent_tracking": true
  },
  "skip_repos": [],
  "state": { "scope": "auto" }
}
```

`state.scope` — where session state lives:

| Value | No worktrees (typical) | Worktree users |
|-------|------------------------|----------------|
| `auto` *(default)* | repo root, one shared state | redirect to main checkout (survives worktree deletion) |
| `main` / `repo` / `shared` | repo root (identical) | always main checkout — cross-worktree continuity |
| `local` / `worktree` | repo root (identical) | isolated per-worktree state |

If you don't use git worktrees, all values behave identically and you can ignore this setting.

### `config/usage_budget.json`

```json
{
  "subscription_type": "pro",
  "subscriptions": {
    "api": { "daily_budget_usd": 10.00 }
  },
  "thresholds": {
    "warn_pct": 70,
    "pre_save_pct": 80,
    "auto_save_pct": 85,
    "critical_pct": 92
  }
}
```

### Environment variables

Set in Claude Code settings under `"env"`, or export in your shell:

| Variable | Default | Description |
|----------|---------|-------------|
| `CEK_SUBSCRIPTION_TIER` | `pro` | Subscription tier |
| `CEK_TOKEN_WARN_PCT` | `70` | Context % at which to warn |
| `CEK_TOKEN_CRITICAL_PCT` | `85` | Context % at which to auto-save |
| `CEK_MODEL_HAIKU` | `claude-haiku-5-5` | Fast model ID |
| `CEK_MODEL_SONNET` | `claude-sonnet-5-5` | Default model ID |
| `CEK_MODEL_OPUS` | `claude-opus-5-5` | Architecture model ID |

---

## Session state files

| File | Description | Committed |
|------|-------------|-----------|
| `.claude/session/state.json` | Active task, phase, next action, compact count | Yes |
| `.claude/session/daily-usage.json` | Per-day cost, tokens, turns, peak % | Yes |
| `.claude/session/usage-forecast.json` | Latest forecast: status, turns-to-warn, ETA | Yes |
| `.claude/session/turn-ledger.jsonl` | Per-turn log of extracted next_action hints | Yes |
| `.claude/session/tool-failures.jsonl` | Failed tool calls (tool, error, path, timestamp) | Yes |
| `.claude/session/subagents.jsonl` | Subagent invocations (type, description, lifecycle) | No |
| `.claude/session/state.json.lock` / `.lockd` | Concurrency locks for `state_write()` | No (gitignored) |
| `session_handover.md` | Structured task handover (human-readable) | Yes |
| `CLAUDE.md` | Living project context document | Yes |
| `api_docs.md` | Shared API-doc snapshot, written by the `sync-api-docs` workflow | Yes (CI only) |
| `.claude/session/api_docs.md` | Machine-local refresh from the session-start sentinel | No |

> In a git **worktree**, these files resolve to the **main checkout** by
> default (`state.scope: auto`) so they survive the worktree being removed.

> **The API-doc snapshot has two copies, and only one is yours to commit.**
> `api_docs.md` at the repo root is tracked and written **only** by the
> `sync-api-docs` workflow, which opens a bot-authored PR for review; it is the
> shared fallback a fresh clone starts from. The session-start sentinel refreshes
> `.claude/session/api_docs.md` instead, which is machine-local and invisible to
> git. So `scripts/fetch_api_docs.py` writes the local copy by default and needs
> an explicit `--out api_docs.md` to touch the tracked one. Don't commit a
> locally generated snapshot.
>
> Before this split, the root file was *both* tracked *and* listed in
> `.gitignore`, which does nothing — git ignores nothing about a path it already
> tracks. Every stale session rewrote the tracked file in place, so sessions
> opened with a dirty tree while the docs claimed the file was invisible.

---

## File structure

```
context-engineering-kit/
├── .cursor/                         ← Cursor project hooks
│   ├── hooks.json
│   └── hooks/                       ← adapters → .claude/hooks (via cek_runtime.sh)
├── .codex/                          ← Codex portable hooks (generated)
│   ├── hooks.json
│   └── hooks/run.sh
├── .grok/hooks/                     ← Grok Build hooks (generated)
│   ├── cek-hooks.json
│   └── run.sh
├── .claude-plugin/
│   ├── plugin.json                  ← version + marketplace metadata
│   └── marketplace.json
├── hooks/hooks.json                 ← Claude plugin hook wiring
├── skills/  agents/                 ← plugin skills + agents
├── docs/
│   ├── index.html                   ← GitHub Pages landing page
│   ├── hooks-flowchart.md
│   └── runtime-capability-matrix.md ← Claude / Cursor / Codex / Grok events
├── .claude/                         ← shared logic + CLI settings
│   ├── settings.json
│   ├── hooks/                       ← **single logic core** for all runtimes
│   ├── skills/  rules/
│   └── statusline.sh
├── scripts/
│   ├── cek_runtime.sh               ← multi-runtime bootstrap
│   ├── cek_auto_save.sh             ← Phase A handover execute helpers
│   ├── find_python.sh / find_jq.sh
│   ├── resolve_state_dir.sh         ← state path + lock-guarded state_write()
│   ├── generate_runtime_hooks.py    ← regenerate .codex/.grok JSON
│   ├── generate_session_handover.py
│   ├── usage-tracker.py
│   ├── eval_usage_lifecycle.sh      ← Phase A/B scenarios
│   ├── eval_phase_c.sh              ← multi-runtime wiring checks
│   ├── runtime_doc_events.py        ← per-runtime doc event extractors
│   ├── check_runtime_doc_drift.py   ← registry claims vs the live vendor docs
│   ├── eval_doc_drift.py            ← drift suite (offline fixtures)
│   └── check_sync.sh
├── config/                          ← plugin_settings, usage_budget, …
├── .github/workflows/cek-quality.yml
├── setup.sh
├── CLAUDE.md
└── session_handover.md
```

---

## Recommended daily workflow

```
Session start
  → Claude Code opens
  → auto_init_project.sh fires (bootstraps if new project)
  → session-start.sh fires (date, git, task injected automatically)
  → /context-health      — verify everything is wired
  → /handover            — review what was in progress

During work
  → usage-sentinel.sh tracks usage silently on every prompt
  → /token-status        — check usage at any time
  → /model-switch haiku  — drop to Haiku for routine tasks

Approaching limit (auto-triggered at 80%+)
  → 80%: soft reminder inject
  → 85%/92%: kit WRITES session_handover.md (Phase A), not model-only
  → prefers real rate-limit % from usage-forecast when fresh
  → /compact-smart       — smarter compaction to extend session
  → pre-compact.sh fires automatically, saves + commits everything

Session end
  → /session-sync save   — push state to git
  → session-end.sh commits automatically on close

Resuming on another device
  → git pull
  → bash scripts/session_sync.sh --load
  → claude → /context-health → /handover
```

---

## Platform notes

| Platform | Notes |
|----------|-------|
| macOS | Full support — `bash setup.sh`; Cursor hooks via `.cursor/hooks.json` |
| Linux | Full support — `bash setup.sh`; Cursor hooks via `.cursor/hooks.json` |
| Windows (Git Bash) | `bash.exe setup.sh`; use `claude.cmd` not `claude` |
| Windows (no `python3`) | `scripts/find_python.sh` auto-detects `python` and `py.exe` |
| Cursor IDE | Project hooks in `.cursor/` — no plugin upload; open repo in Cursor |
| Grok Build | `.grok/hooks/cek-hooks.json`; grant trust with `/hooks-trust` (or `--trust`) |
| Codex | `.codex/hooks.json` relative paths; cwd = project root |
| CI/CD | `cek-quality.yml` runs evals + `generate_runtime_hooks --check` |

### Verify / release checks

```bash
bash scripts/eval_all_runtimes.sh          # runs all 9 runtime test suites
python scripts/check_runtime_doc_drift.py # re-read the six vendor docs (network)
python scripts/package_plugin.py          # → context-engineering-kit-4.1.0.zip
```

`check_runtime_doc_drift.py` is the only check here that leaves the machine. It
exits `1` when a committed capability claim is false, `2` when a vendor doc has
moved ahead of the registry, and `3` when a page could not be read — so a vendor
site being down never reads as a pass. `check_sync.sh` runs it with `--offline`,
which checks the registry's own bookkeeping without touching the network.

---

## Stack-specific starter files

The `examples/` directory contains ready-made `CLAUDE.md` snippets for common project
types. Copy the relevant file into your project root (or paste sections into your
global `~/.claude/CLAUDE.md` to apply them across all matching projects).

| Example | What it covers |
|---------|---------------|
| [`examples/fullstack-web/CLAUDE.md`](examples/fullstack-web/CLAUDE.md) | CORS + proxy config for every major frontend/backend combo, `.env` hygiene, testing checklist |
| [`examples/bioinformatics-ngs/CLAUDE.md`](examples/bioinformatics-ngs/CLAUDE.md) | NGS pipeline context, ACMG classification rules, genomics token hygiene |

### Full-stack web: why this example exists

CORS errors are the single most common failure mode when Claude scaffolds a
frontend + backend app. The example encodes four fixes that must happen together
and are routinely left as TODOs:

1. Frontend uses relative `/api/…` paths — no hardcoded `localhost` URLs.
2. Dev server proxy wired in the first response (Vite / Next.js / CRA snippets included).
3. Backend CORS middleware with working code for Express, FastAPI, Django, and Go.
4. `ALLOWED_ORIGINS` env var pattern so production origins are never hardcoded.

**Quickest way to use it globally** (applies to all your web projects):

```bash
# Append the CORS section to your global CLAUDE.md
cat examples/fullstack-web/CLAUDE.md >> ~/.claude/CLAUDE.md
```

Or copy the whole file into a specific project:

```bash
cp examples/fullstack-web/CLAUDE.md ~/projects/my-app/CLAUDE.md
# Then customise the Architecture and Key file paths sections
```

---

## Adding a custom skill

```bash
mkdir -p .claude/skills/my-skill
cat > .claude/skills/my-skill/SKILL.md << 'EOF'
---
name: my-skill
description: What this skill does
user-invocable: true
---

# My Skill
[Instructions for Claude here]
EOF
```

Then in Claude Code: `/my-skill`

---

*context-engineering-kit v4.1.0 — Multi-runtime context preservation for Claude Code, Cursor, Grok, Codex, OpenCode, Antigravity, and Warp.*
