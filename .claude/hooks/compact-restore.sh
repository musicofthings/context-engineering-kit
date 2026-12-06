#!/usr/bin/env bash
# .claude/hooks/compact-restore.sh
# SessionStart hook with matcher "compact" — fires right after auto or manual
# compaction. Per the hooks docs, SessionStart is one of only three events
# whose stdout is injected into the model's context (UserPromptSubmit and
# UserPromptExpansion are the others). PostCompact stdout goes to the debug
# log only — which is why re-injection lives HERE, not in post-compact.sh.
#
# session-start.sh also fires on this event (it has no matcher) and handles
# the window clock + banner. This script injects only what the project
# instructions do not carry after compaction: active task, next action, and
# branch. It does not paste session_handover.md.
#
# Phrasing is deliberately factual ("The active task is X"), not imperative:
# the docs warn that injected text framed as out-of-band system commands can
# trigger the model's prompt-injection defenses.

set -euo pipefail

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"
# shellcheck source=../../scripts/resolve_state_dir.sh
source "${CLAUDE_PLUGIN_ROOT:-$PROJECT_DIR}/scripts/resolve_state_dir.sh"

COMPACT_COUNT="?"
if [ -f "$STATE_FILE" ]; then
  COMPACT_COUNT=$(jq -r '.compact_count // "?"' "$STATE_FILE" 2>/dev/null || echo "?")
fi

# Claude re-reads project instructions and auto memory after compaction.
# The hook carries only the three fields those files do not: active task,
# next action, and branch. The handover file stays on disk.
DIGEST=$(bash "${CLAUDE_PLUGIN_ROOT:-$PROJECT_DIR}/scripts/handover_digest.sh" 2>/dev/null || true)
if [ -z "$DIGEST" ]; then
  DIGEST=$(printf 'Active task: unknown\nNext action: unknown\nBranch: unknown\n')
fi

cat <<INJECT
Context note: this conversation was just compacted (compaction #$COMPACT_COUNT
in this project). The summary above may have dropped working detail. The
lines below were captured by hooks immediately before compaction. The full
session_handover.md stays on disk.

$DIGEST
INJECT

exit 0
