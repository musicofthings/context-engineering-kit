#!/usr/bin/env bash
# scripts/handover_digest.sh
#
# Three-field handover digest: active task, next action, branch.
# The full session_handover.md stays on disk. Callers inject these lines.
# They do not paste the handover file into the prompt.
#
# Cursor beforeSubmitPrompt (.cursor/hooks/on-prompt.sh) is the cloud-agent
# injection point. The once-per-thread wiring belongs to the cloud-session
# slice; that path should print this script's stdout rather than the file.
#
# stdout is exactly three lines:
#   Active task: ...
#   Next action: ...
#   Branch: ...
set -euo pipefail

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$PROJECT_DIR}"

if [ -f "$PLUGIN_ROOT/scripts/resolve_state_dir.sh" ]; then
  # shellcheck disable=SC1091
  source "$PLUGIN_ROOT/scripts/resolve_state_dir.sh"
elif [ -f "$PROJECT_DIR/scripts/resolve_state_dir.sh" ]; then
  # shellcheck disable=SC1091
  source "$PROJECT_DIR/scripts/resolve_state_dir.sh"
fi

one_line() {
  printf '%s' "${1-}" | tr '\r\n' '  ' | sed 's/[[:space:]]\{1,\}/ /g; s/^ //; s/ $//'
}

field() {
  local key="$1" default="$2" value=""
  if [ -n "${STATE_FILE:-}" ] && [ -f "$STATE_FILE" ] && command -v jq >/dev/null 2>&1; then
    value=$(jq -r --arg k "$key" --arg d "$default" '.[$k] // $d' "$STATE_FILE" 2>/dev/null || printf '%s' "$default")
  else
    value="$default"
  fi
  case "$value" in
    ""|null) value="$default" ;;
  esac
  one_line "$value"
}

TASK=$(field active_task unknown)
NEXT=$(field next_action unknown)

BRANCH=""
if git -C "$PROJECT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  BRANCH=$(git -C "$PROJECT_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || true)
fi
if [ -z "$BRANCH" ] || [ "$BRANCH" = "HEAD" ]; then
  BRANCH=$(field git_branch unknown)
fi
[ -n "$BRANCH" ] && [ "$BRANCH" != "null" ] || BRANCH="unknown"
BRANCH=$(one_line "$BRANCH")

printf 'Active task: %s\nNext action: %s\nBranch: %s\n' "$TASK" "$NEXT" "$BRANCH"
