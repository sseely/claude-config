#!/usr/bin/env bash
# Fleet gate wrapper: runs the issue-queue core shell suite and the report
# node tests. Exit 0 only when both pass; each suite prints its own summary.
# Node 25 rejects a directory argument to `node --test`, so pass a glob.
set -u

CLAUDE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TESTS_DIR="$CLAUDE_DIR/skills/issue-queue/scripts/tests"

status=0

echo "== issue-queue core suite =="
bash "$TESTS_DIR/run.sh" || status=1

echo "== issue-queue report tests =="
node --test "$TESTS_DIR"/*.test.mjs || status=1

if [ "$status" -eq 0 ]; then
    echo "issue-queue: all suites passed"
else
    echo "issue-queue: FAILED"
fi
exit "$status"
