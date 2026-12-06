---
name: model-switch
description: "Switch between Claude models based on task complexity. Fast is claude-haiku-5-5, default is claude-sonnet-5-5, architecture is claude-opus-5-5. claude-fable-5-2 is the long-horizon step up, not a default. Trigger: /context-engineering-kit:model-switch or /model-switch [haiku|sonnet|opus|auto]."
user-invocable: true
when_to_use: user asks about model switching, token optimization, or cost reduction
---

**Installs:** `/context-engineering-kit:model-switch` when this kit is a Claude Code plugin, and `/model-switch` when the skill is discovered from the project. Cursor has no slash-command surface; state the task in prose.

# Model Switch — Intelligent Model Selection

Usage: `/context-engineering-kit:model-switch` or `/model-switch` with `[haiku|sonnet|opus|auto]`.

## If called with `auto` or no argument:

Analyse the current task context and recommend a model:

**Switch to Haiku** (`/model claude-haiku-5-5`) when:
- Formatting, linting, or style fixes
- Simple variable renames or typo corrections
- Running/checking test output
- Generating boilerplate from a clear template
- Translating between languages
- Simple regex or data transforms

**Stay on Sonnet** (default, `claude-sonnet-5-5`) when:
- Writing new functions or modules
- Debugging logic errors
- Reading and understanding existing code
- Bioinformatics pipeline development
- Writing documentation
- Standard analysis tasks

**Switch to Opus** (`/model claude-opus-5-5`) when:
- Designing system architecture
- Complex multi-step reasoning
- Reviewing security or compliance decisions
- Novel algorithm design
- ACMG variant classification edge cases
- Legal or clinical document review

**Step up to Fable** (`claude-fable-5-2`) only for a long-horizon task that outgrows Opus. It is not a default and not what `auto` selects.

**Use `/fast` mode** when:
- Context is > 80% and you need to finish the current task
- Opus is needed but you want 2.5× speed

## If called with a specific model:

Execute the model switch:
```
/model [model-string]
```

Then confirm:
- "✅ Switched to [Model]. [Token cost implication]."
- "Current context: [X]% — [advice about compaction if relevant]"

## Token cost reference (approximate)

| Model | Input cost | Output cost | Best for |
|-------|-----------|-------------|---------|
| claude-haiku-5-5 | Lowest | Lowest | Simple edits |
| claude-sonnet-5-5 | Medium | Medium | Most work (default) |
| claude-opus-5-5 | Highest | Highest | Architecture |
| claude-fable-5-2 | Highest | Highest | Long-horizon step up, not a default |

## Auto-switch thresholds (configured in config/model_thresholds.json)

The `stop.sh` hook reads these thresholds and may recommend a switch automatically.
