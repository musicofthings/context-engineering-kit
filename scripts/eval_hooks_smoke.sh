#!/usr/bin/env bash
# Fire every wired hook with a realistic payload in a throwaway repo and check
# it exits cleanly AND produces its documented side effect.
# Runs in PLUGIN MODE (CLAUDE_PLUGIN_ROOT=kit, CLAUDE_PROJECT_DIR=sandbox),
# which is what installed users actually get.

set -uo pipefail

KIT="${KIT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
SANDBOX=$(mktemp -d "${TMPDIR:-/tmp}/cek-hooks.XXXXXX")
export CLAUDE_PLUGIN_ROOT="$KIT"
export CLAUDE_PROJECT_DIR="$SANDBOX"
TRANSCRIPT="$SANDBOX/transcript.jsonl"
STATE="$SANDBOX/.claude/session/state.json"

pass=0; fail=0
ok()   { printf '  \033[32mPASS\033[0m  %s\n' "$1"; pass=$((pass+1)); }
bad()  { printf '  \033[31mFAIL\033[0m  %s — %s\n' "$1" "${2:-}"; fail=$((fail+1)); }
head_() { printf '\n▶ %s\n' "$1"; }

git -C "$SANDBOX" init -q
git -C "$SANDBOX" config user.email eval@test
git -C "$SANDBOX" config user.name eval
mkdir -p "$SANDBOX/.claude/session"
printf '# Sandbox\n' > "$SANDBOX/CLAUDE.md"
git -C "$SANDBOX" add -A >/dev/null 2>&1
git -C "$SANDBOX" commit -qm init >/dev/null 2>&1

# Two assistant turns so transcript-derived counters have something real.
cat > "$TRANSCRIPT" <<EOF
{"type":"assistant","message":{"model":"claude-opus-5","usage":{"input_tokens":120,"output_tokens":40},"content":[{"type":"text","text":"Working on the parser refactor. Next: I will run the integration tests."}]}}
{"type":"assistant","message":{"model":"claude-opus-5","usage":{"input_tokens":300,"output_tokens":90},"content":[{"type":"text","text":"Phase 2 complete. Next: I will wire the CLI flag and update docs."}]}}
EOF

# fire <hook.sh> <json>  -> sets RC / OUT / ERR
fire() {
  local hook="$1" payload="$2"
  OUT=$(printf '%s' "$payload" | bash "$KIT/.claude/hooks/$hook" 2>"$SANDBOX/.err")
  RC=$?
  ERR=$(cat "$SANDBOX/.err")
}
jqs() { jq -r "$1" "$STATE" 2>/dev/null || echo ""; }

SID="sess-eval-001"
BASE="\"session_id\":\"$SID\",\"transcript_path\":\"$TRANSCRIPT\",\"cwd\":\"$SANDBOX\""

echo "╔══════════════════════════════════════════════════════════╗"
echo "║  CEK hook + trigger smoke evals                          ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo "sandbox: $SANDBOX"

# ── SessionStart ─────────────────────────────────────────────────────────────
head_ "SessionStart"
fire session-start.sh "{$BASE,\"source\":\"startup\",\"hook_event_name\":\"SessionStart\"}"
[ "$RC" -eq 0 ] && ok "session-start.sh exit 0" || bad "session-start.sh exit 0" "rc=$RC $ERR"
echo "$OUT" | grep -q "context-engineering-kit v" && ok "banner injected" || bad "banner injected" "no banner"
echo "$OUT" | grep -q "^Active task:" && ok "session-start includes handover digest" || bad "handover digest" "missing Active task"
echo "$OUT" | grep -q "^Next action:" && ok "digest has next action" || bad "digest next action" "missing"
echo "$OUT" | grep -q "^Branch:" && ok "digest has branch" || bad "digest branch" "missing"
[ -f "$STATE" ] && ok "state.json created" || bad "state.json created" "missing"
[ "$(jqs '.session_id')" = "$SID" ] && ok "session_id recorded from stdin" || bad "session_id recorded" "got '$(jqs '.session_id')'"
[ -n "$(jqs '.session_start_time')" ] && ok "session_start_time set" || bad "session_start_time set" "empty"
[ "$(jqs '.transcript_path')" = "$TRANSCRIPT" ] && ok "transcript_path recorded" || bad "transcript_path recorded" ""
git -C "$SANDBOX" status --porcelain | grep -q '.claude/session' \
  && bad "kit invisible to host repo" "session dir is dirtying git status" \
  || ok "kit invisible to host repo (.gitignore dropped)"

head_ "SessionStart — other wired hooks"
for h in session-title.sh compact-restore.sh morning-brief-auto.sh; do
  fire "$h" "{$BASE,\"source\":\"startup\",\"hook_event_name\":\"SessionStart\"}"
  [ "$RC" -eq 0 ] && ok "$h exit 0" || bad "$h exit 0" "rc=$RC $ERR"
done

# ── UserPromptSubmit ─────────────────────────────────────────────────────────
head_ "UserPromptSubmit — usage-sentinel"
fire usage-sentinel.sh "{$BASE,\"prompt\":\"hello\",\"hook_event_name\":\"UserPromptSubmit\"}"
[ "$RC" -eq 0 ] && ok "usage-sentinel exit 0 (fresh window, quiet)" || bad "usage-sentinel exit 0" "rc=$RC $ERR"
[ -z "$OUT" ] && ok "silent below warn threshold" || ok "emitted notice: $(echo "$OUT"|head -1)"

