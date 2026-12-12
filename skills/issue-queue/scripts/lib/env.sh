#!/usr/bin/env bash
# Shared driver environment: constants, repo/config resolution, snapshot, lock,
# cutoff, usage parsing and the say/exit_meaning/finish/write_report plumbing.
# Sourced by mission-driver.sh (and by tests); safe to source twice. Defines
# functions and constants only; it never exits or runs anything at source time.
# Nothing here sets shell options: the entry script owns `set -euo pipefail`.
#
# Exit-code constants (readonly): EXIT_OK=0 EXIT_BLOCKED=2 EXIT_NO_OUTCOME=3
#   EXIT_HALTED=4 EXIT_PLAN_LIMIT=5 EXIT_CUTOFF=6 EXIT_WAITING=10 EXIT_HOLD=11
#   EXIT_USAGE=64 EXIT_NOT_PLAN_LOGIN=78 EXIT_SIGNAL=143.
#
# Shared helpers (other libs may call these):
#   say <text...>            log one line, "[mission-driver] HH:MM:SS <text>",
#                            to stdout.
#   exit_meaning <code>      print the sentence for an exit code. Order: the
#                            EXTRA_EXIT_MEANINGS entry "code:text" first, then
#                            the built-ins (0, 2, 3, 4, 5, 6, 10, 11, 64, 78,
#                            143), then
#                            "exited <code>". Needs CUTOFF_LABEL for code 6.
#   write_report <status>    run `node $IQ_DRIVER_DIR/mission-report.mjs
#                            $REPORT_PATH <status>` in $IQ_QUEUE_DIR with
#                            MISSION_BRANCH, IQ_CUSTOM_DIR, IQ_DRIVER_DIR and
#                            IQ_CLAUDE_SHA set. A missing script, missing queue
#                            tree or node failure only logs; never changes the
#                            driver's exit.
#   finish                   EXIT trap body (installed by acquire_lock): keeps
#                            the exit code, removes the lock, writes the report
#                            with "<exit_meaning>, <Day HH:MM>[; $FINISH_NOTE]",
#                            logs the report path, exits with the same code.
#   past_cutoff              status 0 when now >= IQ_CUTOFF_EPOCH (one clock read).
#   stop_at_cutoff           if past_cutoff: log and exit EXIT_CUTOFF.
#   set_cutoff               set IQ_CUTOFF_EPOCH for this launch; on a Saturday
#                            that is Monday 02:00, and CUTOFF_LABEL says so.
#   next_cutoff_epoch        print the next CUTOFF_HOUR:00 (local) as epoch
#                            seconds; MISSION_CUTOFF_EPOCH overrides (tests).
#   acquire_lock             mkdir $LOCK_DIR; live holder (or an empty pid in a
#                            lock under a minute old) -> exit EXIT_BLOCKED, lock
#                            untouched; dead holder -> stale, moved aside in one
#                            rename and replaced (a lost race -> EXIT_BLOCKED).
#                            Then installs `trap finish EXIT` and TERM/INT ->
#                            exit EXIT_SIGNAL (never before the lock is held).
#   require_files            every REQUIRED_FILES entry must exist, else exit 2.
#   require_tools            git gh jq node claude timeout on PATH, else exit 2.
#   parse_usage <args...>    set IQ_SOURCE (next|#N|mode word) and IQ_EXECUTE;
#                            usage errors exit EXIT_USAGE.
# Setup steps (called in this order by mission-driver.sh):
#   env_resolve_repo         IQ_REPO_DIR, IQ_CUSTOM_DIR, LOG_DIR, LOCK_DIR,
#                            REPORT_PATH. MISSION_REPO_DIR wins over the
#                            git-common-dir parent of the cwd (D1).
#   snapshot_exec <args...>  copy scripts/ (minus tests/) to
#                            $LOG_DIR/driver-snapshot/<pid>/, prune to the newest
#                            5 (never the running one, never a live driver's) and
#                            exec the copy with IQ_SNAPSHOT=1. Sets IQ_CLAUDE_SHA
#                            first (<sha>[-dirty]).
#   env_load_config          source config.sh (plain assignments only), then
#                            env > config > default, then validate (REVIEW on|off,
#                            durations, CUTOFF_HOUR, absolute QUEUE_DIR, a valid
#                            EXEC_ALLOWED_UNTRACKED ERE: else exit 64).
#   env_export               export the IQ_* contract variables.
# Variables set for other code (not exported unless named IQ_*/GH_TIMEOUT):
#   config knobs (WORK_BRANCH, QUEUE_DIR, CUTOFF_HOUR, PLAN/EXEC/REVIEW_MODEL,
#   *_TIMEOUT, REVIEW, SETTINGS_FILE, POLICY_FILES, WORKTREE_LINKS,
#   EXEC_ALLOWED_UNTRACKED, EXEC_PROMPT_EXTRA, RULING_ISSUE_LABELS,
#   REQUIRED_FILES, EXTRA_EXIT_MEANINGS), CUTOFF_LABEL ("02:00"), LOG_DIR,
#   LOCK_DIR, REPORT_PATH, FINISH_NOTE (text appended to the final status).

