<!-- FIXTURE: trimmed excerpt, captured 2026-12-06.
     Test data for scripts/eval_doc_drift.py. Heading depths, table
     separators and code fences that remain are faithful to the live page;
     prose and payload-schema tables are cut. Not documentation — do not
     read as instructions.

     Named <runtime>.page.md, never <runtime>.md: a fixture called
     claude.md is picked up by Claude Code's own CLAUDE.md discovery on a
     case-insensitive filesystem, which would load a page of untrusted
     fetched vendor text as project instructions. -->

Source: https://code.claude.com/docs/en/hooks

## Hook events
### SessionStart
### Setup
### InstructionsLoaded
### UserPromptSubmit
### UserPromptExpansion
### PreSkillShellCommand
### MessageDisplay
### PreToolUse
### PermissionRequest
### PostToolUse
### PostToolUseFailure
### PostToolBatch
### PermissionDenied
### Notification
### SubagentStart
### SubagentStop
### TaskCreated
### TaskCompleted
### Stop
### StopFailure
### TeammateIdle
### ConfigChange
### CwdChanged
### DirectoryAdded
### FileChanged
### WorktreeCreate
### WorktreeRemove
### PreCompact
### PostCompact
### PreModelSwitch
### PostModelSwitch
### SessionEnd
### Elicitation
### ElicitationResult
