#!/usr/bin/env python3
"""
generate_session_handover.py
Called by .claude/hooks/pre-compact.sh
Reads .claude/session/state.json and git context to generate/update session_handover.md
"""

import argparse
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cek_paths import (  # noqa: E402
    atomic_write_text,
    resolve_state_file,
    state_lock,
    state_writes_allowed,
)


def run(cmd, cwd: str = None) -> str:
    """Run a command list and return stdout. Accepts a string for legacy
    callers (split on whitespace) or a list (preferred). Avoids shell=True
    so paths with spaces/quotes don't break on Windows."""
    if isinstance(cmd, str):
        cmd = cmd.split()
    try:
        result = subprocess.run(
            cmd, capture_output=True, text=True, cwd=cwd, timeout=10
        )
        return result.stdout.strip()
    except Exception:
        return ""


# Values extract-state and this generator write when they have nothing real.
# A fresh cloud checkout has the committed handover and no state.json; treating
# these as authoritative would replace the portable resume point with defaults.
_PLACEHOLDER_TASK = {
    "",
    "unknown",
    "none",
    "initial setup",
    "not set",
    "not set — update via /handover skill",
}
_PLACEHOLDER_PHASE = {"", "unknown", "none", "not set"}
_PLACEHOLDER_NEXT = {
    "",
    "unknown",
    "none",
    "review session_handover.md",
    "check session_handover.md",
    "read session_handover.md",
    "read session_handover.md (auto-saved)",
}


def _carried_active(section: str):
    """Task, phase, and next action from an existing Active Task section."""
    if not section:
        return "", "", ""
    task = ""
    match = re.search(
        r"\*\*What we're building/fixing:\*\*[ \t]*\n(.*?)(?=\n\*\*Phase:\*\*|\Z)",
        section,
        re.DOTALL,
    )
    if match:
        task = match.group(1).strip()
    phase = ""
    match = re.search(r"^\*\*Phase:\*\*[ \t]*(.*)$", section, re.MULTILINE)
    if match:
        phase = match.group(1).strip()
    nxt = ""
    match = re.search(r"^\*\*Next action:\*\*[ \t]*(.*)$", section, re.MULTILINE)
    if match:
        nxt = match.group(1).strip()
    return task, phase, nxt


def _prefer_carried(state: dict, key: str, default: str, carried: str, placeholders: set) -> str:
    """Use state when it holds a real value. Otherwise keep the handover's."""
    raw = state.get(key)
    text = "" if raw is None else str(raw).strip()
    if text and text not in placeholders:
        return text
    if carried and carried not in placeholders:
        return carried
    if text:
        return text
    return default


def load_state(project_dir: Path) -> dict:
    state_file = resolve_state_file(project_dir)
    if state_file.exists():
        try:
            return json.loads(state_file.read_text(encoding="utf-8", errors="replace"))
        except Exception:
            return {}
    return {}


# First line of the footer the template emits at the end of every handover.
# load_existing_handover() truncates there so the final section's capture does
# not swallow it. Keep in sync with the template at the bottom of generate().
FOOTER_MARKER = "_Auto-updated by `pre-compact.sh` hook and `/handover` skill._"


def _is_table_header(first: str, second: str) -> bool:
    """True when these two lines are a markdown table header + separator pair."""
    f, s = first.strip(), second.strip()
    if not (f.startswith("|") and f.endswith("|")):
        return False
    if not (s.startswith("|") and s.endswith("|")):
        return False
    return bool(s.strip("|").strip()) and set(s) <= set("|:- \t")


