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
#   say <text...>            log one line, "[mission-driver] <text>", to stdout.
#   exit_meaning <code>      print the sentence for an exit code. Order: the
#                            EXTRA_EXIT_MEANINGS entry "code:text" first, then
#                            the built-ins (0, 2, 3, 4, 5, 6, 10, 78), then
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
#   next_cutoff_epoch        print the next CUTOFF_HOUR:00 (local) as epoch
#                            seconds; MISSION_CUTOFF_EPOCH overrides (tests).
#   acquire_lock             mkdir $LOCK_DIR; live holder -> exit EXIT_BLOCKED
#                            (lock untouched); dead holder -> stale, replaced.
#                            Then installs `trap finish EXIT` and TERM/INT ->
#                            exit EXIT_SIGNAL (never before the lock is held).
#   require_files            every REQUIRED_FILES entry must exist, else exit 2.
#   parse_usage <args...>    set IQ_SOURCE (next|#N|mode word) and IQ_EXECUTE;
#                            usage errors exit EXIT_USAGE.
# Setup steps (called in this order by mission-driver.sh):
#   env_resolve_repo         IQ_REPO_DIR, IQ_CUSTOM_DIR, LOG_DIR, LOCK_DIR,
#                            REPORT_PATH. MISSION_REPO_DIR wins over the
#                            git-common-dir parent of the cwd (D1).
#   snapshot_exec <args...>  copy scripts/ (minus tests/) to
#                            $LOG_DIR/driver-snapshot/<pid>/, prune to the newest
#                            5 (never the running one) and exec the copy with
#                            IQ_SNAPSHOT=1. Sets IQ_CLAUDE_SHA first.
#   env_load_config          source config.sh, then env > config > default.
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

FINISH_NOTE=''
GH_TIMEOUT="${GH_TIMEOUT:-30s}"

say() { printf '[mission-driver] %s\n' "$*"; }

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
    "$EXIT_NOT_PLAN_LOGIN") printf 'refused: not on the plan login' ;;
    *) printf 'exited %s' "$code" ;;
  esac
}

# Never lets a report problem change the driver's outcome.
write_report() {
  local script="$IQ_DRIVER_DIR/$REPORT_SCRIPT_NAME"
  if [[ ! -f "$script" ]]; then
    say "morning report failed to write: $script not found"
    return 0
  fi
  (cd "$IQ_QUEUE_DIR" 2>/dev/null &&
    MISSION_BRANCH="$WORK_BRANCH" IQ_CUSTOM_DIR="$IQ_CUSTOM_DIR" \
      IQ_DRIVER_DIR="$IQ_DRIVER_DIR" IQ_CLAUDE_SHA="${IQ_CLAUDE_SHA:-unknown}" \
      node "$script" "$REPORT_PATH" "$1") ||
    say "morning report failed to write"
}

finish() {
  local code=$?
  rm -rf "${LOCK_DIR:?}"
  write_report "$(exit_meaning "$code"), $(date '+%a %H:%M')${FINISH_NOTE:+; $FINISH_NOTE}"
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
  _pick EXEC_MODEL MISSION_EXEC_MODEL fable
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

env_validate() {
  if [[ -z "$WORK_BRANCH" ]]; then
    say "blocked: WORK_BRANCH is not set (config.sh or MISSION_BRANCH)"
    return "$EXIT_BLOCKED"
  fi
  if [[ ! "$CUTOFF_HOUR" =~ ^[0-9]{1,2}$ ]] || ((10#$CUTOFF_HOUR > 23)); then
    say "CUTOFF_HOUR must be 0-23, got: $CUTOFF_HOUR"
    return "$EXIT_USAGE"
  fi
  CUTOFF_HOUR=$((10#$CUTOFF_HOUR))
  CUTOFF_LABEL="$(printf '%02d:00' "$CUTOFF_HOUR")"
}

# Config is data only and is sourced once. Inherited variables of the same name
# are dropped first so only config, MISSION_* env and defaults take part.
env_load_config() {
  local name config="$IQ_CUSTOM_DIR/$CONFIG_NAME"
  for name in "${CONFIG_SCALARS[@]}" "${CONFIG_ARRAYS[@]}"; do
    unset "$name"
  done
  if [[ -f "$config" ]]; then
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
    say "unknown argument: ${2:-}"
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

# ---- snapshot --------------------------------------------------------------

snapshot_copy() { # src-dir dest-dir; the tests are not needed at run time
  local item
  for item in "$1"/*; do
    [[ "$(basename "$item")" == "$TESTS_DIRNAME" ]] && continue
    cp -R "$item" "$2/"
  done
  return 0
}

# Keeps the newest SNAPSHOT_KEEP entries of <root>; <running> is never removed.
snapshot_prune() {
  local root="$1" running="$2" name idx=0
  # shellcheck disable=SC2012
  while IFS= read -r name; do
    idx=$((idx + 1))
    if ((idx > SNAPSHOT_KEEP)) && [[ "$name" != "$running" ]]; then
      rm -rf "${root:?}/$name"
    fi
  done < <(ls -1t "$root")
  return 0
}

snapshot_exec() {
  local root="$LOG_DIR/$SNAPSHOT_SUBDIR" snap
  snap="$root/$$"
  mkdir -p "$root"
  rm -rf "${snap:?}"
  mkdir "$snap"
  snapshot_copy "$IQ_DRIVER_DIR" "$snap"
  snapshot_prune "$root" "$$"
  IQ_CLAUDE_SHA="$(git -C "$IQ_DRIVER_DIR" rev-parse --short HEAD 2>/dev/null || echo unknown)"
  export IQ_SNAPSHOT=1 IQ_CLAUDE_SHA
  exec "$BASH" "$snap/mission-driver.sh" "$@"
}

# ---- lock, cutoff ----------------------------------------------------------

# Two drivers would commit over each other. A lock left by a dead one is stale.
# The traps go in only once the lock is ours: a loser must not remove it.
acquire_lock() {
  local holder
  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    holder="$(cat "$LOCK_DIR/pid" 2>/dev/null || true)"
    if [[ -n "$holder" ]] && kill -0 "$holder" 2>/dev/null; then
      say "blocked: another driver is running as pid $holder"
      exit "$EXIT_BLOCKED"
    fi
    rm -rf "${LOCK_DIR:?}"
    mkdir "$LOCK_DIR"
  fi
  printf '%s\n' "$$" >"$LOCK_DIR/pid"
  trap finish EXIT
  trap 'exit "$EXIT_SIGNAL"' TERM INT
}

# The first CUTOFF_HOUR:00 local after now, as epoch seconds.
next_cutoff_epoch() {
  local today now
  if [[ -n "${MISSION_CUTOFF_EPOCH:-}" ]]; then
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

past_cutoff() { (($(date +%s) >= IQ_CUTOFF_EPOCH)); }

stop_at_cutoff() {
  if past_cutoff; then
    say "cutoff: it is past $CUTOFF_LABEL, so no mission starts"
    exit "$EXIT_CUTOFF"
  fi
  return 0
}
