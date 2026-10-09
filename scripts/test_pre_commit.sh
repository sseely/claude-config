#!/usr/bin/env bash
# Tests for scripts/git-hooks/pre-commit, run against a fake fleet tree in a
# throwaway git repo (never the real one). Prints PASS/FAIL per case.
set -uo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK_REL="scripts/git-hooks/pre-commit"
FAILS=0
CASES=0

pass() { CASES=$((CASES + 1)); echo "PASS: $1"; }
fail() { CASES=$((CASES + 1)); FAILS=$((FAILS + 1)); echo "FAIL: $1 ($2)"; }

# Build a fresh fake fleet tree; echoes its path.
make_repo() {
    local d
    d="$(mktemp -d)"
    git -C "$d" init -q
    git -C "$d" config user.email t@example.com
    git -C "$d" config user.name t
    mkdir -p "$d/scripts/git-hooks" "$d/hooks/.venv/bin" "$d/rules" "$d/agents" "$d/skills/s"
    cp "$SRC_DIR/$HOOK_REL" "$d/$HOOK_REL"
    ln -s "$(command -v python3)" "$d/hooks/.venv/bin/python"
    cat > "$d/hooks/check-frontmatter.py" <<'PY'
import json, os, sys
d = json.load(sys.stdin)
p = d["tool_input"]["file_path"]
open(os.path.join(os.path.dirname(__file__), "..", ".sentinel-fm"), "a").close()
if "BAD" in open(p).read():
    print("frontmatter invalid")
PY
    cat > "$d/hooks/quality-gate.sh" <<'SH'
run_gate "rules-line-cap" '[ "$(cat "$CLAUDE_DIR"/rules/*.md | wc -l)" -le 5 ]'
SH
    printf 'import os\nopen(os.path.join(os.path.dirname(__file__), "..", ".sentinel-test"), "a").close()\n' > "$d/hooks/test_ok.py"
    printf 'one\n' > "$d/rules/r.md"
    printf -- '---\nname: a\n---\n' > "$d/agents/a.md"
    printf -- '---\nname: s\n---\n' > "$d/skills/s/SKILL.md"
    printf 'readme\n' > "$d/README.md"
    git -C "$d" add -A && git -C "$d" commit -q -m init
    echo "$d"
}

# run_hook <repo>: runs the hook, sets OUT and RC.
run_hook() {
    OUT="$(cd "$1" && bash "$HOOK_REL" 2>&1)"
    RC=$?
}

# 1. Only README staged -> exit 0, nothing runs.
d="$(make_repo)"; echo more >> "$d/README.md"; git -C "$d" add README.md
run_hook "$d"
if [[ $RC -eq 0 && ! -e "$d/.sentinel-fm" && ! -e "$d/.sentinel-test" ]]; then
    pass "README-only skips all checks"
else fail "README-only skips all checks" "rc=$RC out=$OUT"; fi

# 2. Clean agent staged -> exit 0, frontmatter ran.
d="$(make_repo)"; echo more >> "$d/agents/a.md"; git -C "$d" add agents/a.md
run_hook "$d"
if [[ $RC -eq 0 && -e "$d/.sentinel-fm" ]]; then pass "clean agent passes, frontmatter ran"
else fail "clean agent passes, frontmatter ran" "rc=$RC out=$OUT"; fi

# 3. BAD agent staged -> exit 1, file named.
d="$(make_repo)"; echo BAD >> "$d/agents/a.md"; git -C "$d" add agents/a.md
run_hook "$d"
if [[ $RC -eq 1 && "$OUT" == *"agents/a.md"* ]]; then pass "bad frontmatter blocks and names file"
else fail "bad frontmatter blocks and names file" "rc=$RC out=$OUT"; fi

# 3b. BAD skill staged -> exit 1.
d="$(make_repo)"; echo BAD >> "$d/skills/s/SKILL.md"; git -C "$d" add skills/s/SKILL.md
run_hook "$d"
if [[ $RC -eq 1 && "$OUT" == *"skills/s/SKILL.md"* ]]; then pass "bad skill frontmatter blocks"
else fail "bad skill frontmatter blocks" "rc=$RC out=$OUT"; fi

# 4. hooks/ staged with failing hook test -> exit 1; passing tests run.
d="$(make_repo)"; echo '# x' > "$d/hooks/x.sh"; printf 'import sys\nsys.exit(1)\n' > "$d/hooks/test_fail.py"
git -C "$d" add hooks/x.sh
run_hook "$d"
if [[ $RC -eq 1 && "$OUT" == *"test_fail.py"* && -e "$d/.sentinel-test" ]]; then
    pass "failing hook test blocks, passing test still ran"
else fail "failing hook test blocks, passing test still ran" "rc=$RC out=$OUT"; fi

# 5. rules cap: over -> exit 1 naming cap and count; at cap -> exit 0.
d="$(make_repo)"; printf 'a\nb\nc\nd\ne\nf\n' >> "$d/rules/r.md"; git -C "$d" add rules/r.md
run_hook "$d"
if [[ $RC -eq 1 && "$OUT" == *"cap 5"* && "$OUT" == *"7"* ]]; then pass "rules over cap blocks with cap and count"
else fail "rules over cap blocks with cap and count" "rc=$RC out=$OUT"; fi
d="$(make_repo)"; printf 'a\nb\nc\nd\n' >> "$d/rules/r.md"; git -C "$d" add rules/r.md
run_hook "$d"
if [[ $RC -eq 0 ]]; then pass "rules at cap passes"
else fail "rules at cap passes" "rc=$RC out=$OUT"; fi

# 6. Unparsable cap -> fail closed.
d="$(make_repo)"; echo '# no gate' > "$d/hooks/quality-gate.sh"; echo x >> "$d/rules/r.md"; git -C "$d" add rules/r.md hooks/quality-gate.sh
run_hook "$d"
if [[ $RC -eq 1 && "$OUT" == *"rules-line-cap"* && "$OUT" == *"--no-verify"* ]]; then pass "unparsable cap fails closed"
else fail "unparsable cap fails closed" "rc=$RC out=$OUT"; fi

# 7. Missing venv python with hooks/ staged -> exit 1 with setup hint.
d="$(make_repo)"; rm -f "$d/hooks/.venv/bin/python"; echo '# x' > "$d/hooks/x.sh"; git -C "$d" add hooks/x.sh
run_hook "$d"
if [[ $RC -eq 1 && "$OUT" == *"hooks/setup-complexity.sh"* ]]; then pass "missing venv fails closed with hint"
else fail "missing venv fails closed with hint" "rc=$RC out=$OUT"; fi

echo "$((CASES - FAILS))/$CASES passed"
[[ $FAILS -eq 0 ]]
