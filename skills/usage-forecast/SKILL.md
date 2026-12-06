---
name: usage-forecast
description: "Show daily usage burn rate, cost tracking, and predicted time to subscription limit. Recommends when to compact. Trigger: /context-engineering-kit:usage-forecast or /usage-forecast."
user-invocable: true
when_to_use: user asks about usage limits, remaining capacity, how many more turns today, subscription usage
---

**Installs:** `/context-engineering-kit:usage-forecast` when this kit is a Claude Code plugin, and `/usage-forecast` when the skill is discovered from the project. Cursor has no slash-command surface; state the task in prose.

## Host hint

Run this before reporting usage or a subscription window:

```bash
bash "${CLAUDE_PLUGIN_ROOT:-.}/scripts/cek_host_hint.sh"
```

Read `host`, `quota`, and `line`.

When `line` is present (`quota=unseen`), print that line and stop. That is the whole answer on Cursor, Codex, Copilot, and Grok Build. Do not estimate a Claude Pro 5-hour window, do not run ccusage, and do not invent a percentage of a quota this kit cannot see. The host's own meter is authoritative.

The 85% and 92% handover triggers stay in `config/model_thresholds.json` (`context_thresholds`) and `config/usage_budget.json` (`thresholds`). They run only where the host reports a context percentage: Cursor `preCompact`, and the Claude usage sentinel on Claude Code. They do not run off a synthesized quota clock on the hosts above.

When `quota=claude`, continue with the sections below. Those numbers are Claude Code's window and ccusage.

# Usage Forecast — Daily Burn Rate & Limit Prediction

Run the usage tracker in report mode and display the output. Use
`${CLAUDE_PLUGIN_ROOT}` if it is set (plugin install) and fall back to
the project-relative path (developer install):

```bash
"${CLAUDE_PLUGIN_ROOT:-.}/scripts/usage-tracker.py" --report 2>/dev/null \
  || python3 "${CLAUDE_PLUGIN_ROOT:-.}/scripts/usage-tracker.py" --report
```

Then display the full report to the user.

## Additional context to add after the report

### How to extend your session

If status is WARNING or CRITICAL:
1. `/compact-smart` — reduces context by ~60–70%, preserving important state
2. `/handover` — saves precise task state before compacting
3. `/model-switch haiku` — switch to cheaper model for remaining turns
4. Start a new session (`/clear`) — resets context, not daily cost

### Adjusting limits

The warn/compact/critical thresholds are sourced from `settings.json` env
vars (`CEK_TOKEN_WARN_PCT`, `CEK_TOKEN_COMPACT_PCT`, `CEK_TOKEN_CRITICAL_PCT`)
with defaults 70/85/92.

The subscription tier is read from (in order): `config/rate_limits.json`
key `subscription_tier`, then `config/usage_budget.json` key
`subscription_type`, then env var `CEK_SUBSCRIPTION_TIER`. Both config files
accept either field name; the tracker reconciles them.

Valid tiers: `pro`, `max`, `api`

### Understanding the numbers

For subscription plans (Pro/Max), cost-in-USD is a proxy signal — Anthropic
doesn't publish a hard daily token cap. The real limit is the 5-hour rolling
window. When you see "Usage limit reached" in Claude Code, that's the window
triggering. The forecast warns you early so you can compact and extend the window.

For API billing, cost is direct and predictable.

### Daily usage file

Raw data is in `.claude/session/daily-usage.json`
Forecast is in `.claude/session/usage-forecast.json`

Both files live in `.claude/session/` which is gitignored. They persist between sessions on disk but are not committed to git.