# Constants are shared with other libs and hooks, not all used here.
# shellcheck disable=SC2034
[[ -n "${IQ_ENV_LOADED:-}" ]] && return 0
IQ_ENV_LOADED=1

readonly EXIT_OK=0 EXIT_BLOCKED=2 EXIT_NO_OUTCOME=3 EXIT_HALTED=4
readonly EXIT_PLAN_LIMIT=5 EXIT_CUTOFF=6 EXIT_WAITING=10 EXIT_HOLD=11
readonly EXIT_USAGE=64 EXIT_NOT_PLAN_LOGIN=78 EXIT_SIGNAL=143
readonly SATURDAY=6 # as printed by date +%u

readonly CUSTOM_REL=.claude/issue-queue-custom
readonly LOG_REL=.claude/mission-logs
readonly CONFIG_NAME=config.sh
readonly LOCK_NAME=driver.lock
readonly REPORT_NAME=morning-report.md
readonly REPORT_SCRIPT_NAME=mission-report.mjs
readonly SNAPSHOT_SUBDIR=driver-snapshot
readonly SNAPSHOT_KEEP=5
readonly TESTS_DIRNAME=tests
readonly EXECUTE_FLAG=--execute
readonly SOURCE_PATTERN='^(next|#[0-9]+|[a-z][a-z-]*)$'
readonly CONFIG_SCALARS=(WORK_BRANCH QUEUE_DIR CUTOFF_HOUR PLAN_MODEL EXEC_MODEL
  REVIEW_MODEL PLAN_TIMEOUT EXEC_TIMEOUT REVIEW_TIMEOUT REVIEW SETTINGS_FILE
  EXEC_ALLOWED_UNTRACKED EXEC_PROMPT_EXTRA RULING_ISSUE_LABELS)
readonly CONFIG_ARRAYS=(POLICY_FILES WORKTREE_LINKS REQUIRED_FILES
  EXTRA_EXIT_MEANINGS)
readonly CONFIG_TIMEOUTS=(PLAN_TIMEOUT EXEC_TIMEOUT REVIEW_TIMEOUT)
# timeout(1) durations: a number with an optional s/m/h/d suffix.
readonly DURATION_PATTERN='^[0-9]+(\.[0-9]+)?[smhd]?$'
readonly REVIEW_PATTERN='^(on|off)$'
readonly DIGITS_PATTERN='^[0-9]+$'
# Config is sourced inside a function: these would make function-local copies.
readonly CONFIG_LOCAL_PATTERN='^[[:space:]]*(declare|typeset|local|readonly)[[:space:]]'
readonly REQUIRED_TOOLS=(git gh jq node claude timeout)
# The report runs inside the EXIT trap; its gh/git calls carry their own 30s caps.
readonly REPORT_TIMEOUT=5m
# An empty pid file in a lock younger than this (minutes) belongs to a driver
# that has not written its pid yet.
readonly LOCK_GRACE_MINUTES=1
readonly TIME_FMT='+%a %H:%M'

FINISH_NOTE=''
GH_TIMEOUT="${GH_TIMEOUT:-30s}"

# The time comes from printf's builtin %()T, not date(1): tests script date reads.
say() { printf '[mission-driver] %(%H:%M:%S)T %s\n' -1 "$*"; }

# ---- exit meaning, report, finish -----------------------------------------

