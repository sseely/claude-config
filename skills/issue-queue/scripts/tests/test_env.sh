#!/usr/bin/env bash
# Entry, snapshot, lock and cutoff checks for mission-driver.sh and lib/env.sh.
# Ports the lock/cutoff checks of P's driver_smoke.sh and D's driver_realgit.sh
# (cutoff 22), plus repo resolution, bash < 4, snapshot, precedence and
# REQUIRED_FILES. The driver runs from a temp copy of scripts/ that carries a
# fake run_loop (lib/zz_fake_loop.sh) and a stub mission-report.mjs, so these
# checks do not depend on later libs. Only stubs are on PATH: never a real
# claude or gh.
# Check commands are eval'd strings, so shellcheck sees their variables unused.
# shellcheck disable=SC2016,SC2034,SC1091

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IQ_TEST_LIB="${IQ_TEST_LIB:-$HERE/lib}"
# shellcheck source=/dev/null
source "$IQ_TEST_LIB/assert.sh" || { echo "cannot load assert.sh"; exit 2; }
# shellcheck source=/dev/null
source "$IQ_TEST_LIB/stubs.sh" || { echo "cannot load stubs.sh"; exit 2; }
# shellcheck source=/dev/null
source "$IQ_TEST_LIB/fixture.sh" || { echo "cannot load fixture.sh"; exit 2; }
((BASH_VERSINFO[0] >= 4)) || { echo "tests need bash >= 4"; exit 2; }

SCRIPTS="$(cd "$HERE/.." && pwd)"
DRV_ROOT="$(mktemp -d)"
DRV="$DRV_ROOT/scripts"
trap 'fixture_cleanup; rm -rf "${DRV_ROOT:?}"' EXIT

CUTOFF_BASE_2=998  # fake date: -v2H -> 1000
CUTOFF_BASE_22=978 # fake date: -v22H -> 1000
CUTOFF_BASE=$CUTOFF_BASE_2
UNSET_ENV=(-u MISSION_BRANCH -u MISSION_QUEUE_DIR -u MISSION_CUTOFF_HOUR
  -u MISSION_CUTOFF_EPOCH -u MISSION_PLAN_MODEL -u MISSION_EXEC_MODEL
  -u MISSION_REVIEW_MODEL -u MISSION_EXEC_TIMEOUT -u MISSION_REVIEW -u IQ_SNAPSHOT)

# --- the driver under test ---------------------------------------------------

