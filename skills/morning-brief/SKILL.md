---
name: morning-brief
description: "Display the daily AI news digest from configured RSS feeds. Auto-generated once per day at session start. Trigger: /context-engineering-kit:morning-brief or /morning-brief."
user-invocable: true
when_to_use: user asks about today's AI news, what's new in AI, or morning brief
---

**Installs:** `/context-engineering-kit:morning-brief` when this kit is a Claude Code plugin, and `/morning-brief` when the skill is discovered from the project. Cursor has no slash-command surface; state the task in prose.

# /morning-brief

Run the daily AI news digest from RSS feeds and display it in the terminal.

## What to do

Run this bash command and display the output to the user:

```bash
python3 "${CLAUDE_PLUGIN_ROOT:-.}/scripts/morning_brief.py" --save
```

Then tell the user:
- How many stories were fetched
- That the brief was saved to `briefs/YYYY-MM-DD.md`
- They can edit `config/morning_brief.json` to add/remove RSS feeds