def _strip_carried_scaffold(body: str, *, table_header: bool = False) -> str:
    """Remove the scaffold the template emits around a carried-over section.

    A section's captured body runs from its `## ` heading to the next one, so it
    includes the `---` separator that follows it — and, for the decisions table,
    the header rows the template prints ABOVE the interpolated body. Carrying
    those forward means the next regeneration emits a fresh copy on top of the
    one it just re-read, and the file grows by a fixed amount every single time.
    Measured before this guard: +10 lines and +4 separators per run, unbounded;
    the handover in this repo had accumulated six rounds of it.

    Loops rather than stripping once, so a file that already accreted several
    copies is repaired on the next write instead of merely stopping the growth.
    """
    lines = body.splitlines()

    if table_header:
        while len(lines) >= 2 and _is_table_header(lines[0], lines[1]):
            del lines[:2]

    def _is_separator(line: str) -> bool:
        s = line.strip()
        return len(s) >= 3 and set(s) == {"-"}

    while lines and (not lines[-1].strip() or _is_separator(lines[-1])):
        lines.pop()
    while lines and (not lines[0].strip() or _is_separator(lines[0])):
        lines.pop(0)

    return "\n".join(lines).strip()


def _extract_section(content: str, header: str, *, table_header: bool = False) -> str:
    """Extract body text between `header` and the next ## heading (or EOF).

    Uses line-anchored regex so headers inside code blocks are not matched.
    Template-emitted scaffold is stripped — see _strip_carried_scaffold.
    """
    pattern = re.compile(
        r"^" + re.escape(header) + r"[ \t]*\n(.*?)(?=^## |\Z)",
        re.MULTILINE | re.DOTALL,
    )
    m = pattern.search(content)
    if not m:
        return ""
    return _strip_carried_scaffold(m.group(1), table_header=table_header)


def load_existing_handover(handover_file: Path) -> dict:
    """Extract structured sections from the handover we are about to rewrite.

    Takes the OUTPUT path, not the project dir: callers pass --output pointing
    at MAIN_ROOT under worktree/auto scope, so reading project_dir's copy meant
    carrying sections over from a different file than the one being replaced.
    """
    if not handover_file.exists():
        return {}

    content = handover_file.read_text(encoding="utf-8", errors="replace")

    # Drop the template's footer before extracting anything. The LAST section
    # has no following `## ` heading, so its capture runs to end-of-file and
    # swallows the footer — which the template then re-emits underneath. That
    # was the second accretion source, worth +4 lines per regeneration on its
    # own. Truncating here fixes it for whichever section happens to be last,
    # rather than special-casing the one that is last today.
    footer = content.find(FOOTER_MARKER)
    if footer != -1:
        content = content[:footer]

    sections = {}

    # Generation timestamp ("_Generated: 2026-07-21T06:48:00Z_") — used to
    # decide whether carried-over sections belong to the current session
    m = re.search(r"_Generated:\s*(\S+?)_", content)
    if m:
        sections["generated_at"] = m.group(1)

    active = _extract_section(content, "## 🎯 Active Task")
    if active:
        sections["active_task_section"] = active

    completed = _extract_section(content, "## ✅ Completed This Session")
    if completed:
        sections["completed"] = completed

    remaining = _extract_section(content, "## 📋 Remaining Work")
    if remaining:
        sections["remaining"] = remaining

    # The only carried section the template prints a table header above.
    decisions = _extract_section(
        content, "## 🏗 Architecture Decisions Made", table_header=True
    )
    if decisions:
        sections["decisions"] = decisions

    rules = _extract_section(content, "## ⚠️ Critical Rules")
    if rules:
        sections["rules"] = rules

    bioinfo = _extract_section(content, "## 🧬 Bioinformatics Context (if applicable)")
    if bioinfo:
        # The bespoke `.split("\n---")` that used to live here was the single
        # instance of this bug anyone had noticed; _strip_carried_scaffold now
        # does the same job for every section.
        sections["bioinfo"] = bioinfo

    return sections


def get_git_context(project_dir: Path) -> dict:
    cwd = str(project_dir)
    return {
        "branch": run("git rev-parse --abbrev-ref HEAD", cwd) or "unknown",
        "commit": run("git log --oneline -1", cwd) or "none",
        "status": run("git status --short", cwd) or "clean",
        "recent_commits": run("git log --oneline -5", cwd) or "",
        "modified_files": run("git diff --name-only", cwd) or "",
        "staged_files": run("git diff --cached --name-only", cwd) or "",
    }


