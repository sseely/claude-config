#!/usr/bin/env bash
# Label lag (D10; user decision 2026-11-30). GitHub's label-filtered issue
# listing can trail a label write by seconds to minutes, while the loop decides
# what to run from that listing. After a label write that the next pass depends
# on, poll the same listing until it reflects the change.
#
# Polls every LABEL_WAIT_INTERVAL seconds (default 5) for at most
# LABEL_WAIT_TIMEOUT seconds (default 120); env MISSION_LABEL_WAIT_INTERVAL /
# MISSION_LABEL_WAIT_TIMEOUT override (tests use interval 0). It counts polls
# instead of reading the clock, so the cutoff gates' one `date +%s` per pass
# (the fake-clock protocol in the tests) is untouched.
#
# This file also owns the queue's label names and list limit, shared by
# plan.sh and execute.sh (assigned here, never taken from the environment).
#
# Expects: GH_TIMEOUT. Never call wait_for_planned inside `$(...)`: its result
# comes back in LISTED_ISSUE (and LABEL_WAIT_GH_FAILED).
#
# API
#   planned_listing                 print the open `queue:planned` numbers, one
#                                   per line; non-zero when gh fails.
#   wait_for_planned present [N]    0 once the listing holds #N (or, with no N,
#                                   any issue: LISTED_ISSUE = the lowest), 1 on
#                                   timeout.
#   wait_for_planned absent N       0 once the listing no longer holds #N, 1 on
#                                   timeout.
#   A failed listing never counts as agreement; LABEL_WAIT_GH_FAILED=1 then
#   tells the caller that gh, not only label lag, may be the cause.

# shellcheck disable=SC2034 # label names are read by plan.sh and execute.sh
READY_LABEL=queue:ready PLANNED_LABEL=queue:planned ON_BRANCH_LABEL=queue:on-branch
# shellcheck disable=SC2034
RULING_LABEL=needs-ruling
# gh's default is 30 rows; the queue lists never come near this.
GH_LIST_LIMIT=200
LABEL_WAIT_INTERVAL="${MISSION_LABEL_WAIT_INTERVAL:-5}"
LABEL_WAIT_TIMEOUT="${MISSION_LABEL_WAIT_TIMEOUT:-120}"
# shellcheck disable=SC2034 # result globals, read by callers (plan.sh, execute.sh)
LISTED_ISSUE='' LABEL_WAIT_GH_FAILED=0

planned_listing() {
  timeout "$GH_TIMEOUT" gh issue list --label "$PLANNED_LABEL" --state open \
    --limit "$GH_LIST_LIMIT" --json number --jq '.[].number'
}

# The wait knobs come from the environment: whole seconds only, never an
# arithmetic expression.
_labels_wait_valid() {
  [[ "$LABEL_WAIT_INTERVAL" =~ ^[0-9]+$ && "$LABEL_WAIT_TIMEOUT" =~ ^[0-9]+$ ]] && return 0
  say "label wait settings must be whole seconds, got interval '$LABEL_WAIT_INTERVAL', timeout '$LABEL_WAIT_TIMEOUT'"
  return 1
}

# The timeout message tail: label lag, or gh failing during the wait.
label_wait_cause() {
  if ((LABEL_WAIT_GH_FAILED)); then printf 'gh issue list failed during the wait'; else printf 'label lag'; fi
}

# _listing_agrees <present|absent> <issue-or-empty> <listing>
_listing_agrees() {
  local want="$1" issue="$2" listing="$3" held=1
  if [[ -z "$issue" ]]; then
    [[ "$want" == present && -n "$listing" ]] || return 1
    LISTED_ISSUE="$(sort -n <<<"$listing" | head -n 1)"
    return 0
  fi
  grep -qx "$issue" <<<"$listing" || held=0
  if [[ "$want" == present ]]; then ((held == 1)); else ((held == 0)); fi
}

wait_for_planned() {
  local want="$1" issue="${2:-}" step polls i listing
  # shellcheck disable=SC2034 # result global, read by callers (plan.sh)
  LISTED_ISSUE=''
  LABEL_WAIT_GH_FAILED=0
  _labels_wait_valid || return 1
  step=$((LABEL_WAIT_INTERVAL > 0 ? LABEL_WAIT_INTERVAL : 1))
  polls=$((LABEL_WAIT_TIMEOUT / step + 1))
  for ((i = 1; i <= polls; i++)); do
    if listing="$(planned_listing 2>/dev/null)"; then
      _listing_agrees "$want" "$issue" "$listing" && return 0
    else
      LABEL_WAIT_GH_FAILED=1
    fi
    ((i < polls)) && sleep "$LABEL_WAIT_INTERVAL"
  done
  return 1
}
