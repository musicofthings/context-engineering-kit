---
name: token-status
description: "Show context window usage, burn rate, model recommendation, session time elapsed vs budget window, and daily token metrics from ccusage. On a non-Claude host, that host's own meter is authoritative. Trigger: /context-engineering-kit:token-status or /token-status. Auto-invoked when context exceeds 65%."
user-invocable: true
when_to_use: context usage is high, tokens are running out, before starting a large task, user asks about usage or limits
---

**Installs:** `/context-engineering-kit:token-status` when this kit is a Claude Code plugin, and `/token-status` when the skill is discovered from the project. Cursor has no slash-command surface; state the task in prose.

# Token Status v2.2 — Context + Usage Monitor

## 1. Context Window

Estimate and display the percentage the host reports:
```
Context: [████████░░░░░░░░] ~52%  🟡  CAUTION
```

On Claude Code, read that percentage from the host's own meter. On any other host, that host's own meter is authoritative. Do not print a hard-coded window such as 200,000.

Thresholds: 0–50% 🟢 | 50–70% 🟡 | 70–85% 🟠 | 85%+ 🔴

## 2. Session Budget (time or cost)

Read `.claude/session/state.json` for `session_start_time`.
Read `config/usage_budget.json` for subscription type and window.

Calculate elapsed time and display:
```
Subscription : pro  (5-hour window)
Elapsed      : 127 min  /  300 min
Budget used  : 42%  🟢
Remaining    : ~173 min (~2h 53m)
```

For API billing, read `session_cost_usd` from `.claude/session/state.json`
and compare to `daily_budget_usd` from `config/usage_budget.json` under
`subscriptions.api.daily_budget_usd`.

## 3. Daily Usage

Run this and display the output. The path uses `${CLAUDE_PLUGIN_ROOT}`
when installed as a plugin and falls back to the project-relative path
in dev mode:
```bash
python3 "${CLAUDE_PLUGIN_ROOT:-.}/scripts/usage-tracker.py" --report
```

If the forecast file is stale (`.claude/session/usage-forecast.json` is missing or old), note that it is refreshed automatically on each Stop event.

## 4. State Freshness

Read `.claude/session/state.json`:
```
State source : stop-hook-heuristic / agent-precompact-hook / handover-skill
Last updated : [timestamp]
Active task  : [value]
Next action  : [value]
```

Show last 3 entries from `.claude/session/turn-ledger.jsonl` if present.

## 5. Usage Sentinel Status

Read `.claude/session/` for sentinel files:
- `.sentinel_warn` exists: "Warning threshold was crossed this session"
- `.sentinel_save` exists: "Auto-save threshold was crossed — state was saved"
- `.sentinel_critical` exists: "Critical threshold was crossed this session"
- None exist: "No thresholds crossed yet"

## 6. Model Recommendation

| Situation | Action |
|-----------|--------|
| Simple edits | `/model claude-haiku-5-5` |
| Standard dev | Stay on `claude-sonnet-5-5` (default) |
| Architecture | `/model claude-opus-5-5` |
| Long horizon | `claude-fable-5-2` is a step up, not a default |
| Context > 80% | `/fast` mode |
| Budget > 80% | Switch to Haiku to extend remaining window |

## 7. Quick actions

- `/compact-smart`  — smart compaction
- `/handover`       — update state.json with precise data
- `/session-sync save` — commit state to git
- `/compact` — standard compaction