make_driver_copy() {
  local item
  mkdir -p "$DRV"
  for item in "$SCRIPTS"/*; do
    [[ "$(basename "$item")" == tests ]] || cp -R "$item" "$DRV/"
  done
  mkdir -p "$DRV/tests" "$DRV/lib"
  : >"$DRV/tests/unused"
  cat >"$DRV/lib/zz_fake_loop.sh" <<'E'
run_loop() {
  mkdir -p "$IQ_QUEUE_DIR"
  {
    echo "pid=$$"
    echo "arg0=$0"
    env | grep -E '^(IQ_|GH_TIMEOUT)' | sort
    for v in WORK_BRANCH CUTOFF_HOUR CUTOFF_LABEL PLAN_MODEL EXEC_MODEL \
      REVIEW_MODEL EXEC_TIMEOUT; do echo "$v=${!v}"; done
  } >"$IQ_LOG_DIR/env.dump"
  if [[ -n "${FAKE_LOOP_SLEEP:-}" ]]; then sleep 3 & wait $!; fi
  if [[ -n "${FAKE_LOOP_FAIL:-}" ]]; then false; fi
  while true; do
    stop_at_cutoff
    claude -p plan >/dev/null
    ((IQ_EXECUTE)) || return 0
    stop_at_cutoff
    claude -p exec >/dev/null
  done
}
E
  cat >"$DRV/mission-report.mjs" <<'E'
import { writeFileSync } from 'node:fs';
const e = process.env;
writeFileSync(process.argv[2], [
  `status=${process.argv[3]}`, `branch=${e.MISSION_BRANCH}`,
  `cwd=${process.cwd()}`, `custom=${e.IQ_CUSTOM_DIR}`,
  `driver=${e.IQ_DRIVER_DIR}`, `sha=${e.IQ_CLAUDE_SHA}`, ''].join('\n'));
E
  git -C "$DRV" init -q
  git -C "$DRV" -c user.email=t@example.com -c user.name=t add -A
  git -C "$DRV" -c user.email=t@example.com -c user.name=t commit -qm base
}

# run_driver <args...>: sets OUT and RC. Knobs: CUTOFF_BASE (fake date), RUN_CWD, NO_REPO_ENV (do not set MISSION_REPO_DIR), EXTRA_ENV (array).
run_driver() {
  local -a e=(MISSION_LOG_DIR="$LOGD" IQ_STUB_CUTOFF_BASE="$CUTOFF_BASE")
  [[ -z "${NO_REPO_ENV:-}" ]] && e+=(MISSION_REPO_DIR="$REPO")
  e+=(${EXTRA_ENV[@]+"${EXTRA_ENV[@]}"})
  OUT="$(cd "${RUN_CWD:-$ROOT}" && env "${UNSET_ENV[@]}" "${e[@]}" \
    "$BASH" "$DRV/mission-driver.sh" "$@" 2>&1)"
  RC=$?
}

reset_case() { # clears logs and stub state; optional fake clock lines
  rm -rf "${LOGD:?}"
  stub_reset
  [[ $# -gt 0 ]] || set -- 500 # before the cutoff, whatever the case
  stub_script date "$@"
  unset RUN_CWD NO_REPO_ENV
  EXTRA_ENV=()
}

setup_fixture() { # inplace|worktree P|D|E
  fixture_repo "$1" "$2"
  LOGD="$ROOT/logs"
  mkdir -p "$ROOT/nogit"
  if [[ "$(command -v claude)" != "$STUB_BIN/claude" ]]; then
    echo "stub claude does not shadow the real one"; exit 2
  fi
}

dumped() { sed -n "s/^$1=//p" "$LOGD/env.dump"; }
sessions() { stub_count claude; }
lockdir() { echo "$LOGD/driver.lock"; }

# --- lock and report ---------------------------------------------------------

lock_checks() { # prefix
  local p="$1"
  reset_case
  mkdir -p "$(lockdir)"
  sleep 300 & HOLDER=$!
  echo "$HOLDER" >"$(lockdir)/pid"
  run_driver '#108'
  check "$p live driver blocks a second" '[[ $RC == 2 ]]'
  check "$p blocked message names the holder" 'grep -q "another driver is running as pid $HOLDER" <<<"$OUT"'
  check "$p blocked driver starts no session" '[[ "$(sessions)" == 0 ]]'
  kill "$HOLDER" 2>/dev/null; wait "$HOLDER" 2>/dev/null
  check "$p loser leaves the lock" '[[ -d "$(lockdir)" ]]'
  check "$p loser writes no report" '[[ ! -e "$LOGD/morning-report.md" ]]'
  run_driver '#108'
  check "$p dead driver lock is stale; run exits 0" '[[ $RC == 0 ]]'
  check "$p lock released on exit" '[[ ! -d "$(lockdir)" ]]'
  check "$p report written on exit" '[[ -s "$LOGD/morning-report.md" ]]'
  check "$p report says how it ended" 'grep -q "finished cleanly" "$LOGD/morning-report.md"'
}

report_contract_checks() {
  reset_case
  run_driver next
  local want_cwd; want_cwd="$(cd "$QUEUE" && pwd -P)"
  check "report: runs in the queue tree" 'grep -qx "cwd=$want_cwd" "$LOGD/morning-report.md"'
  check "report: gets MISSION_BRANCH" 'grep -qx "branch=feature/parity-queue" "$LOGD/morning-report.md"'
  check "report: gets IQ_CUSTOM_DIR" 'grep -qx "custom=$IQ_CUSTOM_DIR" "$LOGD/morning-report.md"'
  check "report: gets the snapshot as IQ_DRIVER_DIR" 'grep -q "^driver=$LOGD/driver-snapshot/" "$LOGD/morning-report.md"'
  check "report: gets IQ_CLAUDE_SHA" 'grep -qx "sha=$(git -C "$DRV" rev-parse --short HEAD)" "$LOGD/morning-report.md"'
  mv "$DRV/mission-report.mjs" "$DRV_ROOT/report.hold"
  reset_case
  run_driver next
  mv "$DRV_ROOT/report.hold" "$DRV/mission-report.mjs"
  check "report: a missing report script does not change the exit" '[[ $RC == 0 ]]'
  check "report: a missing report script is logged" 'grep -q "morning report failed to write" <<<"$OUT"'
}

signal_checks() {
  reset_case
  local -a e=(MISSION_LOG_DIR="$LOGD" MISSION_REPO_DIR="$REPO")
  env "${UNSET_ENV[@]}" "${e[@]}" FAKE_LOOP_SLEEP=1 "$BASH" "$DRV/mission-driver.sh" next >"$ROOT/sig.out" 2>&1 &
  local pid=$! n=0
  while [[ ! -s "$(lockdir)/pid" && $n -lt 100 ]]; do sleep 0.1; n=$((n + 1)); done
  sleep 0.3
  kill -TERM "$pid"
  wait "$pid"; RC=$?
  check "signal exits 143" '[[ $RC == 143 ]]'
  check "signal releases the lock" '[[ ! -d "$(lockdir)" ]]'
  check "signal report says exited 143" 'grep -q "status=exited 143" "$LOGD/morning-report.md"'
}

# --- cutoff ------------------------------------------------------------------
# Today's cutoff is 1000, tomorrow's 2000. Clock lines: the launch read, then
# one read at each gate (before planning, before execution).

cutoff_checks() { # prefix cutoff-label minute-before-label
  local p="$1" c="$2" b="$3"
  reset_case 999 999
  run_driver '#108'
  check "$p $b still starts" '[[ $RC == 0 && "$(sessions)" == 1 ]]'
  check "$p cutoff epoch is today's" '[[ "$(dumped IQ_CUTOFF_EPOCH)" == 1000 ]]'
  reset_case 500 1000
  run_driver next --execute
  check "$p $c is a stop" '[[ $RC == 6 && "$(sessions)" == 0 ]]'
  check "$p cutoff leaves a report" '[[ -s "$LOGD/morning-report.md" ]]'
  check "$p report names the cutoff" 'grep -q "$c cutoff" "$LOGD/morning-report.md"'
  reset_case 500 1001
  run_driver next --execute
  check "$p after $c is a stop" '[[ $RC == 6 && "$(sessions)" == 0 ]]'
  reset_case 500 999 1000
  run_driver next --execute
  check "$p planning crossing $c leaves the brief" '[[ $RC == 6 && "$(sessions)" == 1 ]]'
  reset_case 500 999 999 1000
  run_driver next --execute
  check "$p running mission finishes, next does not start" '[[ $RC == 6 && "$(sessions)" == 2 ]]'
  reset_case 1500 1500
  run_driver '#108'
  check "$p launch after $c gets the next one" '[[ $RC == 0 && "$(sessions)" == 1 ]]'
  check "$p cutoff epoch is tomorrow's" '[[ "$(dumped IQ_CUTOFF_EPOCH)" == 2000 ]]'
  reset_case 1500 1500 1999 2000
  run_driver next --execute
  check "$p next night stops at $c" '[[ $RC == 6 && "$(sessions)" == 2 ]]'
}

# A Saturday launch runs until Monday 02:00 (3000), whatever CUTOFF_HOUR says.
# The Saturday branch makes no launch read, so every clock line is a gate.
saturday_checks() { # prefix cutoff-label
  local p="$1" c="$2"
  reset_case 2999
  EXTRA_ENV=(IQ_STUB_WEEKDAY=6)
  run_driver '#108'
  check "$p Saturday launch still starts just before Monday 02:00" '[[ $RC == 0 && "$(sessions)" == 1 ]]'
  check "$p Saturday cutoff epoch is Monday's" '[[ "$(dumped IQ_CUTOFF_EPOCH)" == 3000 ]]'
  reset_case 1000 2000 2999 3000
  EXTRA_ENV=(IQ_STUB_WEEKDAY=6)
  run_driver next --execute
  check "$p Saturday launch passes both $c cutoffs, stops Monday" '[[ $RC == 6 && "$(sessions)" == 3 ]]'
  check "$p Saturday report names Monday 02:00" 'grep -q "Monday 02:00 cutoff" "$LOGD/morning-report.md"'
  check "$p Saturday log names Monday 02:00" '[[ "$OUT" == *"it is past Monday 02:00"* ]]'
  local day
  for day in 5 7; do
    reset_case 500 1000
    EXTRA_ENV=(IQ_STUB_WEEKDAY="$day")
    run_driver next --execute
    check "$p weekday $day keeps the $c cutoff" '[[ $RC == 6 && "$(sessions)" == 0 ]] && grep -q "stopped at the $c cutoff" "$LOGD/morning-report.md"'
  done
  reset_case
  EXTRA_ENV=(IQ_STUB_WEEKDAY=6 MISSION_CUTOFF_EPOCH=1)
  run_driver next --execute
  check "$p MISSION_CUTOFF_EPOCH still wins on Saturday" '[[ $RC == 6 && "$(sessions)" == 0 ]]'
}

d_cutoff_epoch_seam() {
  reset_case
  EXTRA_ENV=(MISSION_CUTOFF_EPOCH=1)
  run_driver next --execute
  check "D: cutoff exits 6" '[[ $RC == 6 ]]'
  check "D: cutoff starts no session" '[[ "$(sessions)" == 0 && "$OUT" != *"planning next"* ]]'
  check "D: report names the 22:00 cutoff" 'grep -q "22:00 cutoff" "$LOGD/morning-report.md"'
}

# --- repo resolution, bash, usage, required files ------------------------------

repo_checks() {
  local phys; phys="$(cd "$REPO" && pwd -P)"
  git -C "$REPO" worktree add -q "$ROOT/wt" -b wtbranch
  reset_case
  RUN_CWD="$ROOT/wt" NO_REPO_ENV=1 run_driver next
  check "D1: a launch inside a queue worktree finds the main checkout" '[[ "$(dumped IQ_REPO_DIR)" == "$phys" ]]'
  check "D1: config comes from the main checkout" '[[ "$(dumped WORK_BRANCH)" == feature/parity-queue && "$(dumped IQ_CUSTOM_DIR)" == "$phys/.claude/issue-queue-custom" ]]'
  reset_case
  RUN_CWD="$ROOT/wt" run_driver next
  check "D1: MISSION_REPO_DIR wins" '[[ "$(dumped IQ_REPO_DIR)" == "$REPO" ]]'
  reset_case
  RUN_CWD="$ROOT/nogit" NO_REPO_ENV=1 run_driver next
  check "D1: no repo and no override exits 2" '[[ $RC == 2 ]] && grep -q "not inside a git repository" <<<"$OUT"'
}

bash_checks() {
  local old; old="$(/bin/bash -c 'echo ${BASH_VERSINFO[0]}')"
  if ((old >= 4)); then
    echo "skip bash < 4 (/bin/bash is $old)"
    return 0
  fi
  reset_case
  OUT="$(/bin/bash "$DRV/mission-driver.sh" next 2>&1)"; RC=$?
  check "bash < 4 exits 64 with a message" '[[ $RC == 64 ]] && grep -q "bash >= 4" <<<"$OUT"'
}

usage_checks() {
  reset_case
  run_driver Nonsense
  check "bad source" '[[ $RC == 64 && "$(sessions)" == 0 && ! -d "$(lockdir)" ]]'
  run_driver next --nope
  check "bad flag" '[[ $RC == 64 ]] && grep -q "usage: mission-driver.sh .*got: next --nope" <<<"$OUT"'
  run_driver --execute
  check "flag with no source is a bad source" '[[ $RC == 64 ]]'
  run_driver next --execute extra
  check "a third argument is a bad flag" '[[ $RC == 64 ]]'
  reset_case 500 1000
  run_driver '#108' --execute
  check "source and flag are exported" '[[ "$(dumped IQ_SOURCE)" == "#108" && "$(dumped IQ_EXECUTE)" == 1 && "$(dumped GH_TIMEOUT)" == 30s ]]'
}

required_files_checks() {
  local cfg="$IQ_CUSTOM_DIR/config.sh"
  cp "$cfg" "$ROOT/config.orig"
  echo 'REQUIRED_FILES=(.claude/queue-policy.md .claude/nope.md)' >>"$cfg"
  reset_case
  run_driver next
  check "REQUIRED_FILES: a missing file exits 2 and names it" '[[ $RC == 2 ]] && grep -q "missing .*/.claude/nope.md" <<<"$OUT"'
  check "REQUIRED_FILES: fails before the lock" '[[ ! -d "$(lockdir)" && "$(sessions)" == 0 && ! -e "$LOGD/morning-report.md" ]]'
  cp "$ROOT/config.orig" "$cfg"
  echo 'REQUIRED_FILES=(.claude/queue-policy.md)' >>"$cfg"
  reset_case
  run_driver next
  check "REQUIRED_FILES: present files pass" '[[ $RC == 0 ]]'
  cp "$ROOT/config.orig" "$cfg"
}

