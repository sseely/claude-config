#!/usr/bin/env bash
# Planning stage: pick an issue (project `pick-issue` hook or default `next`),
# run the plan session, interpret its outcome line, park/relabel.
# Source after lib/env.sh, lib/session.sh, lib/hooks.sh and lib/labels.sh.
#
# Expects (not defined here): say, run_claude, outcome_of, report_run,
# session_log via session.sh; run_hook/HOOK_OUT/HOOK_RAN via hooks.sh; label
# names, GH_LIST_LIMIT, wait_for_planned, label_wait_cause via labels.sh;
# EXIT_* constants; IQ_SOURCE, IQ_EXECUTE, WORK_BRANCH, PLAN_MODEL,
# PLAN_TIMEOUT, LOG_DIR, GH_TIMEOUT.
#
# Convention: nothing here is meant to run inside `$(...)`; results come back in
# globals, and the 5/78 exits of sessions and hooks propagate straight out.
#
# API
#   planned_issue            print the open `queue:planned` issue: the lowest
#                            number when IQ_SOURCE is next, else IQ_SOURCE's
#                            number if it carries the label; empty otherwise.
#                            Non-zero when gh fails or answers a non-number.
#   brief_of <issue>         print the last plans/<x>/README.md named in the
#                            issue's comments by this gh account (the planner
#                            posts as it; other commenters cannot pick a brief).
#                            Returns 1 when none is named, 2 when gh fails.
#   pick_issue [pass]        sets PICKED to `next`, `#N` or `done`. A named
#                            source (#N) is returned as is and runs no hook.
#                            Source next runs the pick-issue hook with IQ_PASS=<pass>
#                            (default 1); absent hook = next. `hold <text>` ->
#                            FINISH_NOTE=hold: <text>, exit EXIT_HOLD (11). A
#                            non-zero hook exit or any other stdout (empty,
#                            several lines, unknown word) -> exit EXIT_BLOCKED (2),
#                            quoting the output. Hook exit 5/78 passes through.
#   plan_once <source>       one plan session for <source> (`#N` or `next`) with
#                            --branch $WORK_BRANCH; sets PLAN_OUTCOME (the
#                            PLAN-MISSION line without its prefix, empty when
#                            absent). A non-zero claude exit is only logged.
#   park_issue <outcome>     "parked #N <reason>": relabel N queue:ready ->
#                            needs-ruling, then exit EXIT_BLOCKED unless
#                            IQ_SOURCE is next (a named issue stops the run).
#                            A line without a number, or a failed relabel,
#                            exits EXIT_NO_OUTCOME / EXIT_BLOCKED.
#   handle_outcome <outcome> interprets PLAN_OUTCOME; sets PLAN_RESULT:
#                              execute  ready + --execute: PLAN_BRIEF is the path
#                                       from the ready line, PLAN_ISSUE the issue
#                              done     planner says the queue is done
#                              parked   issue parked (source next): loop on
#                            and exits itself for: ready without --execute (0),
#                            waiting (10), blocked (2), no/unknown outcome (3).
#                            D10: the brief comes from the ready line, and
#                            execute_planned runs PLAN_BRIEF for PLAN_ISSUE. The
#                            issue number is the picked #N; for source next the
#                            planned listing is polled until it shows the issue
#                            (lib/labels.sh), naming it when the planner picked.

# Results are globals read by the caller (the main loop), not by this file.
# shellcheck disable=SC2034
# A brief directory starts with a letter or digit: never `.` or `..`.
PLAN_BRIEF_DIR='[A-Za-z0-9][A-Za-z0-9._-]*'
PLAN_BRIEF_PATTERN="^plans/$PLAN_BRIEF_DIR/README\\.md\$"
PLAN_BRIEF_GREP="plans/$PLAN_BRIEF_DIR/README\\.md"
PLAN_PARKED_PATTERN='^parked #([0-9]+)( |$)'
PLAN_DIGITS='^[0-9]*$'
PLAN_GH_LOGIN=''
PICK_PATTERN='^(next|#[0-9]+|done)$'
PICK_HOLD_WORD=hold
PICKED=''
PLAN_OUTCOME=''
PLAN_RESULT=''
PLAN_BRIEF=''
PLAN_ISSUE=''

# Code review: gh lists at most GH_LIST_LIMIT issues and says nothing when it
# cuts off. Revisit if queue:planned ever holds more than a few issues (the loop
# executes each planned issue before it plans another, so it holds at most one).
planned_issue() {
  local out
  if [[ "$IQ_SOURCE" == next ]]; then
    out="$(timeout "$GH_TIMEOUT" gh issue list --label "$PLANNED_LABEL" --state open \
      --limit "$GH_LIST_LIMIT" --json number --jq 'map(.number) | min // empty')" || return
  else
    out="$(timeout "$GH_TIMEOUT" gh issue view "${IQ_SOURCE#\#}" --json number,labels \
      --jq "select(.labels | map(.name) | index(\"$PLANNED_LABEL\")) | .number")" || return
  fi
  [[ "$out" =~ $PLAN_DIGITS ]] || return 1
  printf '%s\n' "$out"
}

