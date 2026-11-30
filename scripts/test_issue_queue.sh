#!/usr/bin/env bash
# Fleet gate wrapper: runs the issue-queue core shell suite, the report node
# tests and the lint (shellcheck, node --check). Exit 0 only when all pass; each
# step prints its own summary.
# Node 25 rejects a directory argument to `node --test`, so pass a glob.
set -u

CLAUDE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TESTS_DIR="$CLAUDE_DIR/skills/issue-queue/scripts/tests"

SCRIPTS_DIR="$CLAUDE_DIR/skills/issue-queue/scripts"

status=0

echo "== issue-queue core suite =="
bash "$TESTS_DIR/run.sh" || status=1

echo "== issue-queue report tests =="
node --test "$TESTS_DIR"/*.test.mjs || status=1

# Lint is part of the gate, not a manual step (skipped when shellcheck is absent).
echo "== issue-queue lint =="
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck -x "$SCRIPTS_DIR"/*.sh "$SCRIPTS_DIR"/lib/*.sh "$TESTS_DIR"/*.sh "$TESTS_DIR"/lib/*.sh || status=1
else
  echo "shellcheck not found: lint skipped"
fi
for f in "$SCRIPTS_DIR"/*.mjs "$SCRIPTS_DIR"/report/*.mjs "$TESTS_DIR"/*.mjs; do
  node --check "$f" || status=1
done

if [[ "$status" -eq 0 ]]; then
  echo "issue-queue: all suites passed"
else
  echo "issue-queue: FAILED"
fi
exit "$status"
