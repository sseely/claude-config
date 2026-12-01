#!/usr/bin/env bash
# Planning stage: pick an issue (project `pick-issue` hook or default `next`),
# run the plan session, interpret its outcome line, park/relabel.
# Source after lib/env.sh, lib/session.sh, lib/hooks.sh and lib/labels.sh.
#
# Expects (not defined here): say, run_claude, outcome_of, report_run,
# session_log via session.sh; run_hook/HOOK_OUT/HOOK_RAN via hooks.sh; label
# names, GH_LIST_LIMIT, wait_for_planned, label_wait_cause via labels.sh;
# EXIT_* constants; IQ_SOURCE, IQ_EXECUTE, WORK_BRANCH, PLAN_MODEL,
# PLAN_TIMEOUT, LOG_DIR, GH_TIMEOUT, FINISH_NOTE; jq on PATH.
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
#                            A `#N` that fails verify_issue_body runs no session:
#                            PLAN_OUTCOME becomes `parked #N <refusal comment>`.
#   verify_issue_body <N>    driver gate (D6, P3-03): 0 only when the newest
#                            queue:ready LabeledEvent on #N is by PLAN_GH_LOGIN
#                            and the body was not edited after it by any other
#                            login. Any other state, including a failed gh call
#                            or an unreadable answer, returns 1: one `say` line
#                            "refused #N: ..." (also appended to FINISH_NOTE), a
#                            comment on #N, and GATE_REASON set to its text,
#                            which begins with GATE_EDITED or GATE_NOT_BY. plan_once
#                            calls it for a picked #N before the planner runs;
#                            handle_ready for the planner's own pick (source next).
#   park_issue <outcome> [label]  "parked #N <reason>": relabel N <label>
#                            (default queue:ready) -> needs-ruling, then exit
#                            EXIT_BLOCKED unless IQ_SOURCE is next (a named issue
#                            stops the run). A line without a number, or a failed
#                            relabel, exits EXIT_NO_OUTCOME / EXIT_BLOCKED.
#   handle_outcome <outcome> interprets PLAN_OUTCOME; sets PLAN_RESULT:
#                              execute  ready + --execute: PLAN_BRIEF is the path
#                                       from the ready line, PLAN_ISSUE the issue
#                              done     planner says the queue is done
#                              parked   issue parked (source next): loop on;
#                                       also when the planner's own pick fails
#                                       the gate (queue:planned -> needs-ruling)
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
GATE_REASON=''
# Refusal comments begin with one of these (contract "Driver gate refusal").
GATE_EDITED='queue: body edited after queue:ready'
GATE_NOT_BY='queue: queue:ready not applied by'
GATE_VERIFY_FAILED='could not verify the gate'
# GitHub's page cap. `last` takes the newest label events: if any queue:ready
# event is in this window, the newest one is too; if none is, the gate refuses.
GATE_EVENT_WINDOW=100
# shellcheck disable=SC2016 # $vars are GraphQL variables, passed with -F
GATE_QUERY='query($owner:String!,$name:String!,$number:Int!,$last:Int!){repository(owner:$owner,name:$name){issue(number:$number){lastEditedAt editor{login} timelineItems(itemTypes:[LABELED_EVENT],last:$last){nodes{... on LabeledEvent{createdAt label{name} actor{login}}}}}}}'
# The verdict, "<word>\t<login>": ok, edited, actor or unlabelled. GitHub's
# DateTime is ISO 8601 UTC; fromdateiso8601 accepts only YYYY-MM-DDTHH:MM:SSZ
# and turns it into epoch seconds, so the comparison is numeric, and any other
# format, a GraphQL error or a missing issue makes jq fail (a refusal).
# shellcheck disable=SC2016 # $vars are jq's, bound with --arg
GATE_VERDICT_JQ='
  if (.errors // []) != [] then error("graphql errors") else . end
  | .data.repository.issue as $i
  | ($i.timelineItems.nodes | map(select(.label.name == $ready))
      | max_by(.createdAt | fromdateiso8601)) as $ev
  | if $ev == null then "unlabelled\t"
    elif $ev.actor.login != $login then "actor\t\($ev.actor.login // "unknown")"
    elif $i.lastEditedAt == null then "ok\t"
    elif ($i.lastEditedAt | fromdateiso8601) <= ($ev.createdAt | fromdateiso8601) then "ok\t"
    elif $i.editor.login == $login then "ok\t"
    else "edited\t\($i.editor.login // "unknown")" end'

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

# PLAN_GH_LOGIN, read once from gh; non-zero when gh fails or answers nothing.
plan_login() {
  if [[ -z "$PLAN_GH_LOGIN" ]]; then
    PLAN_GH_LOGIN="$(timeout "$GH_TIMEOUT" gh api user --jq .login)" || PLAN_GH_LOGIN=''
  fi
  [[ -n "$PLAN_GH_LOGIN" ]]
}

brief_of() {
  local bodies
  plan_login || return 2
  bodies="$(timeout "$GH_TIMEOUT" gh issue view "$1" --json comments \
    --jq ".comments[] | select(.author.login == \"$PLAN_GH_LOGIN\") | .body")" || return 2
  grep -Eo "$PLAN_BRIEF_GREP" <<<"$bodies" | tail -n 1 | grep . || return 1
}

# _gate_refuse <issue> <comment> [log detail]: the refusal's log line, note and
# comment. A failed comment is logged; the refusal stands either way.
_gate_refuse() {
  local line="refused #$1: ${3:-$2}"
  GATE_REASON="$2"
  say "$line"
  FINISH_NOTE="${FINISH_NOTE:+$FINISH_NOTE; }$line"
  timeout "$GH_TIMEOUT" gh issue comment "$1" --body "$2" || say "could not comment on #$1"
}

# _gate_unverified <issue> <detail>: gh failed or answered something unreadable.
_gate_unverified() {
  _gate_refuse "$1" "$GATE_NOT_BY ${PLAN_GH_LOGIN:-the queue gh account}: $GATE_VERIFY_FAILED ($2)" \
    "$GATE_VERIFY_FAILED: $2"
}

# _gate_fetch <issue>: the GraphQL answer on stdout. {owner}/{repo} are gh's
# placeholders for the current repository; no issue text reaches a command.
_gate_fetch() {
  timeout "$GH_TIMEOUT" gh api graphql -F owner='{owner}' -F name='{repo}' -F number="$1" \
    -F last="$GATE_EVENT_WINDOW" -f query="$GATE_QUERY"
}

verify_issue_body() { # <issue number>
  local json verdict who
  GATE_REASON=''
  if [[ ! "$1" =~ ^[0-9]+$ ]] || ! plan_login; then
    _gate_unverified "$1" "no issue number or no gh login"
    return 1
  fi
  if ! json="$(_gate_fetch "$1")"; then
    _gate_unverified "$1" "gh api graphql failed or timed out"
    return 1
  fi
  if ! verdict="$(jq -er --arg login "$PLAN_GH_LOGIN" --arg ready "$READY_LABEL" \
    "$GATE_VERDICT_JQ" <<<"$json" 2>/dev/null)"; then
    _gate_unverified "$1" "unreadable answer: a GraphQL error, a missing field or a timestamp that is not ISO 8601 UTC"
    return 1
  fi
  IFS=$'\t' read -r verdict who <<<"$verdict"
  case "$verdict" in
    ok) return 0 ;;
    edited) _gate_refuse "$1" "$GATE_EDITED by $who" ;;
    actor) _gate_refuse "$1" "$GATE_NOT_BY $PLAN_GH_LOGIN (the newest $READY_LABEL label event is by $who)" ;;
    *) _gate_refuse "$1" "$GATE_NOT_BY $PLAN_GH_LOGIN (no $READY_LABEL label event found)" ;;
  esac
  return 1
}

