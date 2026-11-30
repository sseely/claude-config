#!/usr/bin/env bash
# Assertion helpers for issue-queue shell suites. Source this file.
#
#   check <name> <cmd>   eval <cmd> in the current shell; print "ok   <name>" or
#                        "FAIL <name>"; a failure increments CHECK_FAILS.
#   summary              print the totals and `exit 1` when any check failed,
#                        else `exit 0`; call it last in a test file.
# Variables: CHECK_FAILS (int), CHECK_TOTAL (int).

CHECK_FAILS=0
CHECK_TOTAL=0

check() {
  local name="$1" cmd="$2"
  CHECK_TOTAL=$((CHECK_TOTAL + 1))
  if eval "$cmd"; then
    echo "ok   $name"
  else
    echo "FAIL $name"
    CHECK_FAILS=$((CHECK_FAILS + 1))
  fi
}

summary() {
  if [[ "$CHECK_FAILS" -gt 0 ]]; then
    echo "$CHECK_FAILS of $CHECK_TOTAL check(s) failed"
    exit 1
  fi
  echo "all $CHECK_TOTAL checks passed"
  exit 0
}
