#!/usr/bin/env bash
set -euo pipefail
# quality-gate.sh — Run project-specific quality checks.
#
# Usage: ~/.claude/hooks/quality-gate.sh [project-dir]
#
# Looks for quality gate commands in this order:
# 1. .claude-quality-gates file in project root. One gate per line, either
#    "name: command" (separator is colon + space) or a bare "command" named
#    after its first word. Only trusted from ~/.claude, ~/git/** or when
#    QG_TRUST=1 is set (the file's commands run via bash -c).
# 2. Common patterns based on what exists in the project
#
# Exit code 0 = all gates passed, non-zero = at least one failed.
# Outputs a structured log to stdout.

# Resolved from this script's own location (not $PWD) so the ~/.claude
# fleet self-check gates below always target the real ~/.claude tree, even
# when this script is invoked against a different $PROJECT_DIR.
CLAUDE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

PROJECT_DIR="${1:-.}"
cd "$PROJECT_DIR"
PROJECT_REAL="$(pwd -P)"

# Fail-closed: unexpected script errors count as gate failures, not silent passes.
trap 'echo "QUALITY GATE ERROR: unexpected script failure"; exit 1' ERR

GATES_FILE=".claude-quality-gates"
FAILED=0
TOTAL=0
RESULTS=""
STOP_GATES=()

# Per-gate consecutive-failure counter (D7). Active only while a mission
# marker exists. Prints the new count; any I/O failure is swallowed so the
# counter can never change a gate's own result.
# on-call: a leftover .claude/mission-active after a mission ends makes
# repeated failures print STOP spuriously — run hooks/autonomous-toggle.sh
# off <dir> or delete the marker; delete .runtime/gate-failures/<sha1>.json
# to reset. Runbook: this comment.
update_gate_counter() {
    local name="$1" passed="$2" key dir
    if command -v shasum &>/dev/null; then
        key="$(printf '%s' "$PROJECT_REAL" | shasum | cut -d' ' -f1)"
    else
        key="$(printf '%s' "$PROJECT_REAL" | sha1sum | cut -d' ' -f1)"
    fi
    dir="$CLAUDE_DIR/.runtime/gate-failures"
    mkdir -p "$dir" || return 1
    python3 - "$dir/$key.json" "$name" "$passed" <<'PY'
import json, os, sys
path, name, passed = sys.argv[1], sys.argv[2], sys.argv[3] == "1"
try:
    with open(path) as fh:
        data = json.load(fh)
    if not isinstance(data, dict):
        data = {}
except (OSError, ValueError):
    data = {}
n = 0 if passed else int(data.get(name, 0)) + 1
data[name] = n
tmp = f"{path}.tmp.{os.getpid()}"
with open(tmp, "w") as fh:
    json.dump(data, fh)
os.replace(tmp, path)
print(n)
PY
}

run_gate() {
    local name="$1"
    local cmd="$2"
    TOTAL=$((TOTAL + 1))
    echo "--- Gate: $name ---"
    echo "  Command: $cmd"
    if bash -c "$cmd" 2>&1; then
        echo "  Result: PASS"
        RESULTS="$(printf '%s\n| %s | PASS |' "$RESULTS" "$name")"
        LAST_GATE_PASSED=1
    else
        echo "  Result: FAIL"
        RESULTS="$(printf '%s\n| %s | FAIL |' "$RESULTS" "$name")"
        FAILED=$((FAILED + 1))
        LAST_GATE_PASSED=0
    fi
    if [[ -f "$PROJECT_REAL/.claude/mission-active" ]]; then
        local count
        count="$(update_gate_counter "$name" "$LAST_GATE_PASSED" 2>/dev/null)" || count=0
        if [[ "$count" =~ ^[0-9]+$ && "$count" -ge 2 ]]; then
            STOP_GATES+=("$name:$count")
        fi
    fi
    echo ""
}