# --- snapshot ----------------------------------------------------------------

snapshot_checks() {
  reset_case
  run_driver next
  local snap pid
  pid="$(dumped pid)"; snap="$LOGD/driver-snapshot/$pid"
  check "snapshot: IQ_DRIVER_DIR is the per-pid copy" '[[ "$(dumped IQ_DRIVER_DIR)" == "$snap" && -f "$snap/lib/env.sh" ]]'
  check "snapshot: the copy is what runs" '[[ "$(dumped arg0)" == "$snap/mission-driver.sh" ]]'
  check "snapshot: IQ_SNAPSHOT is not passed on to hooks (a hook-launched driver snapshots)" '[[ -z "$(dumped IQ_SNAPSHOT)" ]]'
  check "snapshot: tests are not copied" '[[ ! -e "$snap/tests" ]]'
  check "snapshot: IQ_CLAUDE_SHA is the scripts repo head" '[[ "$(dumped IQ_CLAUDE_SHA)" == "$(git -C "$DRV" rev-parse --short HEAD)" ]]'
  reset_case
  EXTRA_ENV=(IQ_SNAPSHOT=1)
  run_driver next
  check "snapshot: IQ_SNAPSHOT=1 does not re-exec" '[[ "$(dumped IQ_DRIVER_DIR)" == "$DRV" && ! -d "$LOGD/driver-snapshot" ]]'
}

