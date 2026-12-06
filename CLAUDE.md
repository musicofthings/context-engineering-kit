@AGENTS.md

# context-engineering-kit

Claude Code loads this file and, because of the import on the first line, `AGENTS.md`.
Durable rules live in `AGENTS.md`. Live task state lives in `session_handover.md`.
This file stays stable so the cached prompt prefix does not change between turns.

## Claude-only notes

- Plugin skills are `/context-engineering-kit:<skill>`. The same bodies are also `/<skill>` when discovered from `.agents/skills/` or `skills/`.
- Hooks are declared in `hooks/hooks.json`, not in `.claude/settings.json`.
- `PreToolUse` and `PreSkillShellCommand` both run `.claude/hooks/guard-dangerous.sh` with matcher `Bash|PowerShell`. Skill-injected shell does not pass through `PreToolUse`.
- Do not write the active task, the branch, or a timestamp into this file. Pre-compact and stop refresh `session_handover.md` and do not gain a new git commit for this file.
- Do not create `WARP.md`. If both exist, Warp follows `WARP.md` and misses the kit.
- Model ids for this host: fast `claude-haiku-5-5`, default `claude-sonnet-5-5`, architecture `claude-opus-5-5`. `claude-fable-5-2` is the long-horizon step up, not a default.