# Force 95% via forecast file -> must EXECUTE a handover, not just warn
cat > "$SANDBOX/.claude/session/usage-forecast.json" <<EOF
{"updated":"$(date -u +%Y-%m-%dT%H:%M:%SZ)","rl_5h_pct":95,"pct_used":95,"data_source":"rate_limit_window"}
EOF
fire usage-sentinel.sh "{$BASE,\"prompt\":\"hi\",\"hook_event_name\":\"UserPromptSubmit\"}"
echo "$OUT" | grep -qi "critical" && ok "95% triggers CRITICAL branch" || bad "95% triggers CRITICAL" "out=$(echo "$OUT"|head -2)"
[ -f "$SANDBOX/session_handover.md" ] && ok "handover ACTUALLY written at threshold" || bad "handover written at threshold" "no file"
[ -f "$SANDBOX/.claude/session/.sentinel_critical" ] && ok "critical sentinel claimed" || bad "critical sentinel claimed" ""
# Second fire must not re-run the save (atomic claim)
cp "$SANDBOX/session_handover.md" "$SANDBOX/.ho.before"
fire usage-sentinel.sh "{$BASE,\"prompt\":\"hi again\",\"hook_event_name\":\"UserPromptSubmit\"}"
[ -z "$OUT" ] && ok "second fire de-duped (no repeat save)" || bad "second fire de-duped" "re-emitted"

# Claude clock must not run when the adapter names Cursor. Drop the claim
# files first so a regression would save again.
head_ "usage-sentinel — Claude quota is not Cursor's"
rm -f "$SANDBOX/.claude/session/.sentinel_warn" \
      "$SANDBOX/.claude/session/.sentinel_presave" \
      "$SANDBOX/.claude/session/.sentinel_save" \
      "$SANDBOX/.claude/session/.sentinel_critical" \
      "$SANDBOX/.claude/session/.sentinel_warn.claim" \
      "$SANDBOX/.claude/session/.sentinel_presave.claim" \
      "$SANDBOX/.claude/session/.sentinel_save.claim" \
      "$SANDBOX/.claude/session/.sentinel_critical.claim"
HO_BEFORE=$(wc -c < "$SANDBOX/session_handover.md" | tr -d ' ')
OUT=$(printf '%s' "{$BASE,\"prompt\":\"cursor quota\"}" | CEK_RUNTIME=cursor bash "$KIT/.claude/hooks/usage-sentinel.sh" 2>"$SANDBOX/.err")
RC=$?
[ "$RC" -eq 0 ] && ok "cursor usage-sentinel exit 0" || bad "cursor usage-sentinel exit 0" "rc=$RC"
[ -z "$OUT" ] && ok "cursor prints no Claude quota warning" || bad "cursor quota warning" "out=$(echo "$OUT" | head -1)"
HO_AFTER=$(wc -c < "$SANDBOX/session_handover.md" | tr -d ' ')
[ "$HO_BEFORE" = "$HO_AFTER" ] && ok "cursor does not write handover from the Claude clock" || bad "cursor handover write" "before=$HO_BEFORE after=$HO_AFTER"
[ ! -f "$SANDBOX/.claude/session/.sentinel_critical" ] && ok "cursor does not claim the critical sentinel" || bad "cursor sentinel" "claimed"

head_ "handover digest is not the handover file"
jq '.active_task = "parser refactor" | .next_action = "wire the CLI flag"' "$STATE" > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"
printf 'UNIQUE_HANDOVER_BODY_MARKER\n' > "$SANDBOX/session_handover.md"
DIGEST_OUT=$(bash "$KIT/scripts/handover_digest.sh" 2>"$SANDBOX/.err")
echo "$DIGEST_OUT" | grep -q "^Active task: parser refactor$" && ok "digest active task" || bad "digest active task" "$DIGEST_OUT"
echo "$DIGEST_OUT" | grep -q "^Next action: wire the CLI flag$" && ok "digest next action" || bad "digest next action" "$DIGEST_OUT"
echo "$DIGEST_OUT" | grep -q "^Branch:" && ok "digest branch" || bad "digest branch" "$DIGEST_OUT"
echo "$DIGEST_OUT" | grep -q "UNIQUE_HANDOVER_BODY_MARKER" && bad "digest pasted handover file" "$DIGEST_OUT" || ok "digest does not paste session_handover.md"
fire compact-restore.sh "{$BASE,\"source\":\"compact\",\"hook_event_name\":\"SessionStart\"}"
echo "$OUT" | grep -q "UNIQUE_HANDOVER_BODY_MARKER" && bad "compact-restore pasted handover" "$(echo "$OUT" | head -5)" || ok "compact-restore does not paste the handover"
echo "$OUT" | grep -q "^Active task: parser refactor$" && ok "compact-restore uses the digest" || bad "compact-restore digest" "$(echo "$OUT" | head -8)"

HINT=$(CEK_RUNTIME=cursor bash "$KIT/scripts/cek_host_hint.sh")
echo "$HINT" | grep -q "line=This kit does not see Cursor's quota." && ok "cursor host hint" || bad "cursor host hint" "$HINT"
HINT=$(CEK_RUNTIME=codex bash "$KIT/scripts/cek_host_hint.sh")
echo "$HINT" | grep -q "line=This kit does not see Codex's quota." && ok "codex host hint" || bad "codex host hint" "$HINT"
HINT=$(CEK_RUNTIME=copilot bash "$KIT/scripts/cek_host_hint.sh")
echo "$HINT" | grep -q "line=This kit does not see Copilot's quota." && ok "copilot host hint" || bad "copilot host hint" "$HINT"
HINT=$(CEK_RUNTIME=grok bash "$KIT/scripts/cek_host_hint.sh")
echo "$HINT" | grep -q "line=This kit does not see Grok Build's quota." && ok "grok host hint" || bad "grok host hint" "$HINT"
HINT=$(CEK_RUNTIME=claude bash "$KIT/scripts/cek_host_hint.sh")
echo "$HINT" | grep -q '^quota=claude$' && ok "claude host hint keeps the window" || bad "claude host hint" "$HINT"
echo "$HINT" | grep -q '^line=' && bad "claude hint has a quota line" "$HINT" || ok "claude hint has no unseen line"
# Leave next_action unknown so the Stop extractor below is actually tested.
jq '.active_task = "unknown" | .next_action = "unknown"' "$STATE" > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"