prune_checks() {
  local n d
  reset_case
  # Names above the macOS pid ceiling (99998): a live pid is never pruned.
  for n in 1 2 3 4 5 6 7; do
    d="$LOGD/driver-snapshot/99900$n"
    mkdir -p "$d"; touch -t "2000010${n}0000" "$d"
  done
  run_driver next
  local running; running="$(dumped pid)"
  check "prune: keeps the newest 5" '[[ "$(ls "$LOGD/driver-snapshot" | wc -l | tr -d " ")" == 5 ]]'
  check "prune: removes the oldest" '[[ ! -d "$LOGD/driver-snapshot/999001" && ! -d "$LOGD/driver-snapshot/999003" ]]'
  check "prune: keeps the newer ones and the running snapshot" '[[ -d "$LOGD/driver-snapshot/999007" && -d "$LOGD/driver-snapshot/999004" && -d "$LOGD/driver-snapshot/$running" ]]'
  local root="$ROOT/prune"
  for n in 1 2 3 4 5 6 7; do mkdir -p "$root/s$n"; touch -t "2000010${n}0000" "$root/s$n"; done
  (source "$DRV/lib/env.sh" && snapshot_prune "$root" s1)
  check "prune: never removes the running one even when oldest" '[[ -d "$root/s1" && ! -d "$root/s2" && -d "$root/s3" ]]'
  root="$ROOT/prune-live"
  sleep 300 & local live=$!
  mkdir -p "$root/$live"; touch -t 200001010000 "$root/$live"
  for n in 2 3 4 5 6 7; do mkdir -p "$root/s$n"; touch -t "2000010${n}0000" "$root/s$n"; done
  (source "$DRV/lib/env.sh" && snapshot_prune "$root" s7 >/dev/null)
  kill "$live" 2>/dev/null; wait "$live" 2>/dev/null
  check "prune: never removes a live driver's snapshot (a refused launch prunes too)" '[[ -d "$root/$live" && ! -d "$root/s2" ]]'
}

