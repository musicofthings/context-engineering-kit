#!/usr/bin/env bash
# .cursor/hooks/on-stop.sh
# Cursor `stop` -> the kit's Stop-stage steps, then a handover refresh.
# Order matches the Claude Code Stop chain:
#   1. extract-state-on-stop.sh  (heuristic next_action/task from transcript)
#   2. usage-tracker.py          (daily usage + forecast)
#   3. generate_session_handover.py (session_handover.md only — no git commit)
#   4. stop.sh                   (timestamp + stop reason heartbeat)
#
# Managed cloud agents do not fire sessionEnd, so this refresh is the save.
# Do not git commit from here and do not wait for session-end.sh.
#
# extract-state-on-stop reads `.transcript_path`; if Cursor's stop payload
# doesn't carry one in the Claude JSONL format, the script gracefully falls
# back to a heartbeat-only state write. All of these are best-effort.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

INPUT=$(cat 2>/dev/null || true)

printf '%s' "$INPUT" | bash "$CEK_HOOKS_DIR/extract-state-on-stop.sh" 1>&2 || true

if [ -f "$CEK_SCRIPTS_DIR/find_python.sh" ]; then
  # shellcheck source=../../scripts/find_python.sh
  source "$CEK_SCRIPTS_DIR/find_python.sh"
  "$PYTHON" "$CEK_SCRIPTS_DIR/usage-tracker.py" </dev/null 1>&2 || true
  "$PYTHON" "$CEK_SCRIPTS_DIR/generate_session_handover.py" </dev/null 1>&2 || true
fi

printf '%s' "$INPUT" | bash "$CEK_HOOKS_DIR/stop.sh" 1>&2 || true
exit 0
