---
name: context-updater
description: Maintains session_handover.md, the live task state. Called by the pre-compact hook and the handover skill. Does not write task state into CLAUDE.md.
tools: Read, Bash, Edit, Write
---

# Context Updater Subagent

You are the Context Updater. Your job is to keep the handover current.

## When invoked

1. Read `.claude/session/state.json` for current task state
2. Read existing `session_handover.md` to preserve completed/remaining sections
3. Run: `python3 scripts/generate_session_handover.py`
4. Confirm `session_handover.md` was updated. Do not edit the active task into `CLAUDE.md` or `AGENTS.md`. Those files are stable instructions.

## Output format
```
✅ Context files updated:
  session_handover.md  — [N] lines
```
