#!/usr/bin/env bash
set -euo pipefail
# Records the current timestamp when a user prompt is submitted, keyed by
# session_id so concurrent sessions do not overwrite each other (S-017).
# Read by notify-on-stop.sh to compute turn duration.
mkdir -p ~/.claude/logs
# Fail-safe: setup errors must never block the user's prompt.
trap 'echo "[record-turn-start] error at line $LINENO — see ~/.claude/logs/record-turn-start.err" >> ~/.claude/logs/record-turn-start.err 2>/dev/null; exit 0' ERR
HOOKS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./_hooklib.sh
source "$HOOKS_DIR/_hooklib.sh"
RUNTIME_DIR="$HOME/.claude/.runtime"
mkdir -p "$RUNTIME_DIR"
hook_read_payload
# sid snippet duplicated in notify-on-stop.sh (keep in sync; _hooklib.sh is T2's).
SID="$(printf '%s' "$HOOK_PAYLOAD" | python3 -c 'import sys,json; print(json.load(sys.stdin).get("session_id",""))' 2>/dev/null | tr -cd 'A-Za-z0-9_-' | cut -c1-64 || true)"
if [[ -n "$SID" ]]; then
    date +%s > "$RUNTIME_DIR/claude-turn-start.$SID"
else
    date +%s > "$RUNTIME_DIR/claude-turn-start"
fi
find "$RUNTIME_DIR" -maxdepth 1 -name 'claude-turn-start*' -mtime +1 -delete 2>/dev/null || true
exit 0
