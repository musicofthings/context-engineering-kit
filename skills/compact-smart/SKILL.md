---
name: compact-smart
description: "Run a relevance-scored compaction that preserves the most important context. Unlike /compact which summarises everything uniformly, this retains code snippets, architecture decisions, and active task state at higher fidelity. Trigger: /context-engineering-kit:compact-smart or /compact-smart."
user-invocable: true
when_to_use: context is above 70%, user wants to compact without losing important details
---

**Installs:** `/context-engineering-kit:compact-smart` when this kit is a Claude Code plugin, and `/compact-smart` when the skill is discovered from the project. Cursor has no slash-command surface; state the task in prose.

# Smart Compaction — Relevance-Scored Context Preservation

## What this does differently from `/compact`

Standard `/compact` summarises all conversation turns uniformly.
`/compact-smart` (this skill) first:
1. Identifies high-value content to preserve verbatim
2. Summarises low-value content aggressively
3. Generates/updates `session_handover.md` first
4. Then runs compaction with a custom summary prompt

## How this integrates with the kit's compaction pipeline

The hooks do the heavy lifting around `/compact`:
- **PreCompact** regenerates `session_handover.md` from the transcript and git-commits a snapshot
- **PostCompact** archives the compactor's own summary to `.claude/session/compact-history/`
- **SessionStart[compact]** re-injects the task digest + handover into the fresh context

Your custom `/compact` instructions in Step 3 reach the compactor directly (they
arrive in PreCompact's `custom_instructions` field). The state you write in
Step 1 is exactly what gets re-injected after compaction — make it count.

## Step 1 — Pre-compaction snapshot

Before compacting, update **both** files the restore hook reads:

1. `session_handover.md` — capture:
   - Active task, phase, next action
   - Any code snippets that were just written (file paths + function names)
   - Architecture decisions made this session
   - Any errors encountered and how they were resolved
2. `.claude/session/state.json` — ensure `active_task`, `phase`, `next_action`,
   and `changed_files` are current (these become the first lines of the
   post-compaction re-injection).

Confirm: "✅ Pre-compaction snapshot written to session_handover.md"

## Step 2 — Identify what to preserve

Scan this conversation and tag:

**HIGH VALUE — preserve verbatim:**
- Code that was written and accepted (functions, configs)
- Error messages and their solutions
- Architecture decisions with rationale
- File paths and their purposes
- Commit hashes or branch names
- ACMG criteria in use (if bioinformatics work)
- Any frozen constraints or requirements

**LOW VALUE — summarise aggressively:**
- Exploration that was abandoned
- Repeated requests for clarification
- Verbose error output beyond the key error line
- Multiple iterations of the same problem

## Step 3 — Run compaction with custom prompt

Execute:
```
/compact Preserve verbatim: all code written this session, file paths modified, architecture decisions, active task state, next action. Summarise: exploratory discussion, abandoned approaches, verbose output. The project is context-engineering-kit. Branch: [branch]. Active task: [task].
```

## Step 4 — Verify and report

After compaction, the SessionStart[compact] hook will have re-injected the
task digest automatically. Verify and report:
- "✅ Smart compaction complete"
- "Preserved: [N] code blocks, [N] decisions, active task state"
- "Estimated context now: [X]%"
- "session_handover.md is current — read it to verify"
- The compactor's summary is archived in `.claude/session/compact-history/` —
  if anything seems missing from context, check the latest archive there
  against the handover
