#!/usr/bin/env bash
# scripts/check_sync.sh
#
# Verifies single-source hook/skill wiring and Phase C portable runtime wiring.
#
#   skills/ and agents/ are the ONLY copies (.claude/ duplicates must not return)
#   .claude/settings.json declares NO hooks (hooks/hooks.json is the single source)
#   generate_runtime_hooks.py --check         (Codex/Grok hooks.json)
#   check_runtime_doc_drift.py --offline      (runtime registry bookkeeping)
#   .codex-plugin/plugin.json exists and does NOT inherit hooks/hooks.json
#   no absolute machine paths in runtime JSON
#
# Usage: bash scripts/check_sync.sh

set -uo pipefail

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$PROJECT_DIR" || { echo "ERROR: cannot cd to $PROJECT_DIR"; exit 1; }

status=0

if command -v python3 >/dev/null 2>&1; then
  PY=python3
elif command -v python >/dev/null 2>&1; then
  PY=python
else
  PY=""
fi

# v3.0.0: skills/ and agents/ register once via the plugin manifest. The old
# .claude/ mirror trees registered a second time (18 skill descriptions in
# context instead of 9; project agents shadowed plugin agents) and were removed.
# Fail if either duplicate tree is reintroduced.
for dup in ".claude/skills" ".claude/agents"; do
  if [ -d "$dup" ]; then
    echo "ERROR: $dup exists — duplicate of the root tree; it registers twice. Delete it."
    status=1
  else
    echo "OK: no duplicate $dup"
  fi
done

# Phase C: regenerated runtime hook configs
if [ -f scripts/generate_runtime_hooks.py ]; then
  if [ -n "$PY" ]; then
    if ! "$PY" scripts/generate_runtime_hooks.py --check; then
      echo "DRIFT: run  python scripts/generate_runtime_hooks.py  to regenerate .codex/.grok hooks"
      status=1
    fi
  else
    echo "SKIP: generate_runtime_hooks.py (no python)"
  fi
fi

# Phase 5: AGENTS.md rules sync
if [ -f scripts/generate_agents_rules.py ]; then
  if [ -n "$PY" ]; then
    if ! "$PY" scripts/generate_agents_rules.py --check; then
      echo "DRIFT: run  python scripts/generate_agents_rules.py  to regenerate AGENTS.md"
      status=1
    fi
  else
    echo "SKIP: generate_agents_rules.py (no python)"
  fi
fi

# v4.1.0: runtime capability claims vs the vendor pages they cite.
#
# Run OFFLINE here. check_sync.sh is a fast, frequently-run local gate and must
# not depend on six vendor sites being reachable. The --offline run is
# bookkeeping only and does not prove the live pages. It checks the repo's
# own bookkeeping: every runtime carries a `source` URL and a `verified`
# date, has an extractor, and accounts for every documented event across
# events + native_extra + declined. Those invariants are what make the live
# check meaningful — an event missing from all three lists is an event
# nobody has looked at. A green offline result is not a green vendor page.
#
# Exit codes are distinguished on purpose: 1 means the repo states something
# false or inconsistent (fail), 2 means a vendor moved ahead of us and 3 means a
# page could not be read (report, do not fail — neither is a repo defect, and a
# gate that goes red when a vendor ships an event is a gate people mute).
# Live drift is checked by the weekly workflow and by running the command below.
if [ -f scripts/check_runtime_doc_drift.py ] && [ -n "${PY:-}" ]; then
  drift_out=$("$PY" scripts/check_runtime_doc_drift.py --offline 2>&1)
  drift_rc=$?
  case "$drift_rc" in
    0)
      echo "OK: runtime registry bookkeeping (run without --offline to check the live docs)"
      ;;
    1)
      echo "ERROR: runtime registry bookkeeping failed:"
      printf '%s\n' "$drift_out" | grep -E '^  (DEFECT|ADVISORY)' || printf '%s\n' "$drift_out"
      status=1
      ;;
    *)
      echo "WARN: runtime doc check reported exit $drift_rc (not a repo defect) — run  python scripts/check_runtime_doc_drift.py"
      printf '%s\n' "$drift_out" | grep -E '^  (ADVISORY|UNKNOWN)' || true
      ;;
  esac
fi

# v3.0.0: hooks/hooks.json (auto-discovered plugin manifest) is the SINGLE hook
# source. The repo's .claude/settings.json used to declare the same 16 events a
# second time and Claude Code does not dedupe across plugin/project scope —
# SessionStart ran 10 handlers, Stop ran usage-tracker.py twice per turn.
# Fail if a hooks block creeps back into settings.json.
if [ -f .claude/settings.json ] && [ -n "${PY:-}" ]; then
  if "$PY" -c 'import json,sys; sys.exit(0 if "hooks" in json.load(open(".claude/settings.json")) else 1)'; then
    echo "ERROR: .claude/settings.json declares hooks — hooks/hooks.json is the single source (v3.0.0)"
    status=1
  else
    echo "OK: .claude/settings.json has no hooks block (hooks/hooks.json is the single source)"
  fi
fi

# Codex plugin manifest must exist and must point away from hooks/hooks.json.
# Codex falls back to hooks/hooks.json when a manifest declares no `hooks`
# entry, and that file is the Claude manifest — events Codex has never had.
if [ -n "${PY:-}" ]; then
  if [ ! -f .codex-plugin/plugin.json ]; then
    echo "ERROR: missing .codex-plugin/plugin.json — Codex cannot install this as a plugin"
    status=1
  elif "$PY" - <<'CODEXCHK'
import json, sys
m = json.load(open(".codex-plugin/plugin.json"))
h = m.get("hooks")
entries = h if isinstance(h, list) else ([h] if h else [])
bad = (not entries) or any(
    isinstance(e, str) and e.rstrip("/").endswith("hooks/hooks.json") for e in entries
)
sys.exit(1 if bad else 0)
CODEXCHK
  then
    echo "OK: .codex-plugin/plugin.json declares its own hooks file"
  else
    echo "ERROR: .codex-plugin/plugin.json would inherit hooks/hooks.json (Claude-only events)"
    status=1
  fi
fi

# Absolute path smell test on tracked runtime entrypoints
for f in .codex/hooks.json hooks/codex-hooks.json .grok/hooks/cek-hooks.json .cursor/hooks.json .agents/hooks.json; do
  if [ -f "$f" ]; then
    if grep -E 'C:\\\\Users|/Users/[A-Za-z]|C:/Users' "$f" >/dev/null 2>&1; then
      echo "ERROR: absolute machine path in $f"
      status=1
    else
      echo "OK: no absolute paths in $f"
    fi
  fi
done

# Required adapter entrypoints
for f in scripts/cek_runtime.sh .codex/hooks/run.sh .grok/hooks/run.sh .cursor/hooks/_common.sh \
         .agents/hooks/run.sh scripts/generate_agents_rules.py AGENTS.md \
         scripts/eval_antigravity_install.sh scripts/eval_all_runtimes.sh docs/runtime-capability-matrix.md \
         scripts/runtime_doc_events.py scripts/check_runtime_doc_drift.py scripts/eval_doc_drift.py; do
  if [ -f "$f" ]; then
    echo "OK: $f"
  else
    echo "MISSING: $f"
    status=1
  fi
done

if [ "$status" -eq 0 ]; then
  echo "OK: single-source wiring + runtime configs are in sync"
fi
exit "$status"