brief_of() {
  local bodies
  if [[ -z "$PLAN_GH_LOGIN" ]]; then
    PLAN_GH_LOGIN="$(timeout "$GH_TIMEOUT" gh api user --jq .login)" || return 2
  fi
  bodies="$(timeout "$GH_TIMEOUT" gh issue view "$1" --json comments \
    --jq ".comments[] | select(.author.login == \"$PLAN_GH_LOGIN\") | .body")" || return 2
  grep -Eo "$PLAN_BRIEF_GREP" <<<"$bodies" | tail -n 1 | grep . || return 1
}

pick_hold() { # text of a `hold` line
  local text="${1#"$PICK_HOLD_WORD"}"
  text="${text# }"
  say "hold: ${text:-no reason given}"
  FINISH_NOTE="hold: ${text:-no reason given}"
  exit "$EXIT_HOLD"
}

pick_issue() {
  local pass="${1:-1}" status=0 out
  PICKED="$IQ_SOURCE"
  [[ "$IQ_SOURCE" == next ]] || return 0
  IQ_PASS="$pass" run_hook pick-issue || status=$?
  out="${HOOK_OUT//$'\n'/ | }"
  if ((status != 0)); then
    say "blocked: pick-issue exited $status: ${out:-no output}"
    exit "$EXIT_BLOCKED"
  fi
  if ((HOOK_RAN == 0)); then
    PICKED=next
  elif [[ "$HOOK_OUT" == *$'\n'* ]]; then
    say "blocked: pick-issue printed more than one line: $out"
    exit "$EXIT_BLOCKED"
  elif [[ "$HOOK_OUT" == "$PICK_HOLD_WORD" || "$HOOK_OUT" == "$PICK_HOLD_WORD "* ]]; then
    pick_hold "$HOOK_OUT"
  elif [[ "$HOOK_OUT" =~ $PICK_PATTERN ]]; then
    PICKED="$HOOK_OUT"
  else
    say "blocked: pick-issue said '$out'"
    exit "$EXIT_BLOCKED"
  fi
}

plan_once() {
  local log status=0
  log="$(session_log plan)"
  say "planning $1 (log $log)"
  run_claude "$log" "$PLAN_MODEL" "$PLAN_TIMEOUT" \
    "/plan-mission --unattended $1 --branch $WORK_BRANCH" || status=$?
  if ((status != 0)); then
    say "planner exited $status"
  fi
  PLAN_OUTCOME="$(outcome_of "$log" 2>/dev/null || true)"
}

# The planner found a decision only the maintainer can make. Skip the issue, so
# the rest of the queue keeps moving. Relabelling here means a retry cannot loop.
park_issue() {
  local issue
  if [[ ! "$1" =~ $PLAN_PARKED_PATTERN ]]; then
    say "planner named no issue number to park: $1"
    exit "$EXIT_NO_OUTCOME"
  fi
  issue="${BASH_REMATCH[1]}"
  say "parked #$issue: ${1#parked }"
  timeout "$GH_TIMEOUT" gh issue edit "$issue" --remove-label "$READY_LABEL" \
    --add-label "$RULING_LABEL" || {
    say "blocked: could not relabel #$issue $READY_LABEL -> $RULING_LABEL; relabel it by hand"
    exit "$EXIT_BLOCKED"
  }
  if [[ "$IQ_SOURCE" != next ]]; then
    exit "$EXIT_BLOCKED"
  fi
}

handle_ready() { # path from the ready line
  if [[ ! "$1" =~ $PLAN_BRIEF_PATTERN ]]; then
    say "planner named no brief path: ready $1"
    exit "$EXIT_NO_OUTCOME"
  fi
  if ((IQ_EXECUTE == 0)); then
    exit "$EXIT_OK"
  fi
  PLAN_BRIEF="$1"
  [[ "$PICKED" != '#'* ]] || PLAN_ISSUE="${PICKED#\#}"
  # A named source is read with `gh issue view`, which does not lag; for `next`
  # the loop re-lists queue:planned, so wait until the listing shows the issue
  # (lib/labels.sh) rather than plan again on a stale listing.
  if [[ "$IQ_SOURCE" == next ]]; then
    if ! wait_for_planned present "$PLAN_ISSUE"; then
      say "blocked: no planned issue found for $PLAN_BRIEF: $PLANNED_LABEL did not list ${PLAN_ISSUE:+#$PLAN_ISSUE }within ${LABEL_WAIT_TIMEOUT}s ($(label_wait_cause))"
      exit "$EXIT_BLOCKED"
    fi
    PLAN_ISSUE="${PLAN_ISSUE:-$LISTED_ISSUE}"
  fi
  PLAN_RESULT=execute
}

handle_outcome() {
  local outcome="$1"
  PLAN_RESULT=''
  PLAN_BRIEF=''
  PLAN_ISSUE=''
  say "outcome: ${outcome:-none}"
  case "$outcome" in
    ready\ *) handle_ready "${outcome#ready }" ;;
    waiting\ *)
      say "waiting: $outcome"
      exit "$EXIT_WAITING"
      ;;
    'done') PLAN_RESULT='done' ;;
    parked\ *)
      park_issue "$outcome"
      PLAN_RESULT=parked
      ;;
    blocked\ *)
      say "blocked: ${outcome#blocked }"
      exit "$EXIT_BLOCKED"
      ;;
    '') exit "$EXIT_NO_OUTCOME" ;;
    *)
      say "unrecognised planner outcome: $outcome"
      exit "$EXIT_NO_OUTCOME"
      ;;
  esac
}
