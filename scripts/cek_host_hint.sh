#!/usr/bin/env bash
# scripts/cek_host_hint.sh
#
# Host hint for skills and for the usage sentinel.
#
# Prints:
#   host=<id>
#   quota=claude|unseen
#   line=This kit does not see <Product>'s quota.   (only when quota=unseen)
#
# quota=claude means the Claude Pro/Max window and ccusage are real signals.
# quota=unseen means this kit does not see that product's quota. Do not invent
# a 5-hour window for it.
#
# CEK_RUNTIME, when set by an adapter, wins. Otherwise the script sniffs the
# host's own environment so a skill can run it from a normal shell.
# CEK_HOST_HINT_STRICT=1 skips the sniff and trusts only CEK_RUNTIME. The
# usage sentinel uses that so a developer shell that happens to export
# CURSOR_AGENT does not silence the Claude clock under test.
set -euo pipefail

host="${CEK_RUNTIME:-}"

if [ "${CEK_HOST_HINT_STRICT:-}" = "1" ]; then
  if [ -z "$host" ]; then
    host="unknown"
  fi
elif [ -z "$host" ] || [ "$host" = "unknown" ]; then
  if [ -n "${GROK_SESSION_ID:-}${GROK_HOME:-}${GROK_WORKSPACE_ROOT:-}${XAI_SESSION_ID:-}" ]; then
    host="grok"
  elif [ -n "${COPILOT_AGENT:-}${GITHUB_COPILOT_AGENT:-}${COPILOT_TRACKING_ID:-}" ]; then
    host="copilot"
  elif [ -n "${CODEX_HOME:-}${CODEX_THREAD_ID:-}" ]; then
    host="codex"
  elif [ -n "${CURSOR_TRACE_ID:-}${CURSOR_SESSION_ID:-}${CURSOR_AGENT:-}${CURSOR_CONVERSATION_ID:-}" ]; then
    host="cursor"
  elif [ -n "${ANTIGRAVITY_AGENT_ID:-}${ANTIGRAVITY_CONVERSATION_ID:-}" ]; then
    host="antigravity"
  elif [ -n "${OPENCODE_SESSION_ID:-}" ]; then
    host="opencode"
  elif [ -n "${CLAUDE_CODE_ENTRYPOINT:-}${CLAUDECODE:-}" ]; then
    host="claude"
  else
    host="unknown"
  fi
fi

quota="claude"
product=""
case "$host" in
  cursor)      quota="unseen"; product="Cursor" ;;
  codex)       quota="unseen"; product="Codex" ;;
  copilot)     quota="unseen"; product="Copilot" ;;
  grok)        quota="unseen"; product="Grok Build" ;;
  antigravity) quota="unseen"; product="Antigravity" ;;
  opencode)    quota="unseen"; product="OpenCode" ;;
  *)           quota="claude" ;;
esac

printf 'host=%s\n' "$host"
printf 'quota=%s\n' "$quota"
if [ "$quota" = "unseen" ]; then
  printf "line=This kit does not see %s's quota.\n" "$product"
fi
