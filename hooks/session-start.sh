#!/usr/bin/env bash
set -euo pipefail

echo "=== Session Start: $(date) ==="
echo "Working directory: $(pwd)"
echo ""
HOOKS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIZARD_BIN="$HOOKS_DIR/.venv/bin/lizard"

# Timeout wrapper selection (macOS ships neither by default; Homebrew
# coreutils provides both names). TIMEOUT_BIN is empty when neither exists;
# callers decide whether to run unbounded or skip.
if command -v timeout >/dev/null 2>&1; then
    TIMEOUT_BIN="timeout"
elif command -v gtimeout >/dev/null 2>&1; then
    TIMEOUT_BIN="gtimeout"
else
    TIMEOUT_BIN=""
    echo "WARNING: no timeout/gtimeout found; installs run with no time limit."
fi
run_with_timeout() {
    local secs="$1"
    shift
    if [[ -n "$TIMEOUT_BIN" ]]; then
        "$TIMEOUT_BIN" "$secs" "$@"
    else
        "$@"
    fi
}

# Resume cost warning (S-021). SessionStart payloads with source resume/fork
# carry cache-expiry fields. Bounded stdin read; any parse failure is silent.
RESUME_WARN_TOKENS=100000
if ! [[ -t 0 ]]; then
    # shellcheck source=./_hooklib.sh
    source "$HOOKS_DIR/_hooklib.sh"
    hook_read_payload
    resume_warning="$(printf '%s' "${HOOK_PAYLOAD:-}" | RESUME_WARN_TOKENS="$RESUME_WARN_TOKENS" python3 -c '
import json, os, sys
try:
    d = json.load(sys.stdin)
    if d.get("source") in ("resume", "fork") and d.get("prompt_cache_likely_expired") is True:
        n = int(d.get("context_tokens") or 0)
        if n >= int(os.environ["RESUME_WARN_TOKENS"]):
            usd = float(d.get("estimated_cache_write_usd") or 0)
            print(f"  !!  Resumed session re-sends ~{n} tokens uncached (cache expired, ~${usd:.2f} to re-cache). Consider /compact or a fresh session.")
except Exception:
    pass
' 2>/dev/null || true)"
    if [[ -n "$resume_warning" ]]; then
        echo "$resume_warning"
        echo ""
    fi
fi

echo "Tool availability:"
for tool in git node python3 gh docker ast-grep; do
    if command -v "$tool" >/dev/null 2>&1; then
        echo "  $tool: $(command -v "$tool")"
    else
        echo "  $tool: NOT FOUND"
    fi
done
if [[ -x "$LIZARD_BIN" ]]; then
    echo "  lizard: $LIZARD_BIN"
else
    echo "  lizard: NOT FOUND (venv)"
fi

# Auto-install ast-grep if missing (opt-in: set CLAUDE_AUTO_INSTALL_TOOLS=true)
if ! command -v ast-grep >/dev/null 2>&1; then
    if [[ "${CLAUDE_AUTO_INSTALL_TOOLS:-false}" == "true" ]]; then
        echo ""
        echo "Installing ast-grep..."
        if command -v brew >/dev/null 2>&1; then
            if run_with_timeout 60 brew install ast-grep; then
                :
            else
                install_status=$?
                if [[ -n "$TIMEOUT_BIN" && $install_status -eq 124 ]]; then
                    echo "  WARNING: ast-grep install timed out after 60s; continuing without it."
                else
                    echo "  WARNING: ast-grep install failed (exit $install_status); continuing without it."
                fi
            fi
        elif command -v cargo >/dev/null 2>&1; then
            if run_with_timeout 60 cargo install ast-grep --locked; then
                :
            else
                install_status=$?
                if [[ -n "$TIMEOUT_BIN" && $install_status -eq 124 ]]; then
                    echo "  WARNING: ast-grep install timed out after 60s; continuing without it."
                else
                    echo "  WARNING: ast-grep install failed (exit $install_status); continuing without it."
                fi
            fi
        else
            echo "  WARNING: cannot auto-install ast-grep without sudo."
            echo "  Install manually: 'apt-get install ast-grep' (needs root),"
            echo "  'brew install ast-grep', or 'cargo install ast-grep --locked'."
        fi
    else
        echo "  ast-grep: NOT FOUND (set CLAUDE_AUTO_INSTALL_TOOLS=true to auto-install)"
    fi
fi

# Auto-setup lizard venv if missing
if [[ ! -x "$LIZARD_BIN" ]]; then
    echo ""
    if [[ -z "$TIMEOUT_BIN" ]]; then
        echo "  lizard: NOT FOUND — run hooks/setup-complexity.sh (or let check-complexity ask)"
    else
        echo "Setting up lizard complexity checker..."
        mkdir -p ~/.claude/logs 2>/dev/null
        trap 'echo "[session-start] error at line $LINENO — see ~/.claude/logs/session-start.err" >> ~/.claude/logs/session-start.err 2>/dev/null; exit 0' ERR
        if run_with_timeout 120 bash "$HOOKS_DIR/setup-complexity.sh"; then
            :
        else
            setup_status=$?
            if [[ $setup_status -eq 124 ]]; then
                echo "  WARNING: lizard setup timed out after 120s; continuing without it."
            else
                echo "  WARNING: lizard setup failed (exit $setup_status); continuing without it."
            fi
        fi
        trap - ERR
    fi
fi

# Privilege-elevation detector.
#
# on-call: a live settings.json byte-identical to settings.autonomous.json
# means this ordinary session is running with autonomous permissions. That
# state once persisted 8 days unnoticed, because the only signal was
# git-status noise. Mitigation: `hooks/autonomous-toggle.sh off .` in the
# project directory. Runbook: this comment.
#
# Deliberately cheap and non-fatal — `cmp` on two small files, every failure
# path swallowed. A broken session start is a worse outcome than a missed
# warning, so this must never block.
check_privilege_elevation() {
    local dir="${1:-.}"
    local live="$dir/.claude/settings.json"
    local auto="$dir/.claude/settings.autonomous.json"

    [[ -f "$live" && -f "$auto" ]] || return 0
    cmp -s "$live" "$auto" || return 0

    echo ""
    echo "  !!  WARNING: AUTONOMOUS PERMISSIONS ARE LIVE  !!"
    echo "  $live is byte-identical to the autonomous profile."
    echo "  This session has elevated permissions. To revert:"
    echo "      ~/.claude/hooks/autonomous-toggle.sh off $dir"
    echo ""
}
check_privilege_elevation "$(pwd)" 2>/dev/null || true
