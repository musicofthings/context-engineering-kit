# Antigravity adapter (Phase 3)

Portable entrypoint for Antigravity CLI / IDE (`agy`). **Do not** put absolute machine paths in
`hooks.json` — regenerate with:

```bash
python scripts/generate_runtime_hooks.py
```

`run.sh` sets `CEK_RUNTIME=antigravity`, translates camelCase payloads and tool arguments,
handles JSON output decisions, and dispatches to `.claude/hooks/*` (single logic core).
See `docs/runtime-capability-matrix.md`.

Antigravity emits six events and no compaction event. `PreInvocation` stays the
usage check (`usage-sentinel.sh`); there is no `UserPromptSubmit`. Before
`/compact`, call `cek-mcp` `handover_write` (`scripts/cek_mcp.py`). `/compact`
does not start a new conversation, so `SessionStart` will not re-fire. Do not
synthesize a compact event in this adapter, and do not try to trigger compaction
from a hook.
