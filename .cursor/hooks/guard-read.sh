#!/usr/bin/env bash
# .cursor/hooks/guard-read.sh
# Cursor `beforeReadFile` -> deny reads of credential files.
#
# .claude/rules/security.md says "Never read, display, or transmit `.env` files
# or any file containing API keys". On Claude Code that is enforced by the
# `deny: Read(./.env)` rules in .claude/settings.json. Cursor has no equivalent
# permission config, so the rule was documentation only there. This hook is the
# enforcement.
#
# Wired with `failClosed: true`. Current Cursor and Grok Build treat a crash,
# a timeout, a non-zero exit, AND no output as a deny. Silence is not an allow.
# Ordinary files must print {"permission":"allow"}. Invalid JSON also blocks
# the read, so the answer is always one JSON object.
#
# This adapter does not source _common.sh. That bootstrap exits 0 with no
# stdout when GROK_* is set, which is the right bailout for side-effect hooks
# (so Grok Terminal UI does not double-fire them) and the wrong one here: a
# silent exit denies every read. The deferral line is still printed so the
# Terminal UI bailout stays visible; the permission object is the stdout.
set -uo pipefail

if [ -n "${GROK_SESSION_ID:-}${GROK_HOOK_EVENT:-}${GROK_WORKSPACE_ROOT:-}" ]; then
  echo "[cek/cursor] Grok session detected — deferring to .grok/hooks/cek-hooks.json" >&2
fi

INPUT=$(cat 2>/dev/null || true)

emit() {
  # printf, not jq: a missing jq must not turn the allow path into silence.
  printf '%s\n' "$1"
  exit 0
}

# A missing jq, or JSON we cannot read, used to fall through to allow. That
# opens credential files on a host whose hook PATH has no jq. Unknown path
# denies; a parsed ordinary path still allows.
deny_unparsed() {
  emit '{"permission":"deny","user_message":"Blocked by context-engineering-kit: the read path could not be checked, so the read is denied."}'
}
if ! command -v jq >/dev/null 2>&1; then
  deny_unparsed
fi
FILE_PATH=$(printf '%s' "$INPUT" | jq -r '.file_path // ""' 2>/dev/null) || deny_unparsed
if [ -z "$FILE_PATH" ] || [ "$FILE_PATH" = "null" ]; then
  deny_unparsed
fi
BASENAME="${FILE_PATH##*/}"

case "$BASENAME" in
  .env|.env.*|*.env)
    emit '{"permission":"deny","user_message":"Blocked by context-engineering-kit: '"$BASENAME"' is an environment file (.claude/rules/security.md)."}'
    ;;
esac

case "$FILE_PATH" in
  */.aws/credentials|*/.ssh/id_*|*/.netrc|*/.npmrc|*/.pypirc)
    emit '{"permission":"deny","user_message":"Blocked by context-engineering-kit: '"$BASENAME"' holds credentials (.claude/rules/security.md)."}'
    ;;
esac

emit '{"permission":"allow"}'
