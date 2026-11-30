#!/usr/bin/env bash
# Planning stage: pick an issue (project `pick-issue` hook or default `next`),
# run the plan session, interpret its outcome line, park/relabel.
# Source after lib/env.sh, lib/session.sh and lib/hooks.sh.
#
# Expects (not defined here): say, run_claude, outcome_of, report_run via
# session.sh; run_hook/HOOK_OUT/HOOK_RAN via hooks.sh; EXIT_* constants;
# IQ_SOURCE, IQ_EXECUTE, WORK_BRANCH, PLAN_MODEL, PLAN_TIMEOUT, LOG_DIR,
# GH_TIMEOUT.
# Label constants below are defaults (`:=`): another lib may set the same values.
#
# Convention: nothing here is meant to run inside `$(...)`; results come back in
# globals, and the 5/78 exits of sessions and hooks propagate straight out.
#
# API
#   planned_issue            print the open `queue:planned` issue: the lowest
#                            number when IQ_SOURCE is next, else IQ_SOURCE's
#                            number if it carries the label; empty otherwise.
#   brief_of <issue>         print the last plans/<x>/README.md named in the
#                            issue's comments.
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
#   handle_outcome <outcome> interprets PLAN_OUTCOME; sets PLAN_RESULT:
#                              execute  ready + --execute: PLAN_BRIEF is the path
#                                       from the ready line, PLAN_ISSUE the issue
#                              done     planner says the queue is done
#                              parked   issue parked (source next): loop on
#                            and exits itself for: ready without --execute (0),
#                            waiting (10), blocked (2), no/unknown outcome (3).
#                            D10: the brief comes from the ready line. The issue
#                            number is the picked #N; only when the planner
#                            picked (PICKED=next) is `queue:planned` listed once
#                            to name it, and an empty listing exits EXIT_BLOCKED.

# Results are globals read by the caller (the main loop), not by this file.
# shellcheck disable=SC2034
: "${READY_LABEL:=queue:ready}"
: "${PLANNED_LABEL:=queue:planned}"
: "${RULING_LABEL:=needs-ruling}"
PLAN_GH_LIMIT=200
PLAN_BRIEF_PATTERN='^plans/[A-Za-z0-9._-]+/README\.md$'
PLAN_BRIEF_GREP='plans/[A-Za-z0-9._-]+/README\.md'
PICK_PATTERN='^(next|#[0-9]+|done)$'
PICK_HOLD_WORD=hold
PICKED=''
PLAN_OUTCOME=''
PLAN_RESULT=''
PLAN_BRIEF=''
PLAN_ISSUE=''

planned_issue() {
  if [[ "$IQ_SOURCE" == next ]]; then
    timeout "$GH_TIMEOUT" gh issue list --label "$PLANNED_LABEL" --state open \
      --limit "$PLAN_GH_LIMIT" --json number --jq 'map(.number) | min // empty'
  else
    timeout "$GH_TIMEOUT" gh issue view "${IQ_SOURCE#\#}" --json number,labels \
      --jq "select(.labels | map(.name) | index(\"$PLANNED_LABEL\")) | .number"
  fi
}

brief_of() {
  timeout "$GH_TIMEOUT" gh issue view "$1" --json comments --jq '.comments[].body' |
    grep -Eo "$PLAN_BRIEF_GREP" | tail -n 1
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
  log="$LOG_DIR/$(date +%Y%m%dT%H%M%S)-plan.jsonl"
  say "planning $1 (log $log)"
  run_claude "$log" "$PLAN_MODEL" "$PLAN_TIMEOUT" \
    "/plan-mission --unattended $1 --branch $WORK_BRANCH" || status=$?
  if ((status != 0)); then
    say "planner exited $status"
  fi
  PLAN_OUTCOME="$(outcome_of "$log")"
}

# The planner found a decision only the maintainer can make. Skip the issue, so
# the rest of the queue keeps moving. Relabelling here means a retry cannot loop.
park_issue() {
  local issue="${1#parked #}"
  issue="${issue%% *}"
  say "parked #$issue: ${1#parked }"
  timeout "$GH_TIMEOUT" gh issue edit "$issue" --remove-label "$READY_LABEL" \
    --add-label "$RULING_LABEL"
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
      say "blocked: no planned issue found for $PLAN_BRIEF: $PLANNED_LABEL did not list ${PLAN_ISSUE:+#$PLAN_ISSUE }within ${LABEL_WAIT_TIMEOUT}s (label lag)"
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
    *) exit "$EXIT_NO_OUTCOME" ;;
  esac
}
