#!/usr/bin/env bash
# .cursor/hooks/on-prompt.sh
# Cursor `beforeSubmitPrompt`.
#
# Two jobs, neither of which may block the prompt:
#   1. usage-sentinel.sh — logs a usage snapshot. Its stdout warning is a
#      Claude Code injection; here it goes to stderr.
#   2. A one-time handover digest. Managed cloud agents do not fire
#      sessionStart, so the first prompt of a thread is the restore point.
#      The digest is the active task, the next action, and the branch.
#      session_handover.md stays on disk; it is not pasted into the prompt.
#
# beforeSubmitPrompt's published output is `continue` plus `user_message`
# (the notice shown when the prompt is blocked). `additional_context` is how
# this host injects text on the hooks that accept it. We always send
# continue:true so a host that only enforces `continue` does not block, and
# we attach additional_context on the first prompt of the thread.
#
# _common.sh still bails out when GROK_* is set, so Grok Terminal UI does not
# run this file and its own UserPromptSubmit hook.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_common.sh"

INPUT=$(cat 2>/dev/null || true)
printf '%s' "$INPUT" | bash "$CEK_HOOKS_DIR/usage-sentinel.sh" 1>&2 || true

allow() {
  if [ -n "${1:-}" ] && command -v jq >/dev/null 2>&1; then
    jq -nc --arg ctx "$1" '{continue: true, additional_context: $ctx}' && return 0
  fi
  printf '%s\n' '{"continue":true}'
}

# shellcheck source=../../scripts/resolve_state_dir.sh
source "$CEK_SCRIPTS_DIR/resolve_state_dir.sh" 2>/dev/null || true

CONV=$(printf '%s' "$INPUT" | jq -r '.conversation_id // .session_id // "thread"' 2>/dev/null || echo "thread")
[ -n "$CONV" ] || CONV="thread"

ALREADY=""
if [ -n "${STATE_FILE:-}" ] && [ -f "$STATE_FILE" ]; then
  ALREADY=$(jq -r '.cursor_digest_conversation_id // ""' "$STATE_FILE" 2>/dev/null || echo "")
fi

if [ "$ALREADY" = "$CONV" ]; then
  allow
  exit 0
fi

TASK="unknown"
NEXT="read session_handover.md"
if [ -n "${STATE_FILE:-}" ] && [ -f "$STATE_FILE" ]; then
  TASK=$(jq -r '.active_task // "unknown"' "$STATE_FILE" 2>/dev/null || echo "unknown")
  NEXT=$(jq -r '.next_action // "read session_handover.md"' "$STATE_FILE" 2>/dev/null || echo "read session_handover.md")
fi
TASK=${TASK//$'\n'/ }
NEXT=${NEXT//$'\n'/ }
BRANCH=$(git -C "${CLAUDE_PROJECT_DIR:-$PWD}" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
DIGEST="CEK handover digest — active task: ${TASK}. Next action: ${NEXT}. Branch: ${BRANCH}. Full state is in session_handover.md."

if declare -F state_write >/dev/null 2>&1; then
  state_write '.cursor_digest_conversation_id = $conv' --arg conv "$CONV" >/dev/null 2>&1 || true
fi

allow "$DIGEST"
exit 0
