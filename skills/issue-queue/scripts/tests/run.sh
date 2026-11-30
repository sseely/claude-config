#!/usr/bin/env bash
# Runs every test_*.sh in a directory (default: this script's directory) with
# bash; prints each file's output, names failing files, exits 1 if any failed.
#   bash run.sh [tests-dir]
set -u
DIR="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
failed=()
count=0
shopt -s nullglob
for t in "$DIR"/test_*.sh; do
  count=$((count + 1))
  echo "== $(basename "$t")"
  "${BASH:-bash}" "$t" || failed+=("$(basename "$t")")
done
if ((count == 0)); then
  echo "no test_*.sh files in $DIR"
  exit 1
fi
if [[ ${#failed[@]} -gt 0 ]]; then
  echo "FAILED: ${failed[*]}"
  exit 1
fi
echo "$count test file(s) passed"