exit_meaning() {
  local code="$1" entry
  for entry in ${EXTRA_EXIT_MEANINGS[@]+"${EXTRA_EXIT_MEANINGS[@]}"}; do
    if [[ "${entry%%:*}" == "$code" ]]; then
      printf '%s' "${entry#*:}"
      return 0
    fi
  done
  case "$code" in
    "$EXIT_OK") printf 'finished cleanly' ;;
    "$EXIT_BLOCKED") printf 'blocked, see the driver output' ;;
    "$EXIT_NO_OUTCOME") printf 'a planning session ended with no outcome line' ;;
    "$EXIT_HALTED") printf 'a mission halted, see its issue' ;;
    "$EXIT_PLAN_LIMIT") printf 'plan usage limit reached' ;;
    "$EXIT_CUTOFF") printf 'stopped at the %s cutoff' "$CUTOFF_LABEL" ;;
    "$EXIT_WAITING") printf 'a brief is waiting for --execute' ;;
    "$EXIT_HOLD") printf 'exited 11: the pick-issue hook said hold' ;;
    "$EXIT_USAGE") printf 'exited 64: usage error, see the driver output' ;;
    "$EXIT_NOT_PLAN_LOGIN") printf 'refused: not on the plan login' ;;
    "$EXIT_SIGNAL") printf 'exited 143: stopped by a signal' ;;
    *) printf 'exited %s' "$code" ;;
  esac
}

# Never lets a report problem change the driver's outcome.
write_report() {
  local script="$IQ_DRIVER_DIR/$REPORT_SCRIPT_NAME" rc=0
  if [[ ! -f "$script" ]]; then
    say "morning report failed to write: $script not found"
    return 0
  fi
  if [[ ! -d "$IQ_QUEUE_DIR" ]]; then
    say "morning report failed to write: no queue tree at $IQ_QUEUE_DIR"
    return 0
  fi
  (cd "$IQ_QUEUE_DIR" &&
    MISSION_BRANCH="$WORK_BRANCH" IQ_CUSTOM_DIR="$IQ_CUSTOM_DIR" \
      IQ_DRIVER_DIR="$IQ_DRIVER_DIR" IQ_CLAUDE_SHA="${IQ_CLAUDE_SHA:-unknown}" \
      IQ_LOG_DIR="$LOG_DIR" \
      timeout "$REPORT_TIMEOUT" node "$script" "$REPORT_PATH" "$1") || rc=$?
  ((rc == 0)) || say "morning report failed to write (node exited $rc)"
  return 0
}

finish() {
  local code=$?
  rm -rf "${LOCK_DIR:?}"
  write_report "$(exit_meaning "$code"), $(date "$TIME_FMT")${FINISH_NOTE:+; $FINISH_NOTE}"
  say "morning report: $REPORT_PATH"
  exit "$code"
}

# ---- repo, config ----------------------------------------------------------

env_resolve_repo() {
  local common
  if [[ -n "${MISSION_REPO_DIR:-}" ]]; then
    IQ_REPO_DIR="$MISSION_REPO_DIR"
  else
    common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || {
      say "blocked: not inside a git repository (set MISSION_REPO_DIR)"
      return "$EXIT_BLOCKED"
    }
    IQ_REPO_DIR="$(dirname "$common")"
  fi
  IQ_CUSTOM_DIR="$IQ_REPO_DIR/$CUSTOM_REL"
  LOG_DIR="${MISSION_LOG_DIR:-$IQ_REPO_DIR/$LOG_REL}"
  LOCK_DIR="$LOG_DIR/$LOCK_NAME"
  REPORT_PATH="$LOG_DIR/$REPORT_NAME"
}

# pick VAR ENVNAME DEFAULT: env value, else config value, else default.
_pick() {
  local var="$1" envname="$2" default="$3" cfg="${!1:-}"
  printf -v "$var" '%s' "${!envname:-${cfg:-$default}}"
}

_default() { printf -v "$1" '%s' "${!1:-$2}"; }