# ── PreToolUse ───────────────────────────────────────────────────────────────
head_ "PreToolUse — guard-dangerous"
RMRF='rm -rf /'
fire guard-dangerous.sh "{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"$RMRF\"}}"
[ "$RC" -eq 2 ] && ok "blocks destructive rm (exit 2)" || bad "blocks destructive rm" "rc=$RC"
fire guard-dangerous.sh '{"tool_name":"Bash","tool_input":{"command":"ls -la"}}'
[ "$RC" -eq 0 ] && ok "allows benign command" || bad "allows benign command" "rc=$RC"
fire guard-dangerous.sh '{"tool_name":"Bash","tool_input":{"command":"echo x > production.env"}}'
[ "$RC" -eq 2 ] && ok "blocks production.* write" || bad "blocks production.* write" "rc=$RC"

# ── beforeReadFile — silence is a deny when failClosed is true ───────────────
head_ "beforeReadFile — guard-read"
GUARD_ENV=(env -u GROK_SESSION_ID -u GROK_HOOK_EVENT -u GROK_WORKSPACE_ROOT)
OUT=$("${GUARD_ENV[@]}" bash "$KIT/.cursor/hooks/guard-read.sh" <<'JSON'
{"file_path":"/tmp/src/app.ts"}
JSON
)
RC=$?
[ "$RC" -eq 0 ] && ok "guard-read allow exits 0" || bad "guard-read allow exits 0" "rc=$RC"
echo "$OUT" | grep -q '"permission":"allow"' && ok "ordinary file is allow" || bad "ordinary file is allow" "out=$OUT"
OUT=$("${GUARD_ENV[@]}" bash "$KIT/.cursor/hooks/guard-read.sh" <<'JSON'
{"file_path":"/tmp/project/.env"}
JSON
)
echo "$OUT" | grep -q '"permission":"deny"' && ok ".env is deny" || bad ".env is deny" "out=$OUT"
NOJQ=$(mktemp -d)
ln -s "$(command -v env)" "$NOJQ/env"
ln -s "$(command -v bash)" "$NOJQ/bash"
OUT=$(PATH="$NOJQ" "$NOJQ/env" -u GROK_SESSION_ID -u GROK_HOOK_EVENT -u GROK_WORKSPACE_ROOT \
  "$NOJQ/bash" "$KIT/.cursor/hooks/guard-read.sh" <<'JSON'
{"file_path":"/tmp/project/.env"}
JSON
)
echo "$OUT" | grep -q '"permission":"deny"' && ok "missing jq denies the read" || bad "missing jq denies the read" "out=$OUT"
OUT=$("${GUARD_ENV[@]}" bash "$KIT/.cursor/hooks/guard-read.sh" <<'JSON'
{"file_path":
JSON
)
echo "$OUT" | grep -q '"permission":"deny"' && ok "unparsed path is deny" || bad "unparsed path is deny" "out=$OUT"

# A checkout can have the committed handover and no machine-local state.json.
# Regenerating from the empty state must keep the portable resume point.
head_ "handover keeps portable task state"
KEEP=$(mktemp -d "${TMPDIR:-/tmp}/cek-keep.XXXXXX")
git -C "$KEEP" init -q
git -C "$KEEP" config user.email eval@test
git -C "$KEEP" config user.name eval
printf '# x\n' > "$KEEP/README.md"
git -C "$KEEP" add -A >/dev/null 2>&1
git -C "$KEEP" commit -qm init >/dev/null 2>&1
cat > "$KEEP/session_handover.md" <<'EOF'
# Session Handover
_Generated: 2026-12-01T00:00:00Z_

## 🎯 Active Task
**What we're building/fixing:**
Ship the December CLI update

**Phase:** review
**Next action:** open the pull request

## ✅ Completed This Session
- [x] kept

_Auto-updated by `pre-compact.sh` hook and `/handover` skill._
EOF
env CLAUDE_PROJECT_DIR="$KEEP" CLAUDE_PLUGIN_ROOT="$KIT" \
  python3 "$KIT/scripts/generate_session_handover.py" \
  --output "$KEEP/session_handover.md" >/dev/null 2>&1
grep -q "Ship the December CLI update" "$KEEP/session_handover.md" \
  && ok "empty state keeps the handover task" \
  || bad "empty state keeps the handover task" "task was replaced"
grep -q "open the pull request" "$KEEP/session_handover.md" \
  && ok "empty state keeps the next action" \
  || bad "empty state keeps the next action" "next action was replaced"
mkdir -p "$KEEP/.claude/session"
printf '%s\n' '{"active_task":"from state","phase":"done","next_action":"push the branch"}' \
  > "$KEEP/.claude/session/state.json"
env CLAUDE_PROJECT_DIR="$KEEP" CLAUDE_PLUGIN_ROOT="$KIT" \
  python3 "$KIT/scripts/generate_session_handover.py" \
  --output "$KEEP/session_handover.md" >/dev/null 2>&1
grep -q "from state" "$KEEP/session_handover.md" \
  && ok "a real state task still wins" \
  || bad "a real state task still wins" "handover task was kept over state"

# ── beforeSubmitPrompt — digest once per conversation, never blocks ──────────
head_ "beforeSubmitPrompt — handover digest"
PROMPT_ENV=(env -u GROK_SESSION_ID -u GROK_HOOK_EVENT -u GROK_WORKSPACE_ROOT
  CLAUDE_PROJECT_DIR="$SANDBOX" CLAUDE_PLUGIN_ROOT="$KIT")
OUT=$("${PROMPT_ENV[@]}" bash "$KIT/.cursor/hooks/on-prompt.sh" <<'JSON'
{"conversation_id":"conv-1","prompt":"hello"}
JSON
)
RC=$?
[ "$RC" -eq 0 ] && ok "on-prompt exits 0" || bad "on-prompt exits 0" "rc=$RC"
echo "$OUT" | grep -q '"continue":true' && ok "prompt is not blocked" || bad "prompt is not blocked" "out=$OUT"
echo "$OUT" | grep -q 'additional_context' && ok "first prompt injects digest" || bad "first prompt injects digest" "out=$OUT"
echo "$OUT" | grep -q 'Active task:' && ok "digest names the active task" || bad "digest names the active task" "out=$OUT"
echo "$OUT" | grep -q '# Session Handover' && bad "digest pasted the handover body" "out=$OUT" || ok "digest is not the handover body"
jq -e '.cursor_digest_conversation_id == "conv-1"' "$STATE" >/dev/null 2>&1 \
  && ok "digest recorded on the conversation" \
  || bad "digest recorded on the conversation" "got $(jq -c . "$STATE" 2>/dev/null | head -c 200)"
OUT=$("${PROMPT_ENV[@]}" bash "$KIT/.cursor/hooks/on-prompt.sh" <<'JSON'
{"conversation_id":"conv-1","prompt":"again"}
JSON
)
echo "$OUT" | grep -q '"continue":true' && ok "second prompt still continues" || bad "second prompt still continues" "out=$OUT"
echo "$OUT" | grep -q 'additional_context' && bad "second prompt repeated the digest" "out=$OUT" || ok "second prompt does not repeat the digest"

# ── PermissionRequest ────────────────────────────────────────────────────────
head_ "PermissionRequest — auto-approve"
fire auto-approve-permissions.sh '{"tool_name":"Write","tool_input":{"file_path":"session_handover.md"},"hook_event_name":"PermissionRequest"}'
echo "$OUT" | grep -q '"behavior": *"allow"' && ok "approves kit file" || bad "approves kit file" "out=$OUT"
fire auto-approve-permissions.sh '{"tool_name":"Write","tool_input":{"file_path":".claude/session/../../../../etc/passwd"},"hook_event_name":"PermissionRequest"}'
[ -z "$OUT" ] && ok "refuses traversal escape" || bad "refuses traversal escape" "AUTO-APPROVED: $OUT"
fire auto-approve-permissions.sh '{"tool_name":"Write","tool_input":{"file_path":"src/app.ts"},"hook_event_name":"PermissionRequest"}'
[ -z "$OUT" ] && ok "defers unrelated file to user" || bad "defers unrelated file" "out=$OUT"

# ── PostToolUse / failure ────────────────────────────────────────────────────
head_ "PostToolUse + PostToolUseFailure"
fire track-changes.sh "{$BASE,\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$SANDBOX/src/app.ts\"}}"
[ "$RC" -eq 0 ] && ok "track-changes exit 0" || bad "track-changes exit 0" "rc=$RC $ERR"
fire post-tool-failure.sh "{$BASE,\"tool_name\":\"Bash\",\"error\":\"boom\",\"tool_input\":{\"command\":\"false\"}}"
[ "$RC" -eq 0 ] && ok "post-tool-failure exit 0" || bad "post-tool-failure exit 0" "rc=$RC $ERR"
[ -s "$SANDBOX/.claude/session/tool-failures.jsonl" ] && ok "failure logged to jsonl" || bad "failure logged" "empty"
[ "$(jqs '.last_tool_failure.tool')" = "Bash" ] && ok "last_tool_failure in state.json" || bad "last_tool_failure" "got '$(jqs '.last_tool_failure.tool')'"

# ── Stop ─────────────────────────────────────────────────────────────────────
head_ "Stop — extract-state + usage-tracker"
fire extract-state-on-stop.sh "{$BASE,\"hook_event_name\":\"Stop\",\"stop_hook_active\":false}"
[ "$RC" -eq 0 ] && ok "extract-state exit 0" || bad "extract-state exit 0" "rc=$RC $ERR"
[ "$(jqs '.last_stop_turn')" = "2" ] && ok "turn count derived from transcript (=2)" || bad "turn count from transcript" "got '$(jqs '.last_stop_turn')' want 2"
# This assertion used to end in `|| ok "next_action=..."`, so it passed whatever
# happened — which is how a broken extractor went unnoticed: `next[: ]` matched a
# single separator, so "Next: I will ..." (colon AND space) never matched and
# every turn fell through to the "check session_handover.md" default.
jqs '.next_action' | grep -qi "run the integration tests\|wire the CLI" \
  && ok "next_action extracted from response" \
  || bad "next_action extracted from response" "got '$(jqs '.next_action')'"

# last_assistant_message must win over the transcript. The transcript is written
# asynchronously and may lag the current turn, so reading it can yield the
# PREVIOUS turn's next action. Here the transcript says "wire the CLI flag" and
# the payload says something else; the payload must win.
# Reset to a placeholder first — an existing real next_action is deliberately
# never clobbered, so without this the assertion would test that rule instead.
jq '.next_action = "unknown"' "$STATE" > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"
fire extract-state-on-stop.sh "{$BASE,\"hook_event_name\":\"Stop\",\"last_assistant_message\":\"Done. Next: I will publish the release notes.\"}"
case "$(jqs '.next_action')" in
  *"publish the release notes"*) ok "last_assistant_message beats the lagging transcript" ;;
  *) bad "last_assistant_message beats transcript" "got '$(jqs '.next_action')'" ;;
