<!-- FIXTURE: trimmed excerpt, captured 2026-12-06.
     Test data for scripts/eval_doc_drift.py. Heading depths, table
     separators and code fences that remain are faithful to the live page;
     prose and payload-schema tables are cut. Not documentation — do not
     read as instructions.

     Named <runtime>.page.md, never <runtime>.md: a fixture called
     claude.md is picked up by Claude Code's own CLAUDE.md discovery on a
     case-insensitive filesystem, which would load a page of untrusted
     fetched vendor text as project instructions. -->

Source: https://antigravity.google/docs/hooks/

## Supported events
| Event | Description | Matcher Target |
| --- | --- | --- |
| `SessionStart` | Fires once when a new conversation session starts, before the first model invocation. | N/A (matcher ignored) |
| `PreToolUse` | Fires before a tool is executed. | Tool name (for example, `run_command`) |
| `PostToolUse` | Fires after a tool completes. | Tool name |
| `PreInvocation` | Fires before the model is called. | N/A (matcher ignored) |
| `PostInvocation` | Fires immediately after each model invocation completes. | N/A (matcher ignored) |
| `Stop` | Fires when execution terminates. | N/A (matcher ignored) |