def generate(args, output_path: Path) -> str:
    project_dir = Path(os.environ.get("CLAUDE_PROJECT_DIR", os.getcwd()))
    timestamp = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    state = load_state(project_dir)
    git = get_git_context(project_dir)
    existing = load_existing_handover(output_path)

    carried_task, carried_phase, carried_next = _carried_active(
        existing.get("active_task_section", "")
    )
    active_task = _prefer_carried(
        state, "active_task", "not set — update via /handover skill",
        carried_task, _PLACEHOLDER_TASK,
    )
    phase = _prefer_carried(
        state, "phase", "not set", carried_phase, _PLACEHOLDER_PHASE,
    )
    next_action = _prefer_carried(
        state, "next_action", "review session_handover.md",
        carried_next, _PLACEHOLDER_NEXT,
    )
    compact_count = state.get("compact_count", 0)
    changed_files = state.get("changed_files", [])

    # ── SDK/CLI session identity (see code.claude.com/docs/en/agent-sdk/sessions)
    session_id = state.get("session_id", "")
    transcript_path = state.get("transcript_path", "")
    session_cwd = state.get("session_cwd", "") or str(project_dir)
    # Sessions are stored at ~/.claude/projects/<encoded-cwd>/<id>.jsonl where
    # encoded-cwd = absolute cwd with every non-alphanumeric char replaced by '-'.
    encoded_cwd = re.sub(r"[^a-zA-Z0-9]", "-", session_cwd)
    if session_id:
        resume_block = f"""**This exact conversation** (SDK/CLI transcript resume):
```bash
# Same machine AND same directory it started in:
claude --resume {session_id}
```
- Session ID    : `{session_id}`
- Transcript    : `{transcript_path or "(not captured)"}`
- Bound to cwd  : `{session_cwd}`
- Stored at     : `~/.claude/projects/{encoded_cwd}/{session_id}.jsonl`

> ⚠️ Transcript resume is **cwd-bound**. It only works from the same directory
> on the same machine. If this session started in a git **worktree**, that
> worktree's path is the cwd — resuming from `main` (or after the worktree is
> deleted) will silently start a *fresh* session. Per the Agent SDK docs, the
> robust cross-host / cross-worktree path is **not** transcript resume — it's
> this handover file: read it into a new session's prompt as application state."""
    else:
        resume_block = ("_No session ID captured yet (SessionStart hook records it). "
                        "Use the handover sections below to restore context in a fresh session._")

    # Pull from CLI args if provided (hook passes these)
    trigger = args.trigger or state.get("trigger", "auto")
    context_pct = args.context_pct or str(state.get("context_pct_at_compact", "unknown"))
    branch = args.branch or git["branch"]
    commit = args.commit or git["commit"]

    # Build modified files section
    # sorted(), not list(set()) — this table lands in a git-committed file, and
    # set iteration order varies between runs, producing a spurious diff every
    # time the handover regenerates with an unchanged file list.
    all_modified = sorted(set(
        changed_files
        + [f for f in git["modified_files"].split("\n") if f]
        + [f for f in git["staged_files"].split("\n") if f]
    ))
    MAX_FILES = 15
    if all_modified:
        table_files = all_modified[:MAX_FILES]
        modified_table = "\n".join(f"| `{f}` | modified |" for f in table_files)
        if len(all_modified) > MAX_FILES:
            modified_table += f"\n| _(+{len(all_modified) - MAX_FILES} more files not shown)_ | — |"
    else:
        modified_table = "| (none tracked yet) | — |"

    # Preserve existing sections or use defaults.
    # "Completed This Session" resets when the handover on disk predates the
    # current session — otherwise accomplishments accumulate across sessions
    # and read as if they all happened in this one.
    completed_section = existing.get("completed", "- [ ] (track completed items here)")
    session_start = state.get("session_start_time", "")
    generated_at = existing.get("generated_at", "")
    if session_start and generated_at and generated_at < session_start:
        completed_section = "- [ ] (track completed items here)"
    remaining_section = existing.get("remaining", "1. (add remaining work items here)")
    decisions_section = existing.get("decisions", "| (none yet) | — | — |")
    rules_section = existing.get("rules", "- Never commit secrets or API keys\n- Run /handover before switching devices")
    bioinfo_section = existing.get("bioinfo", "- Not configured for this project")

    handover = f"""# Session Handover
_Generated: {timestamp}_
_Branch: {branch}_
_Trigger: {trigger} | Context at compact: {context_pct}%_
_Compact count this project: {compact_count}_

---

## 🎯 Active Task
**What we're building/fixing:**
{active_task}

**Phase:** {phase}
**Next action:** {next_action}

---

## ✅ Completed This Session
{completed_section}

---

## 🔄 In Progress (Exact Resume Point)
**Branch:** `{branch}`
**Last commit:** `{commit}`
**Next immediate action:** {next_action}

---

## 📋 Remaining Work
{remaining_section}

---

## 🏗 Architecture Decisions Made
| Decision | Rationale | Date |
|----------|-----------|------|
{decisions_section}

---

## 🔧 Commands to Resume

{resume_block}

**Project state** (any machine — the robust path):
```bash
git pull origin {branch}
bash scripts/session_sync.sh --load

# In Claude Code:
# /context-health     — verify hooks are wired
# /handover           — review this file
# /token-status       — check context usage
```

---

## 📁 Files Modified This Session
| File | Status |
|------|--------|
{modified_table}

---

## 🌿 Git Context
```
Branch  : {branch}
Commit  : {commit}
Status  : {git['status'] or 'clean'}
```

Recent commits:
```
{git['recent_commits'] or '(none)'}
```

---

## ⚠️ Critical Rules
{rules_section}

---

## 🧬 Bioinformatics Context (if applicable)
{bioinfo_section}

---
_Auto-updated by `pre-compact.sh` hook and `/handover` skill._
_Read this at the start of every session. Update with `/handover`._
"""

    return handover