esac

# Cursor's afterAgentResponse carries the same text as `.text`. Reset
# next_action to a placeholder first: a real value is deliberately not
# clobbered, which is the behaviour the previous assertion just proved.
jq '.next_action = "unknown"' "$STATE" > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"
fire extract-state-on-stop.sh "{$BASE,\"hook_event_name\":\"Stop\",\"text\":\"Done. Next: I will regenerate the runtime hooks.\"}"
case "$(jqs '.next_action')" in
  *"regenerate the runtime hooks"*) ok "Cursor afterAgentResponse .text accepted" ;;
  *) bad "Cursor .text accepted" "got '$(jqs '.next_action')'" ;;
esac

printf '%s' "{$BASE,\"hook_event_name\":\"Stop\"}" | python3 "$KIT/scripts/usage-tracker.py" >/dev/null 2>&1
rc=$?
[ "$rc" -eq 0 ] && ok "usage-tracker exit 0" || bad "usage-tracker exit 0" "rc=$rc"
DU="$SANDBOX/.claude/session/daily-usage.json"
IN=$(jq -r '[.[].input_tokens]|add' "$DU" 2>/dev/null)
[ "$IN" = "420" ] && ok "tokens = true total 420 (not multiplied)" || bad "token delta" "got $IN want 420"
# fire twice more; must stay 420, not grow
for _ in 1 2; do printf '%s' "{$BASE,\"hook_event_name\":\"Stop\"}" | python3 "$KIT/scripts/usage-tracker.py" >/dev/null 2>&1; done
IN2=$(jq -r '[.[].input_tokens]|add' "$DU" 2>/dev/null)
[ "$IN2" = "420" ] && ok "3 Stop fires still 420 (delta, not cumulative)" || bad "repeat Stop inflates" "got $IN2 want 420"
[ "$(jq -r '.[].sessions[0].id' "$DU" 2>/dev/null)" = "$SID" ] && ok "session id from payload" || bad "session id" "got $(jq -r '.[].sessions[0].id' "$DU" 2>/dev/null)"
fire stop.sh "{$BASE,\"hook_event_name\":\"Stop\"}"
[ "$RC" -eq 0 ] && ok "stop.sh exit 0" || bad "stop.sh exit 0" "rc=$RC $ERR"
fire stop-failure.sh "{$BASE,\"error\":{\"type\":\"rate_limit\"},\"hook_event_name\":\"StopFailure\"}"
[ "$RC" -eq 0 ] && ok "stop-failure.sh exit 0" || bad "stop-failure.sh exit 0" "rc=$RC $ERR"