env_apply_defaults() {
  local name
  _pick WORK_BRANCH MISSION_BRANCH ''
  _pick QUEUE_DIR MISSION_QUEUE_DIR ''
  _pick CUTOFF_HOUR MISSION_CUTOFF_HOUR 2
  _pick PLAN_MODEL MISSION_PLAN_MODEL opus
  _pick EXEC_MODEL MISSION_EXEC_MODEL opus
  _pick REVIEW_MODEL MISSION_REVIEW_MODEL "$EXEC_MODEL"
  _pick PLAN_TIMEOUT MISSION_PLAN_TIMEOUT 2h
  _pick EXEC_TIMEOUT MISSION_EXEC_TIMEOUT 12h
  _pick REVIEW_TIMEOUT MISSION_REVIEW_TIMEOUT 4h
  _pick REVIEW MISSION_REVIEW on
  _default RULING_ISSUE_LABELS needs-ruling
  for name in SETTINGS_FILE EXEC_ALLOWED_UNTRACKED EXEC_PROMPT_EXTRA; do
    _default "$name" ''
  done
  for name in "${CONFIG_ARRAYS[@]}"; do
    [[ -n "$(declare -p "$name" 2>/dev/null)" ]] || declare -ag "$name=()"
  done
}

# _env_bad <exit> <message>: say the message and return the exit code.
_env_bad() { say "$2"; return "$1"; }

_env_validate_timeouts() {
  local name
  for name in "${CONFIG_TIMEOUTS[@]}"; do
    [[ "${!name}" =~ $DURATION_PATTERN ]] ||
      _env_bad "$EXIT_USAGE" "$name must be a timeout(1) duration such as 30m or 2h, got: ${!name}" || return $?
  done
}

# An invalid ERE would make grep fail and every dirty tree read as clean.
_env_validate_untracked() {
  local rc=0
  [[ -n "$EXEC_ALLOWED_UNTRACKED" ]] || return 0
  grep -Eq -e "$EXEC_ALLOWED_UNTRACKED" </dev/null 2>/dev/null || rc=$?
  ((rc <= 1)) || _env_bad "$EXIT_USAGE" "EXEC_ALLOWED_UNTRACKED is not a valid ERE: $EXEC_ALLOWED_UNTRACKED"
}