def main():
    parser = argparse.ArgumentParser(description="Generate session_handover.md")
    parser.add_argument("--trigger", default="", help="Compact trigger type")
    parser.add_argument("--context-pct", default="", dest="context_pct", help="Context percentage at trigger")
    parser.add_argument("--branch", default="", help="Git branch")
    parser.add_argument("--commit", default="", help="Git commit")
    parser.add_argument("--output", default="", help="Output file (default: session_handover.md)")
    args = parser.parse_args()

    project_dir = Path(os.environ.get("CLAUDE_PROJECT_DIR", os.getcwd()))
    output_path = Path(args.output) if args.output else project_dir / "session_handover.md"

    # PreCompact and /handover can target the same shared handover file.
    # Hold the lock through generation because generate() reads prior state.
    #
    # The lock lives beside state.json, NOT beside the handover. state_lock()
    # deliberately leaves its `.lock` file behind — unlinking it races a peer
    # that already holds the inode — so the path it uses has to be one that is
    # already ignored. `.claude/session/` is; the repo root is not, and locking
    # the output path directly left a permanent untracked `session_handover.md.lock`
    # in every project the kit touched. Writing a rule into the host project's
    # root .gitignore was the alternative, and this kit does not do that.
    # Fail open like every other kit writer when this is not a place kit state
    # belongs (non-git dir, $HOME, Claude Code's own config dir). Checked here
    # rather than inferred from a False lock, so a genuine lock timeout below
    # still reports itself as a timeout.
    if not state_writes_allowed(project_dir):
        print(
            f"[handover] skipping {output_path} — not a project checkout",
            file=sys.stderr,
        )
        sys.exit(0)

    lock_path = resolve_state_file(project_dir).parent / "handover"
    with state_lock(lock_path) as locked:
        if not locked:
            raise RuntimeError(f"Timed out waiting to write {output_path}")
        content = generate(args, output_path)
        atomic_write_text(output_path, content)
    print(f"[handover] Written to {output_path}", file=sys.stderr)
    sys.exit(0)


if __name__ == "__main__":
    main()