# --- precedence, exit_meaning (subshells over lib/env.sh) --------------------

with_env() { # <env-assignments...> -- <expression>; prints the expression
  local -a e=()
  while [[ "$1" != -- ]]; do e+=("$1"); shift; done
  shift
  env "${UNSET_ENV[@]}" -u CUTOFF_HOUR -u PLAN_TIMEOUT "${e[@]}" \
    "$BASH" -c 'set -euo pipefail; source "$1/lib/env.sh"; IQ_REPO_DIR=/r; IQ_CUSTOM_DIR="$2"; env_load_config; eval "$3"' _ "$DRV" "$CFGDIR" "$1" 2>&1
}

precedence_checks() {
  CFGDIR="$ROOT/cfg"; mkdir -p "$CFGDIR"
  printf '%s\n' 'WORK_BRANCH=cfgbranch' 'CUTOFF_HOUR=5' 'PLAN_MODEL=cfgplan' 'EXEC_TIMEOUT=7h' >"$CFGDIR/config.sh"
  check "precedence: env beats config" '[[ "$(with_env MISSION_BRANCH=envb MISSION_CUTOFF_HOUR=7 -- "echo \$WORK_BRANCH \$CUTOFF_HOUR")" == "envb 7" ]]'
  check "precedence: config beats default" '[[ "$(with_env -- "echo \$WORK_BRANCH \$CUTOFF_HOUR \$PLAN_MODEL \$EXEC_TIMEOUT")" == "cfgbranch 5 cfgplan 7h" ]]'
  check "precedence: defaults" '[[ "$(with_env -- "echo \$EXEC_MODEL \$REVIEW_MODEL \$PLAN_TIMEOUT \$REVIEW_TIMEOUT \$REVIEW \$RULING_ISSUE_LABELS")" == "opus opus 2h 4h on needs-ruling" ]]'
  check "precedence: review model follows the exec model" '[[ "$(with_env MISSION_EXEC_MODEL=m -- "echo \$REVIEW_MODEL")" == m ]]'
  check "precedence: inherited non-MISSION variables do not leak" '[[ "$(with_env PLAN_TIMEOUT=1m -- "echo \$PLAN_TIMEOUT")" == 2h ]]'
  check "precedence: array knobs default to empty under nounset" '[[ "$(with_env -- "echo \${#REQUIRED_FILES[@]} \${#POLICY_FILES[@]} \${#EXTRA_EXIT_MEANINGS[@]}")" == "0 0 0" ]]'
  check "precedence: queue dir defaults to the repo" '[[ "$(with_env -- "echo \$IQ_QUEUE_DIR")" == /r ]]'
  check "precedence: 08 is hour 8" '[[ "$(with_env MISSION_CUTOFF_HOUR=08 -- "echo \$CUTOFF_HOUR \$CUTOFF_LABEL")" == "8 08:00" ]]'
  check "precedence: hour 24 is a usage error" 'with_env MISSION_CUTOFF_HOUR=24 -- true | grep -q "must be 0-23"'
  check "precedence: hour 0 and hour 23 are valid" '[[ "$(with_env MISSION_CUTOFF_HOUR=0 -- "echo \$CUTOFF_LABEL")" == 00:00 && "$(with_env MISSION_CUTOFF_HOUR=23 -- "echo \$CUTOFF_LABEL")" == 23:00 ]]'
  check "precedence: hour abc, -1 and 1.5 are usage errors" 'for h in abc -1 1.5; do with_env MISSION_CUTOFF_HOUR=$h -- true | grep -q "must be 0-23" || exit 1; done'
  check "validate: REVIEW must be on or off" 'with_env MISSION_REVIEW=OFF -- true | grep -q "REVIEW must be on or off, got: OFF"'
  check "validate: a timeout(1) duration" 'with_env MISSION_EXEC_TIMEOUT=12hours -- true | grep -q "EXEC_TIMEOUT must be a timeout(1) duration"'
  check "validate: QUEUE_DIR must be absolute" 'with_env MISSION_QUEUE_DIR=rel/q -- true | grep -q "QUEUE_DIR must be an absolute path"'
  check "validate: an invalid EXEC_ALLOWED_UNTRACKED ERE is refused" '
    printf "%s\n" "WORK_BRANCH=b" "EXEC_ALLOWED_UNTRACKED=\"(unclosed\"" >"$CFGDIR/config.sh"
    with_env -- true | grep -q "EXEC_ALLOWED_UNTRACKED is not a valid ERE"'
  check "validate: declare in config.sh is refused (it would make a function-local copy)" '
    printf "%s\n" "WORK_BRANCH=b" "declare -a POLICY_FILES=(a b)" >"$CFGDIR/config.sh"
    with_env -- true | grep -q "uses declare/typeset/local/readonly"'
  : >"$CFGDIR/config.sh"
  check "precedence: no WORK_BRANCH is blocked" 'with_env -- true | grep -q "WORK_BRANCH is not set"'
}