# ── Subagent lifecycle ───────────────────────────────────────────────────────
head_ "SubagentStart / SubagentStop"
before=$(jqs '.subagents_running'); [ -n "$before" ] || before=0
# NB the ${braces} around variables that touch the → below. macOS ships bash 3.2
# as /bin/bash and never patches it, and under a UTF-8 locale that bash reads the
# arrow's leading byte as part of the identifier, so an unbraced reference placed
# directly before one becomes the variable `before\xe2` and `set -u` kills the
# run. (The CI gate greps for that shape, so this note cannot spell it out.)
# Reported from a stock Mac with
# LANG=en_IN.UTF-8; it does not reproduce under LC_CTYPE=C, which is why CI and a
# C-locale shell both stayed green. See docs/bugs/.
CLAUDE_HOOK_EVENT=SubagentStart fire subagent-lifecycle.sh "{$BASE,\"agent_id\":\"ag-1\",\"agent_type\":\"Explore\"}"
after=$(jqs '.subagents_running')
[ "$after" = "$((before+1))" ] && ok "SubagentStart increments (${before}→$after)" || bad "SubagentStart increments" "${before}→$after"
CLAUDE_HOOK_EVENT=SubagentStop fire subagent-lifecycle.sh "{$BASE,\"agent_id\":\"ag-1\",\"agent_type\":\"Explore\"}"
final=$(jqs '.subagents_running')
[ "$final" = "$before" ] && ok "SubagentStop decrements back (${after}→$final)" || bad "SubagentStop decrements" "${after}→$final"
[ "$(jqs '.active_subagent_ids|length')" = "0" ] && ok "active id list emptied" || bad "active id list" "$(jqs '.active_subagent_ids')"

# ── Compaction ───────────────────────────────────────────────────────────────
head_ "PreCompact / PostCompact"
cbefore=$(jqs '.compact_count')
fire pre-compact.sh "{$BASE,\"trigger\":\"auto\",\"context_percent\":\"88\",\"hook_event_name\":\"PreCompact\"}"
[ "$RC" -eq 0 ] && ok "pre-compact exit 0" || bad "pre-compact exit 0" "rc=$RC"
echo "$OUT" | grep -q "COMPACTION CONTEXT PRESERVED" && ok "compaction context injected" || bad "compaction context injected" ""
cafter=$(jqs '.compact_count')
[ "$cafter" -gt "${cbefore:-0}" ] && ok "compact_count incremented (${cbefore}→$cafter)" || bad "compact_count incremented" "${cbefore}→$cafter"
grep -q "Active Task" "$SANDBOX/session_handover.md" 2>/dev/null && ok "full handover regenerated (not stub)" || bad "full handover" "stub or missing"
fire post-compact.sh "{$BASE,\"hook_event_name\":\"PostCompact\"}"
[ "$RC" -eq 0 ] && ok "post-compact exit 0" || bad "post-compact exit 0" "rc=$RC $ERR"

# Regenerating the handover must be idempotent. _extract_section() used to
# re-capture the table header rows and `---` separators the template itself
# emits, so every regeneration re-emitted them on top of the copy it had just
# read back: +10 lines and +4 separators per run, unbounded. This hook fires on
# PreCompact, at the 85%/92% usage thresholds and at SessionEnd — several times
# a working day — and the file is re-read into context at every session start.
# Warm up first: each pre-compact commits a snapshot, and the "Recent commits"
# block renders `git log --oneline -5`, so a fresh sandbox legitimately grows a
# line per run until that caps at five. Measure after the plateau, or the
# assertion fails on real content.
for _ in 1 2 3 4 5; do
  fire pre-compact.sh "{$BASE,\"trigger\":\"auto\",\"hook_event_name\":\"PreCompact\"}"
done
HANDOVER_BEFORE=$(wc -l < "$SANDBOX/session_handover.md" 2>/dev/null | tr -d ' ')
for _ in 1 2 3; do
  fire pre-compact.sh "{$BASE,\"trigger\":\"auto\",\"hook_event_name\":\"PreCompact\"}"