_env_validate_hour() {
  if [[ ! "$CUTOFF_HOUR" =~ ^[0-9]{1,2}$ ]] || ((10#$CUTOFF_HOUR > 23)); then
    _env_bad "$EXIT_USAGE" "CUTOFF_HOUR must be 0-23, got: $CUTOFF_HOUR"
    return
  fi
  CUTOFF_HOUR=$((10#$CUTOFF_HOUR))
  CUTOFF_LABEL="$(printf '%02d:00' "$CUTOFF_HOUR")"
}

_env_validate_switches() {
  [[ "$REVIEW" =~ $REVIEW_PATTERN ]] ||
    _env_bad "$EXIT_USAGE" "REVIEW must be on or off, got: $REVIEW" || return
  [[ -z "$QUEUE_DIR" || "$QUEUE_DIR" == /* ]] ||
    _env_bad "$EXIT_USAGE" "QUEUE_DIR must be an absolute path, got: $QUEUE_DIR"
}

env_validate() {
  [[ -n "$WORK_BRANCH" ]] ||
    _env_bad "$EXIT_BLOCKED" "blocked: WORK_BRANCH is not set (config.sh or MISSION_BRANCH)" || return
  _env_validate_hour || return
  _env_validate_switches || return
  _env_validate_timeouts || return
  _env_validate_untracked
}

# config.sh is sourced inside a function, so declare/local/readonly there would
# make copies that vanish on return: refuse them before sourcing.
_env_config_lint() {
  if grep -Eq "$CONFIG_LOCAL_PATTERN" "$1"; then
    say "blocked: $1 uses declare/typeset/local/readonly; use plain assignments"
    return "$EXIT_BLOCKED"
  fi
}


# Config is data only and is sourced once. Inherited variables of the same name
# are dropped first so only config, MISSION_* env and defaults take part.
env_load_config() {
  local name config="$IQ_CUSTOM_DIR/$CONFIG_NAME"
  for name in "${CONFIG_SCALARS[@]}" "${CONFIG_ARRAYS[@]}"; do
    unset "$name"
  done
  if [[ -f "$config" ]]; then
    _env_config_lint "$config" || return $?
    # shellcheck source=/dev/null
    source "$config" || {
      say "blocked: $config failed to load"
      return "$EXIT_BLOCKED"
    }
  fi
  env_apply_defaults
  env_validate || return $?
  IQ_QUEUE_DIR="${QUEUE_DIR:-$IQ_REPO_DIR}"
  IQ_WORK_BRANCH="$WORK_BRANCH"
}

env_export() {
  IQ_LOG_DIR="$LOG_DIR"
  export IQ_REPO_DIR IQ_QUEUE_DIR IQ_CUSTOM_DIR IQ_WORK_BRANCH IQ_LOG_DIR \
    IQ_DRIVER_DIR IQ_SOURCE IQ_EXECUTE GH_TIMEOUT
}

# ---- usage, required files -------------------------------------------------

parse_usage() {
  IQ_SOURCE="${1:-next}"
  IQ_EXECUTE=0
  if (($# > 2)) || { (($# == 2)) && [[ "$2" != "$EXECUTE_FLAG" ]]; }; then
    say "usage: mission-driver.sh [next|#<issue>|<mode-word>] [$EXECUTE_FLAG]; got: $*"
    exit "$EXIT_USAGE"
  fi
  (($# == 2)) && IQ_EXECUTE=1
  if [[ ! "$IQ_SOURCE" =~ $SOURCE_PATTERN ]]; then
    say "source must be next, #<issue> or a mode word, got: $IQ_SOURCE"
    exit "$EXIT_USAGE"
  fi
  return 0
}

require_files() {
  local f path
  for f in ${REQUIRED_FILES[@]+"${REQUIRED_FILES[@]}"}; do
    path="$f"
    [[ "$f" == /* ]] || path="$IQ_REPO_DIR/$f"
    if [[ ! -f "$path" ]]; then
      say "blocked: missing $path"
      exit "$EXIT_BLOCKED"
    fi
  done
}

# A missing tool would otherwise surface as exit 127 hours into a run.
require_tools() {
  local tool
  for tool in "${REQUIRED_TOOLS[@]}"; do
    command -v "$tool" >/dev/null 2>&1 && continue
    say "blocked: $tool is not on PATH (timeout is GNU coreutils: brew install coreutils)"
    exit "$EXIT_BLOCKED"
  done
}

# ---- snapshot --------------------------------------------------------------

snapshot_copy() { # src-dir dest-dir; the tests are not needed at run time
  local item
  for item in "$1"/*; do
    [[ "$(basename "$item")" == "$TESTS_DIRNAME" ]] && continue
    cp -R "$item" "$2/"
  done
  return 0
}

# A snapshot dir is named by its driver's pid; a live one is still in use
# (launches refused by the lock also snapshot first, and must not prune it).
_snapshot_live() { [[ "$1" =~ $DIGITS_PATTERN ]] && kill -0 "$1" 2>/dev/null; }

# Keeps the newest SNAPSHOT_KEEP entries of <root>; <running> and any snapshot
# of a live driver are never removed.
snapshot_prune() {
  local root="$1" running="$2" name idx=0
  # shellcheck disable=SC2012
  while IFS= read -r name; do
    idx=$((idx + 1))
    ((idx > SNAPSHOT_KEEP)) || continue
    if [[ "$name" == "$running" ]] || _snapshot_live "$name"; then continue; fi
    rm -rf "${root:?}/$name"
    say "pruned driver snapshot $name"
  done < <(ls -1t "$root")
  return 0
}

# The ~/.claude sha the snapshot was copied from; -dirty when the scripts had
# uncommitted edits, so the report never names code that did not run.
snapshot_sha() {
  local sha
  sha="$(git -C "$1" rev-parse --short HEAD 2>/dev/null)" || { echo unknown; return 0; }
  [[ -z "$(git -C "$1" status --porcelain -- . 2>/dev/null)" ]] || sha="$sha-dirty"
  printf '%s\n' "$sha"
}

snapshot_exec() {
  local root="$LOG_DIR/$SNAPSHOT_SUBDIR" snap
  snap="$root/$$"
  mkdir -p "$root"
  rm -rf "${snap:?}"
  mkdir "$snap"
  snapshot_copy "$IQ_DRIVER_DIR" "$snap"
  snapshot_prune "$root" "$$"
  IQ_CLAUDE_SHA="$(snapshot_sha "$IQ_DRIVER_DIR")"
  export IQ_SNAPSHOT=1 IQ_CLAUDE_SHA
  exec "$BASH" "$snap/mission-driver.sh" "$@"
}

# ---- lock, cutoff ----------------------------------------------------------

# Two drivers would commit over each other. A lock left by a dead one is stale.
# The traps go in only once the lock is ours: a loser must not remove it.
# _lock_live: the holder in LOCK_HOLDER is running, or the lock is too young to
# have its pid yet (mkdir and the pid write are two steps).
_lock_live() {
  LOCK_HOLDER="$(cat "$LOCK_DIR/pid" 2>/dev/null || true)"
  if [[ -z "$LOCK_HOLDER" ]]; then
    [[ -n "$(find "$LOCK_DIR" -maxdepth 0 -mmin "-$LOCK_GRACE_MINUTES" 2>/dev/null)" ]]
    return
  fi
  [[ "$LOCK_HOLDER" =~ $DIGITS_PATTERN ]] && ((LOCK_HOLDER > 1)) && kill -0 "$LOCK_HOLDER" 2>/dev/null
}

# _lock_take_stale: move the stale lock aside in one rename (two takers cannot
# both win it), then claim a fresh one; losing either race is a block.
_lock_take_stale() {
  local aside="$LOCK_DIR.stale.$$"
  say "replacing a stale lock (pid ${LOCK_HOLDER:-none} is not running)"
  if mv "$LOCK_DIR" "$aside" 2>/dev/null; then
    rm -rf "${aside:?}"
  fi
  mkdir "$LOCK_DIR" 2>/dev/null || {
    say "blocked: another driver took the lock first"
    exit "$EXIT_BLOCKED"
  }
}

acquire_lock() {
  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    if _lock_live; then
      say "blocked: another driver is running as pid ${LOCK_HOLDER:-unknown (starting)}"
      exit "$EXIT_BLOCKED"
    fi
    _lock_take_stale
  fi
  printf '%s\n' "$$" >"$LOCK_DIR/pid"
  trap finish EXIT
  # Stop a running claude session too (lib/session.sh), not only the driver.
  trap 'declare -F stop_session >/dev/null && stop_session; exit "$EXIT_SIGNAL"' TERM INT
}

# The first CUTOFF_HOUR:00 local after now, as epoch seconds. BSD date (-v);
# the driver targets macOS only (GNU date would need -d).
next_cutoff_epoch() {
  local today now
  if [[ -n "${MISSION_CUTOFF_EPOCH:-}" ]]; then
    # Test seam (tests script the clock); validated so it cannot reach (( )).
    [[ "$MISSION_CUTOFF_EPOCH" =~ $DIGITS_PATTERN ]] || {
      echo "mission-driver: MISSION_CUTOFF_EPOCH must be epoch seconds, got: $MISSION_CUTOFF_EPOCH" >&2
      return "$EXIT_USAGE"
    }
    printf '%s\n' "$MISSION_CUTOFF_EPOCH"
    return 0
  fi
  today="$(date -v"${CUTOFF_HOUR}"H -v0M -v0S +%s)"
  now="$(date +%s)"
  if ((now < today)); then
    printf '%s\n' "$today"
  else
    date -v+1d -v"${CUTOFF_HOUR}"H -v0M -v0S +%s
  fi
}

# A queue launched on a Saturday runs through Sunday, when the maintainer is off
# and the plan quota is otherwise unused, so it ignores the project's
# CUTOFF_HOUR. MISSION_CUTOFF_EPOCH still wins.
set_cutoff() {
  if [[ -z "${MISSION_CUTOFF_EPOCH:-}" && "$(date +%u)" == "$SATURDAY" ]]; then
    CUTOFF_LABEL='Monday 02:00'
    IQ_CUTOFF_EPOCH="$(date -v+2d -v2H -v0M -v0S +%s)"
  else
    IQ_CUTOFF_EPOCH="$(next_cutoff_epoch)"
  fi
}

past_cutoff() { (($(date +%s) >= IQ_CUTOFF_EPOCH)); }

say_cutoff() { say "cutoff: it is past $CUTOFF_LABEL, so no mission starts"; }

stop_at_cutoff() {
  if past_cutoff; then
    say_cutoff
    exit "$EXIT_CUTOFF"
  fi
  return 0
}