meaning_checks() {
  local out
  CFGDIR="$ROOT/cfg"; printf 'WORK_BRANCH=b\n' >"$CFGDIR/config.sh"
  out="$(with_env -- 'EXTRA_EXIT_MEANINGS=("11:the next: a cluster" "2:custom"); CUTOFF_LABEL=22:00; for c in 0 2 3 4 5 6 10 11 78 99; do exit_meaning $c; echo; done')"
  local want
  want="$(printf '%s\n' 'finished cleanly' custom 'a planning session ended with no outcome line' \
    'a mission halted, see its issue' 'plan usage limit reached' 'stopped at the 22:00 cutoff' \
    'a brief is waiting for --execute' 'the next: a cluster' 'refused: not on the plan login' 'exited 99')"
  check "exit_meaning: extra entries first, built-ins, then exited <code>" '[[ "$out" == "$want" ]]'
  out="$(with_env -- 'for c in 11 64 143; do exit_meaning $c; echo; done')"
  want="$(printf '%s\n' 'exited 11: the pick-issue hook said hold' 'exited 64: usage error, see the driver output' 'exited 143: stopped by a signal')"
  check "exit_meaning: built-ins for hold, usage and signal" '[[ "$out" == "$want" ]]'
}

# --- guards: lock edge cases, tools, missing loop, ERR trap, dirty sha ---------