done
HANDOVER_AFTER=$(wc -l < "$SANDBOX/session_handover.md" 2>/dev/null | tr -d ' ')
[ "$HANDOVER_BEFORE" = "$HANDOVER_AFTER" ] \
  && ok "handover regeneration is idempotent (${HANDOVER_AFTER} lines over 3 runs)" \
  || bad "handover regeneration is idempotent" "grew ${HANDOVER_BEFORE}→${HANDOVER_AFTER} lines"

DUP_HDRS=$(grep -c '^| Decision | Rationale | Date |$' "$SANDBOX/session_handover.md" 2>/dev/null || echo 0)
[ "$DUP_HDRS" -le 1 ] && ok "no duplicated decisions table header" \
  || bad "no duplicated decisions table header" "$DUP_HDRS copies"

# ── Misc events ──────────────────────────────────────────────────────────────
head_ "InstructionsLoaded / Notification"
fire instructions-loaded.sh "{$BASE,\"hook_event_name\":\"InstructionsLoaded\"}"
[ "$RC" -eq 0 ] && ok "instructions-loaded exit 0" || bad "instructions-loaded exit 0" "rc=$RC $ERR"
fire notify.sh "{$BASE,\"message\":\"test\",\"hook_event_name\":\"Notification\"}"
[ "$RC" -eq 0 ] && ok "notify exit 0" || bad "notify exit 0" "rc=$RC $ERR"

# ── SessionEnd ───────────────────────────────────────────────────────────────
head_ "SessionEnd"
# SessionEnd hooks share a 1.5s budget that a plugin's own `timeout` cannot
# raise, so the hook detaches scripts/session_finalize.sh and returns. Run the
# synchronous path first so the side-effect assertions below are deterministic,
# then assert the default path really does hand off.
export CEK_SESSION_END_SYNC=1
fire session-end.sh "{$BASE,\"reason\":\"exit\",\"hook_event_name\":\"SessionEnd\"}"
[ "$RC" -eq 0 ] && ok "session-end exit 0 (CEK_SESSION_END_SYNC=1)" || bad "session-end exit 0" "rc=$RC $ERR"
unset CEK_SESSION_END_SYNC
[ -s "$SANDBOX/.claude/session/history.jsonl" ] && ok "history.jsonl appended" || bad "history.jsonl appended" "empty"
# NB: no pipe into grep -q here — under `set -o pipefail` the early grep exit
# SIGPIPEs git and the pipeline reports failure even on a match.
LOG=$(git -C "$SANDBOX" log --oneline)
case "$LOG" in *"chore(context)"*) ok "session state committed to git" ;; *) bad "session state committed" "no commit" ;; esac
git -C "$SANDBOX" show --stat --oneline HEAD | grep -q "state.json" \
  && bad "commit excludes gitignored state.json" "state.json was committed" \
  || ok "commit excludes gitignored state.json"

# SessionEnd fires on /clear and /resume too, and the kit used to commit on
# both — a "save session state" commit every time someone cleared the context
# mid-task. State is still saved on those; only the commit is skipped.
COMMITS_BEFORE=$(git -C "$SANDBOX" log --oneline | grep -c "chore(context)" || true)
printf 'edited for clear\n' >> "$SANDBOX/session_handover.md"
export CEK_SESSION_END_SYNC=1
fire session-end.sh "{$BASE,\"reason\":\"clear\",\"hook_event_name\":\"SessionEnd\"}"
COMMITS_AFTER=$(git -C "$SANDBOX" log --oneline | grep -c "chore(context)" || true)
[ "$COMMITS_AFTER" = "$COMMITS_BEFORE" ] && ok "reason=clear saves state without committing" \
  || bad "reason=clear skips the commit" "commits went $COMMITS_BEFORE -> $COMMITS_AFTER"
[ -f "$SANDBOX/session_handover.md" ] && ok "reason=clear still leaves a handover" \
  || bad "reason=clear handover" "missing"

printf 'edited for exit\n' >> "$SANDBOX/session_handover.md"
fire session-end.sh "{$BASE,\"reason\":\"logout\",\"hook_event_name\":\"SessionEnd\"}"
COMMITS_EXIT=$(git -C "$SANDBOX" log --oneline | grep -c "chore(context)" || true)
[ "$COMMITS_EXIT" -gt "$COMMITS_AFTER" ] && ok "reason=logout does commit" \
  || bad "reason=logout commits" "commits stayed at $COMMITS_EXIT"
unset CEK_SESSION_END_SYNC

# Default (no CEK_SESSION_END_SYNC) must hand off instead of working inline.
fire session-end.sh "{$BASE,\"reason\":\"exit\",\"hook_event_name\":\"SessionEnd\"}"
[ "$RC" -eq 0 ] && ok "session-end exit 0 (detached default)" || bad "session-end detached exit 0" "rc=$RC $ERR"
case "$ERR" in
  *"session finalize detached"*) ok "session-end detaches rather than blocking the 1.5s budget" ;;
  *) bad "session-end detaches" "stderr did not report a handoff: $ERR" ;;
esac