# Trust check (D11): .claude-quality-gates lines run via bash -c, so a hostile
# repo could execute code. Fail closed — do not fall through to auto-detect,
# which also executes project scripts.
# on-call: if a trusted repo reports REFUSED, it lives outside ~/git — rerun
# with QG_TRUST=1 after reading its gates file. Runbook: this comment.
path_within() {
    [[ "$1" == "$2" || "$1" == "$2"/* ]]
}
CLAUDE_REAL="$(cd "$CLAUDE_DIR" && pwd -P)"
GIT_REAL="$(cd "$HOME/git" 2>/dev/null && pwd -P || echo "$HOME/git")"
if [[ -f "$GATES_FILE" && "${QG_TRUST:-}" != "1" ]] \
    && ! path_within "$PROJECT_REAL" "$CLAUDE_REAL" \
    && ! path_within "$PROJECT_REAL" "$GIT_REAL"; then
    echo "REFUSED: untrusted .claude-quality-gates in $PROJECT_REAL (set QG_TRUST=1 to run)"
    exit 1
fi

# Strategy 1: explicit gates file
if [[ -f "$GATES_FILE" ]]; then
    echo "Using gates from $GATES_FILE"
    echo ""
    while IFS= read -r line || [[ -n "$line" ]]; do
        # Skip comments and empty lines
        [[ -z "$line" || "$line" =~ ^# ]] && continue
        # Line format: "name: command" (colon + space) or a bare "command"
        # named after its first word, so "echo a:b" is one command.
        if [[ "$line" =~ ^([^:]+):\ (.+)$ ]]; then
            run_gate "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
        else
            run_gate "${line%% *}" "$line"
        fi
    done < "$GATES_FILE"
else
    # Strategy 2: auto-detect based on project files
    echo "No $GATES_FILE found, auto-detecting gates..."
    echo ""

    # Node.js projects
    if [[ -f "package.json" ]]; then
        # Detect package manager
        if [[ -f "pnpm-lock.yaml" ]]; then
            PM="pnpm"
        elif [[ -f "yarn.lock" ]]; then
            PM="yarn"
        else
            PM="npm"
        fi
        if grep -q '"lint"' package.json 2>/dev/null; then
            run_gate "lint" "$PM run lint"
        fi
        if grep -q '"test"' package.json 2>/dev/null; then
            run_gate "test" "$PM run test"
        fi
        if grep -q '"typecheck"' package.json 2>/dev/null; then
            run_gate "typecheck" "$PM run typecheck"
        fi
    fi

    # Python projects
    if [[ -f "pyproject.toml" || -f "setup.py" || -f "requirements.txt" ]]; then
        if command -v ruff &>/dev/null; then
            run_gate "ruff" "ruff check ."
        elif command -v flake8 &>/dev/null; then
            run_gate "flake8" "flake8 ."
        fi
        if command -v pytest &>/dev/null; then
            run_gate "pytest" "pytest"
        fi
        if command -v mypy &>/dev/null && [[ -f "pyproject.toml" ]]; then
            if grep -q '\[tool.mypy\]' pyproject.toml 2>/dev/null; then
                run_gate "mypy" "mypy ."
            fi
        fi
    fi

    # Go projects
    if [[ -f "go.mod" ]]; then
        run_gate "go-vet" "go vet ./..."
        run_gate "go-test" "go test ./..."
    fi

    # Rust projects
    if [[ -f "Cargo.toml" ]]; then
        run_gate "cargo-check" "cargo check"
        run_gate "cargo-test" "cargo test"
        run_gate "cargo-clippy" "cargo clippy -- -D warnings"
    fi

    # .NET projects
    if compgen -G "*.sln" >/dev/null 2>&1 || compgen -G "*.csproj" >/dev/null 2>&1; then
        run_gate "dotnet-build" "dotnet build --no-restore"
        run_gate "dotnet-test" "dotnet test --no-build"
    fi
fi

# ~/.claude fleet self-check gates.
# Anchored on this script's own location (not $PROJECT_DIR/cwd) so they
# always check the real ~/.claude tree, matching code-review-tasks.md's
# `[ "$(cat ~/.claude/rules/*.md | wc -l)" -le 2020 ]` check regardless of
# which project directory quality-gate.sh was invoked against. Guarded by
# an exact-path comparison against $CLAUDE_DIR (F010) — the previous guard,
# `[[ -d "$CLAUDE_DIR/rules" ]]`, was a tautology (always true, since
# $CLAUDE_DIR is derived from this script's own path) and so ran the fleet
# block even when invoked against an unrelated $PROJECT_DIR.
if [[ "$(cd "$PROJECT_DIR" && pwd)" == "$CLAUDE_DIR" ]]; then
    RULES_LINES="$(cat "$CLAUDE_DIR"/rules/*.md | wc -l | tr -d ' ')"
    export RULES_LINES CLAUDE_DIR
    run_gate "rules-line-cap" '[ "$(cat "$CLAUDE_DIR"/rules/*.md | wc -l)" -le 2020 ]'

    # Gate: every agents/**/*.md and skills/*/SKILL.md must pass
    # check-frontmatter.py (invoked exactly as the PostToolUse hook is).
    frontmatter_gate() {
        local total=0 fails=0 out file abs
        while IFS= read -r -d '' file; do
            total=$((total + 1))
            abs="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"
            out="$(printf '{"tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$abs" \
                | "$CLAUDE_DIR/hooks/.venv/bin/python" "$CLAUDE_DIR/hooks/check-frontmatter.py")"
            if [[ -n "$out" ]]; then
                fails=$((fails + 1))
                echo "  BLOCK: $file"
                echo "    $out"
            fi
        done < <(
            find "$CLAUDE_DIR/agents" -type f -name '*.md' -print0
            find "$CLAUDE_DIR/skills" -mindepth 2 -maxdepth 2 -type f -name 'SKILL.md' -print0
        )
        echo "$((total - fails))/$total" > "$FRONTMATTER_TMP"
        echo "frontmatter: $((total - fails))/$total passed"
        [[ $fails -eq 0 ]]
    }
    FRONTMATTER_TMP="$(mktemp)"
    export FRONTMATTER_TMP
    export -f frontmatter_gate
    run_gate "frontmatter" "frontmatter_gate"
    FRONTMATTER_RESULT="$(cat "$FRONTMATTER_TMP" 2>/dev/null || echo "0/0")"
    rm -f "$FRONTMATTER_TMP"

    # Gate: every hook/script test suite, discovered by glob so new test_*
    # files are picked up with no edit here. Zero matches run nothing.
    hook_tests_gate() {
        local venv_py="$CLAUDE_DIR/hooks/.venv/bin/python"
        local ok=0 t
        shopt -s nullglob
        for t in "$CLAUDE_DIR"/hooks/test_*.py; do
            "$venv_py" "$t" || ok=1
        done
        for t in "$CLAUDE_DIR"/scripts/test_*.py; do
            python3 "$t" || ok=1
        done
        for t in "$CLAUDE_DIR"/scripts/test_*.sh; do
            bash "$t" || ok=1
        done
        return $ok
    }
    export -f hook_tests_gate
    run_gate "hook-tests" "hook_tests_gate"
    HOOK_TESTS_PASSED=$LAST_GATE_PASSED

    # Gate: the fleet inventory doc must not have drifted from the agent/
    # skill frontmatter it describes (F055). This only wires the check —
    # it does not fix known pre-existing drift (F036, out of scope here).
    run_gate "fleet-inventory-check" \
        "python3 \"$CLAUDE_DIR/scripts/gen-fleet-inventory.py\" --check"
    INVENTORY_STATUS="fail"
    [[ "$LAST_GATE_PASSED" == "1" ]] && INVENTORY_STATUS="pass"

    # Gate: record today's fleet signals (rules budget, frontmatter parse
    # rate, hook-test status, inventory-check status) so MEASURE 2.4 has a
    # live value each run. Atomic and deduped to one row per day
    # (F048/F099): a bare `[[ ! -f ]]` check followed by a truncating `>`
    # write let two concurrent runs wipe each other's rows, and with no
    # dedup step, 7 identical rows had accumulated for 2026-09-02 alone.
    #
    # Locking: the task spec that produced this gate specifies GNU
    # coreutils `flock -x 200`. That binary does not exist on this
    # machine's default macOS toolchain (verified: no `flock` on PATH, not
    # installed via Homebrew either) and quality-gate.sh must not assume a
    # package the fleet doesn't otherwise depend on. A `mkdir`-based mutex
    # gives the same mutual-exclusion guarantee `flock -x` would (mkdir is
    # atomic on any POSIX filesystem) without the extra binary dependency.
    fleet_signals_gate() {
        local fs_file="$CLAUDE_DIR/.agent-notes/fleet-signals.md"
        local lockdir="$fs_file.lockdir"
        local hook_status="fail"
        [[ "$HOOK_TESTS_PASSED" == "1" ]] && hook_status="pass"
        mkdir -p "$CLAUDE_DIR/.agent-notes"

        local waited=0
        until mkdir "$lockdir" 2>/dev/null; do
            sleep 0.1
            waited=$((waited + 1))
            # Stale-lock guard: don't hang forever if a prior run crashed
            # mid-critical-section and left the lock directory behind.
            if [[ $waited -ge 100 ]]; then
                rmdir "$lockdir" 2>/dev/null || true
            fi
        done
        trap 'rmdir "$lockdir" 2>/dev/null || true' EXIT

        if [[ ! -f "$fs_file" ]]; then
            { echo "| Date | Rules Lines | Frontmatter Pass/Total | Hook Tests Pass | Inventory Check |"
              echo "|------|------------|------------------------|------------------|------------------|"; } > "$fs_file"
        fi
        grep -v "^| $(date +%Y-%m-%d) |" "$fs_file" > "$fs_file.tmp" || true
        mv "$fs_file.tmp" "$fs_file"
        echo "| $(date +%Y-%m-%d) | $RULES_LINES | $FRONTMATTER_RESULT | $hook_status | $INVENTORY_STATUS |" >> "$fs_file"

        echo "logged fleet signal to $fs_file (deduped for today)"
    }
    export HOOK_TESTS_PASSED FRONTMATTER_RESULT INVENTORY_STATUS
    export -f fleet_signals_gate
    run_gate "fleet-signals-log" "fleet_signals_gate"
fi

# Summary
echo "================================"
echo "Quality Gate Summary: $((TOTAL - FAILED))/$TOTAL passed"
if [[ -n "$RESULTS" ]]; then
    echo ""
    echo "| Gate | Result |"
    echo "|------|--------|"
    printf '%s\n' "$RESULTS"
fi
echo "================================"

if [[ ${#STOP_GATES[@]} -gt 0 ]]; then
    for entry in "${STOP_GATES[@]}"; do
        echo "STOP (condition 2): gate '${entry%:*}' failed ${entry##*:} consecutive times — stop editing, investigate to the diagnosis artifact, log to decision-journal.md"
    done
    exit 1
fi

if [[ $FAILED -gt 0 ]]; then
    echo "QUALITY GATES FAILED ($FAILED failures)"
    exit 1
else
    echo "ALL QUALITY GATES PASSED"
    exit 0
fi