guard_checks() {
  reset_case
  mkdir -p "$(lockdir)"; touch -t 200001010000 "$(lockdir)"
  run_driver '#108'
  check "lock: an old lock with no pid is stale and replaced" '[[ $RC == 0 ]] && grep -q "replacing a stale lock (pid none" <<<"$OUT"'
  reset_case
  mkdir -p "$(lockdir)"
  run_driver '#108'
  check "lock: a fresh lock with no pid yet is held (its driver is starting)" '[[ $RC == 2 && -d "$(lockdir)" ]] && grep -q "unknown (starting)" <<<"$OUT"'
  rm -rf "$(lockdir)"
  reset_case
  EXTRA_ENV=(PATH="$STUB_BIN:/usr/bin:/bin")
  run_driver '#108'
  check "tools: a tool missing from PATH blocks with its name" '[[ $RC == 2 ]] && grep -Eq "(jq|node|claude) is not on PATH" <<<"$OUT"'
  reset_case
  EXTRA_ENV=(MISSION_CUTOFF_EPOCH='a[0]')
  run_driver '#108'
  check "cutoff: a non-numeric MISSION_CUTOFF_EPOCH is a usage error" '[[ $RC == 64 ]] && grep -q "MISSION_CUTOFF_EPOCH must be epoch seconds" <<<"$OUT"'
  reset_case
  EXTRA_ENV=(FAKE_LOOP_FAIL=1)
  run_driver next
  check "ERR trap: an unexpected failure names the command and line" '[[ $RC == 1 ]] && grep -q "error: '"'"'false'"'"' failed with exit 1 at zz_fake_loop.sh:" <<<"$OUT"'
  echo 'unset -f run_loop' >"$DRV/lib/zzz_no_loop.sh"
  reset_case
  run_driver next
  rm -f "$DRV/lib/zzz_no_loop.sh"
  check "entry: no run_loop blocks instead of finishing cleanly" '[[ $RC == 2 ]] && grep -q "no run_loop" <<<"$OUT"'
  echo "# edit" >>"$DRV/session.sh"
  reset_case
  run_driver next
  git -C "$DRV" checkout -q -- session.sh
  check "snapshot: uncommitted driver edits mark the sha -dirty" '[[ "$(dumped IQ_CLAUDE_SHA)" == "$(git -C "$DRV" rev-parse --short HEAD)-dirty" ]]'
}

