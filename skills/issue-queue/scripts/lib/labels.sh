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
# Expects: GH_TIMEOUT. Never call wait_for_planned inside `$(...)`: its result
# comes back in LISTED_ISSUE.
#
# API
#   planned_listing                 print the open `queue:planned` numbers, one
#                                   per line (empty on gh failure).
#   wait_for_planned present [N]    0 once the listing holds #N (or, with no N,
#                                   any issue: LISTED_ISSUE = the lowest), 1 on
#                                   timeout.
#   wait_for_planned absent N       0 once the listing no longer holds #N, 1 on
#                                   timeout.

: "${PLANNED_LABEL:=queue:planned}"
: "${LABEL_WAIT_INTERVAL:=${MISSION_LABEL_WAIT_INTERVAL:-5}}"
: "${LABEL_WAIT_TIMEOUT:=${MISSION_LABEL_WAIT_TIMEOUT:-120}}"
LABEL_LIST_LIMIT=200
# shellcheck disable=SC2034 # result global, read by callers (plan.sh)
LISTED_ISSUE=''

planned_listing() {
  timeout "$GH_TIMEOUT" gh issue list --label "$PLANNED_LABEL" --state open \
    --limit "$LABEL_LIST_LIMIT" --json number --jq '.[].number' 2>/dev/null || true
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
  local want="$1" issue="${2:-}" step polls i
  # shellcheck disable=SC2034 # result global, read by callers (plan.sh)
  LISTED_ISSUE=''
  step=$((LABEL_WAIT_INTERVAL > 0 ? LABEL_WAIT_INTERVAL : 1))
  polls=$((LABEL_WAIT_TIMEOUT / step + 1))
  for ((i = 1; i <= polls; i++)); do
    _listing_agrees "$want" "$issue" "$(planned_listing)" && return 0
    ((i < polls)) && sleep "$LABEL_WAIT_INTERVAL"
  done
  return 1
}