# _gate_park_planned <issue>: the planner's own pick (source next) failed the
# gate after it was labelled queue:planned. Park it like a parked outcome, then
# wait until the planned listing drops it, so the next pass cannot execute it.
_gate_park_planned() {
  park_issue "parked #$1 $GATE_REASON" "$PLANNED_LABEL"
  if ! wait_for_planned absent "$1"; then
    say "blocked: $PLANNED_LABEL still lists refused #$1 after ${LABEL_WAIT_TIMEOUT}s ($(label_wait_cause)); stopping so it cannot run"
    exit "$EXIT_BLOCKED"
  fi
  PLAN_BRIEF='' PLAN_ISSUE=''
  PLAN_RESULT=parked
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
  # A picked #N that fails the gate never reaches a planner session;
  # handle_outcome parks it like any parked outcome.
  if [[ "$1" == '#'* ]] && ! verify_issue_body "${1#\#}"; then
    PLAN_OUTCOME="parked $1 $GATE_REASON"
    return 0
  fi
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
park_issue() { # <outcome> [label to remove]
  local issue from="${2:-$READY_LABEL}"
  if [[ ! "$1" =~ $PLAN_PARKED_PATTERN ]]; then
    say "planner named no issue number to park: $1"
    exit "$EXIT_NO_OUTCOME"
  fi
  issue="${BASH_REMATCH[1]}"
  say "parked #$issue: ${1#parked }"
  timeout "$GH_TIMEOUT" gh issue edit "$issue" --remove-label "$from" \
    --add-label "$RULING_LABEL" || {
    say "blocked: could not relabel #$issue $from -> $RULING_LABEL; relabel it by hand"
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
  # The planner chose the issue itself, so the gate runs now, before execution.
  if [[ "$PICKED" == next ]] && ! verify_issue_body "$PLAN_ISSUE"; then
    _gate_park_planned "$PLAN_ISSUE"
    return 0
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