# --- run ---------------------------------------------------------------------

setup_fixture inplace P
make_driver_copy
lock_checks "P:"
report_contract_checks
signal_checks
cutoff_checks "P:" 02:00 01:59
saturday_checks "P:" 02:00
repo_checks
bash_checks
usage_checks
snapshot_checks
prune_checks
precedence_checks
meaning_checks
guard_checks
fixture_cleanup

setup_fixture worktree D
CUTOFF_BASE=$CUTOFF_BASE_22
lock_checks "D:"
d_cutoff_epoch_seam
cutoff_checks "D:" 22:00 21:59
saturday_checks "D:" 22:00
required_files_checks
reset_case
run_driver next
check "D: queue tree comes from QUEUE_DIR" '[[ "$(dumped IQ_QUEUE_DIR)" == "$QUEUE" ]]'
# --- direct exec: pointer scripts and hooks exec these files, never via bash ---
check 'entry and session helper are executable' '[[ -x "$SCRIPTS/mission-driver.sh" && -x "$SCRIPTS/session.sh" ]]'
check 'git records the exec bit on both' \
  '[[ "$(git -C "$SCRIPTS" ls-files -s mission-driver.sh session.sh | cut -d" " -f1 | sort -u)" == 100755 ]]'
OUT="$(env MISSION_REPO_DIR=/nonexistent "$SCRIPTS/mission-driver.sh" Bad_Source 2>&1)"; RC=$?
check 'a pointer-style direct exec reaches the driver (usage 64, not 126)' '[[ $RC == 64 ]]'

summary