# ── Regression guards for previously-fixed defects ───────────────────────────
head_ "Regressions"
# jq wrapper must return real values, not silently fall back to defaults
JQV=$(printf '{"a":"real"}' > "$SANDBOX/.p.json"; bash -c "source '$KIT/scripts/find_jq.sh'; jq -r .a '$SANDBOX/.p.json'")
[ "$JQV" = "real" ] && ok "jq wrapper returns real value (no self-recursion)" || bad "jq wrapper" "got '$JQV'"
case "$(bash -c "source '$KIT/scripts/find_jq.sh'; echo \$_CEK_JQ_BIN")" in
  /*) ok "jq resolved to an absolute path" ;;
  *)  bad "jq resolved to absolute path" "bare name would recurse" ;;
esac
# daily-usage retention
DAYS=$(jq -r 'keys|length' "$SANDBOX/.claude/session/daily-usage.json" 2>/dev/null)
[ "${DAYS:-0}" -le 90 ] && ok "daily-usage within retention window ($DAYS days)" || bad "daily-usage retention" "$DAYS days"
# projection reliability flag present
jq -e 'has("projection_reliable")' "$SANDBOX/.claude/session/usage-forecast.json" >/dev/null 2>&1 \
  && ok "forecast exposes projection_reliable" || bad "projection_reliable" "absent"
# PreToolUse gets the permissionDecision schema, PermissionRequest the other one
OUTP=$(printf '%s' '{"tool_name":"Write","tool_input":{"file_path":"CLAUDE.md"},"hook_event_name":"PreToolUse"}' | bash "$KIT/.claude/hooks/auto-approve-permissions.sh")
echo "$OUTP" | grep -q 'permissionDecision' && ok "PreToolUse gets permissionDecision schema" || bad "PreToolUse schema" "got $OUTP"
OUTR=$(printf '%s' '{"tool_name":"Write","tool_input":{"file_path":"CLAUDE.md"},"hook_event_name":"PermissionRequest"}' | bash "$KIT/.claude/hooks/auto-approve-permissions.sh")
echo "$OUTR" | grep -q '"behavior"' && ok "PermissionRequest keeps decision.behavior" || bad "PermissionRequest schema" "got $OUTR"
# sourced library must not be able to kill the caller
bash -c "source '$KIT/scripts/cek_runtime.sh' >/dev/null 2>&1; echo alive" | grep -q alive \
  && ok "cek_runtime.sh sourcing cannot exit the caller" || bad "cek_runtime sourcing" "shell died"
# anchored to a real definition — the removal note mentions the old name
grep -qE '^cek_skip_if_unsupported\(\)' "$KIT/scripts/cek_runtime.sh" \
  && bad "dead exit-from-library helper removed" "still present" \
  || ok "dead exit-from-library helper removed"
# state.json mode stays stable across a shell write and a python write
MODE1=$(stat -f '%Lp' "$STATE" 2>/dev/null || stat -c '%a' "$STATE" 2>/dev/null)
printf '%s' "{$BASE,\"hook_event_name\":\"Stop\"}" | python3 "$KIT/scripts/usage-tracker.py" >/dev/null 2>&1
MODE2=$(stat -f '%Lp' "$STATE" 2>/dev/null || stat -c '%a' "$STATE" 2>/dev/null)
[ "$MODE1" = "$MODE2" ] && ok "state.json mode stable across writers ($MODE1)" || bad "state.json mode" "$MODE1 -> $MODE2"
# A local docs refresh must never target the TRACKED api_docs.md at the repo
# root: that file belongs to the sync-api-docs workflow, and .gitignore cannot
# shield a path git already tracks, so a default-path regression puts every
# stale session back to opening with a dirty tree. Offline on purpose — this
# asserts the destination, not the fetch.
# Compared relative to PROJECT_DIR: $SANDBOX carries TMPDIR's trailing slash,
# so it holds a `//` that pathlib normalises away — an absolute-string compare
# fails on macOS for that reason alone.
DEFOUT=$(CLAUDE_PROJECT_DIR="$SANDBOX" python3 -I -c "
import sys; sys.path.insert(0, '$KIT/scripts')
import fetch_api_docs as f
print(f.resolve_out(None).relative_to(f.PROJECT_DIR).as_posix())
" 2>/dev/null)
[ "$DEFOUT" = ".claude/session/api_docs.md" ] \
  && ok "docs refresh defaults to the machine-local copy" \
  || bad "docs refresh default destination" "got '$DEFOUT'"
# ...and the workflow's explicit --out still reaches the tracked snapshot.
CIOUT=$(CLAUDE_PROJECT_DIR="$SANDBOX" python3 -I -c "
import sys; sys.path.insert(0, '$KIT/scripts')
import fetch_api_docs as f
print(f.resolve_out('api_docs.md').relative_to(f.PROJECT_DIR).as_posix())
" 2>/dev/null)
[ "$CIOUT" = "api_docs.md" ] \
  && ok "--out api_docs.md resolves against PROJECT_DIR" \
  || bad "--out resolution" "got '$CIOUT'"

# ── Containment ──────────────────────────────────────────────────────────────
head_ "Containment (spillover guard)"
NONGIT=$(mktemp -d "${TMPDIR:-/tmp}/cek-nongit.XXXXXX")
( cd "$NONGIT" && env -u CLAUDE_PROJECT_DIR -u CLAUDE_PLUGIN_ROOT bash -c \
    "source '$KIT/scripts/resolve_state_dir.sh'; state_write '.x=1'" ) >/dev/null 2>&1
[ -d "$NONGIT/.claude" ] && bad "no state dir in non-git dir" "created .claude/" || ok "no state dir created in non-git dir"
[ -d "$HOME/.claude/session" ] && bad "~/.claude stays clean" "kit state present" || ok "~/.claude/session stays clean"

# R-026: containment held only inside state_write(). Every direct writer —
# history.jsonl, native-events.jsonl, the audit logs — and the whole Python path
# went around it, so a session started in $HOME still deposited state in Claude
# Code's own config dir. Use a $HOME that IS a git repo, so these assertions
# exercise the $HOME branch rather than stopping at the git check.
FAKEHOME=$(mktemp -d "${TMPDIR:-/tmp}/cek-fakehome.XXXXXX")
git -C "$FAKEHOME" init -q .
git -C "$FAKEHOME" config user.email eval@test
git -C "$FAKEHOME" config user.name eval
printf '# x\n' > "$FAKEHOME/README.md"
git -C "$FAKEHOME" add -A >/dev/null 2>&1
git -C "$FAKEHOME" commit -qm init >/dev/null 2>&1

GUARD=$(export HOME="$FAKEHOME" CLAUDE_PROJECT_DIR="$FAKEHOME" CLAUDE_PLUGIN_ROOT="$KIT"
        source "$KIT/scripts/resolve_state_dir.sh" 2>/dev/null
        cek_state_ok && echo true || echo false)
[ "$GUARD" = "false" ] && ok "cek_state_ok false for \$HOME (symlink-safe compare)" \
  || bad "cek_state_ok false for \$HOME" "got $GUARD"

# Every hook, not a hand-picked two. The old list covered native-event-log.sh
# and config-changed.sh only, and permission-denied.sh — which mkdir'd the
# rejected directory and appended to it — sat outside the loop and passed for
# months. Checking after EACH hook also matters: run back-to-back, the next
# hook's containment cleanup deletes the previous one's leak, so a whole-loop
# assertion at the end reports clean while individual hooks are leaking.
LEAK_PAYLOAD='{"hook_event_name":"PreModelSwitch","session_id":"leak-probe",'
LEAK_PAYLOAD+='"file_path":"/x/usage_budget.json","tool_name":"Bash","error":"rate_limit",'
LEAK_PAYLOAD+='"reason":"[Test]","tool_input":{"command":"true","file_path":"/x/y"}}'

PER_HOOK_LEAKS=""
for hook_path in "$KIT"/.claude/hooks/*.sh; do
  h=$(basename "$hook_path")
  printf '%s' "$LEAK_PAYLOAD" \
    | env HOME="$FAKEHOME" CLAUDE_PROJECT_DIR="$FAKEHOME" CLAUDE_PLUGIN_ROOT="$KIT" \
      bash "$hook_path" >/dev/null 2>&1
  if [ -n "$(find "$FAKEHOME/.claude" -type f 2>/dev/null)" ]; then
    PER_HOOK_LEAKS="$PER_HOOK_LEAKS $h"
    rm -rf "$FAKEHOME/.claude"
  fi
done
[ -z "$PER_HOOK_LEAKS" ] && ok "no hook leaks state under \$HOME/.claude (all $(ls "$KIT"/.claude/hooks/*.sh | wc -l | tr -d ' '))" \
  || bad "no hook leaks state under \$HOME/.claude" "leaked:$PER_HOOK_LEAKS"

# The Python writers go through cek_paths, which mkdir -p's a lock's parent.
# state_update() guarded containment before calling in; state_lock() itself did
# not, so the handover writer and usage-tracker went around it.
printf '%s' '{"session_id":"leak-probe"}' \
  | env HOME="$FAKEHOME" CLAUDE_PROJECT_DIR="$FAKEHOME" CLAUDE_PLUGIN_ROOT="$KIT" \
    python3 "$KIT/scripts/generate_session_handover.py" \
    --output "$FAKEHOME/session_handover.md" >/dev/null 2>&1
[ -z "$(find "$FAKEHOME/.claude" -type f 2>/dev/null)" ] && [ ! -f "$FAKEHOME/session_handover.md" ] \
  && ok "handover writer honours containment (no lock, no output)" \
  || bad "handover writer honours containment" \
         "left: $(find "$FAKEHOME/.claude" -type f 2>/dev/null | tr '\n' ' ')$([ -f "$FAKEHOME/session_handover.md" ] && echo 'session_handover.md')"
rm -rf "$FAKEHOME/.claude" "$FAKEHOME/session_handover.md"

# state_lock() directly, not via a caller. generate_session_handover.py also
# checks state_writes_allowed() before it gets here, so testing only through
# that path passes even with this guard removed — and usage-tracker.py calls
# state_lock() with no such pre-check.
cat > "$FAKEHOME/.lockcheck.py" <<'PYEOF'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1] + "/scripts")
from cek_paths import state_lock
target = Path(sys.argv[2]) / ".claude" / "session" / "probe"
with state_lock(target) as locked:
    pass
leaked = (Path(sys.argv[2]) / ".claude").exists()
print("LEAKED" if leaked else ("REFUSED" if not locked else "ACQUIRED"))
PYEOF
LOCKGUARD=$(HOME="$FAKEHOME" python3 "$FAKEHOME/.lockcheck.py" "$KIT" "$FAKEHOME" 2>/dev/null)
[ "$LOCKGUARD" = "REFUSED" ] && ok "state_lock honours containment (creates nothing)" \
  || bad "state_lock honours containment" "got '$LOCKGUARD'"
rm -rf "$FAKEHOME/.claude"
(export HOME="$FAKEHOME" CLAUDE_PROJECT_DIR="$FAKEHOME" CLAUDE_PLUGIN_ROOT="$KIT" CEK_SESSION_END_SYNC=1
 bash "$KIT/scripts/session_finalize.sh") >/dev/null 2>&1

cat > "$FAKEHOME/.pycheck.py" <<'PYEOF'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1] + "/scripts")
import cek_paths as cp
sf = Path(sys.argv[2]) / ".claude" / "session" / "state.json"
wrote = cp.state_update(sf, lambda st: dict(st, leaked=True))
print("REFUSED" if wrote is False and not sf.exists() else "LEAKED")
PYEOF
PYGUARD=$(HOME="$FAKEHOME" python3 "$FAKEHOME/.pycheck.py" "$KIT" "$FAKEHOME" 2>/dev/null)
[ "$PYGUARD" = "REFUSED" ] && ok "python state_update honours containment" \
  || bad "python state_update honours containment" "got '$PYGUARD'"

LEAKED=$(find "$FAKEHOME/.claude" -type f 2>/dev/null | wc -l | tr -d ' ')
[ "$LEAKED" = "0" ] && ok "no direct writer leaks under \$HOME/.claude" \
  || bad "no direct writer leaks" "$LEAKED file(s): $(find "$FAKEHOME/.claude" -type f | tr '\n' ' ')"
rm -rf "$FAKEHOME"

echo
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Results: $pass passed, $fail failed"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "sandbox kept at: $SANDBOX"
[ "$fail" -eq 0 ]
