#!/usr/bin/env bash
# Review stage (D12): after a mission lands and verifies, a fresh session runs
# /code-review on the mission's commit range and fixes every finding. Source
# after lib/env.sh, lib/session.sh, lib/tree.sh, lib/hooks.sh and
# lib/execute.sh; no top-level side effects beyond default variables.
#
# Expects from env.sh / config: say, EXIT_HALTED, LOG_DIR, GH_TIMEOUT, REVIEW
# (on|off, default on), REVIEW_MODEL, REVIEW_TIMEOUT, WORK_BRANCH, BASE_REF_PREFIX.
# Expects from session.sh / tree.sh / execute.sh / plan.sh: run_claude (exits 5/78
#   itself), outcome_of, prepare_tree, tree_dir, verify_landed, mission_base,
#   _exec_land, brief_of.
#
# API
#   run_review <issue> <brief-path> <base>
#       REVIEW=off: returns 0 at once. Else tags <mission>/pre-review at the landed
#       sha (<mission>/pre-squash is untouched), runs the review session, appends
#       the session's final `REVIEW: ...` line to $LOG_DIR/<mission>-review-tasks.md
#       (creating the file when the session copied none; the report reads it),
#       re-runs the verify_landed checks. Returns 0 on `REVIEW: done`; any halt,
#       timeout, missing line or failed verification comments `Review stage: ...`
#       on the issue and exits 4. 5/78 pass through from run_claude.
#       <mission> is the brief's directory name.
#   resume_review <issue>
#       Resume at the review without the exec session: when the issue's brief has a
#       <mission>/pre-review tag, a recorded mission base, and exactly one commit
#       on that base on the work branch, it does prepare_tree, run_review on
#       the recorded base, then _exec_land (relabel, comment, after-land hook) and
#       returns 0. Otherwise returns 1 and changes nothing. The run loop calls it
#       before execute_planned.
#   review_prompt <brief> <base> <tasks-copy>   the review session prompt
#   review_mission <brief>                      the mission name

REVIEW_TAG_SUFFIX=pre-review
REVIEW_OUTCOME_PREFIX='REVIEW: '
REVIEW_DONE_WORD='done'
REVIEW_TASKS_FILE=code-review-tasks.md
REVIEW_TASKS_SUFFIX=-review-tasks.md
REVIEW_COMMENT_PREFIX='Review stage:'
REVIEW_TIMEOUT_STATUS=124

review_mission() { basename "$(dirname "$1")"; }

review_prompt() { # <brief> <base> <tasks-copy>
  printf '%s' "Review the mission just landed from $1 on branch $WORK_BRANCH, then fix everything the review finds. Run /code-review \"commit range $2..HEAD\", which writes $REVIEW_TASKS_FILE. Fix every item in it, whatever its level: Critical, Warning, Suggestion and Note (fix a Note by adding the comment it suggests). Before changing code for a finding, check it against the source: a finding that the source disproves is refuted, so leave the code as it is and list it with file:line evidence. Re-run the brief's gates after the fixes. Amend all fixes into the single mission commit (git -c commit.gpgsign=false commit --amend, never a new commit, never signed, never pushed), so the branch still holds exactly one commit on top of $2. Then copy $REVIEW_TASKS_FILE to $3 and remove it from the tree, so it is never committed and the tree ends clean. Halt only when a fix needs a maintainer ruling, contradicts a locked decision in the brief, or the gates stay red after 2 attempts; leave halted work committed. This session is headless: run subagents in the foreground and never end a turn while background work runs. End your final message with exactly one line: '${REVIEW_OUTCOME_PREFIX}${REVIEW_DONE_WORD} <fixed> <refuted>' (the counts) or '${REVIEW_OUTCOME_PREFIX}halted <reason>'."
}

# _review_halt <issue> <reason>: comment "Review stage: <reason>", exit EXIT_HALTED.
# Like halt_mission, the base ref and the planned label are kept.
_review_halt() {
  say "review halted on #$1: $2"
  timeout "$GH_TIMEOUT" gh issue comment "$1" --body "$REVIEW_COMMENT_PREFIX $2" ||
    say "could not comment on #$1"
  exit "$EXIT_HALTED"
}

# _review_record <mission> <outcome>: append the final line to the tasks file the
# report reads; the file is created when the session copied none.
_review_record() {
  printf '\n%s%s\n' "$REVIEW_OUTCOME_PREFIX" "$2" >>"$LOG_DIR/$1$REVIEW_TASKS_SUFFIX"
}

# _review_landing_problem <issue> <base> -> prints verify_landed's reason, if any.
# verify_landed halts through halt_mission; shadow it in a subshell so the reason
# comes back and the halt carries the review prefix.
_review_landing_problem() {
  # shellcheck disable=SC2329 # invoked by verify_landed
  ( halt_mission() { printf '%s' "$2"; exit 1; }; verify_landed "$1" "$2" )
}

# _review_session <issue> <brief> <base> <mission> -> sets REVIEW_OUTCOME
_review_session() {
  local issue="$1" mission="$4" log status=0
  log="$LOG_DIR/$(date +%Y%m%dT%H%M%S)-review.jsonl"
  say "reviewing #$issue: $2, range $3..HEAD (log $log)"
  run_claude "$log" "$REVIEW_MODEL" "$REVIEW_TIMEOUT" \
    "$(review_prompt "$2" "$3" "$LOG_DIR/$mission$REVIEW_TASKS_SUFFIX")" || status=$?
  REVIEW_OUTCOME="$(outcome_of "$log" "$REVIEW_OUTCOME_PREFIX" || true)"
  say "${REVIEW_OUTCOME_PREFIX}${REVIEW_OUTCOME:-none}"
  if [[ "$status" -eq "$REVIEW_TIMEOUT_STATUS" ]]; then
    _review_halt "$issue" "the session timed out after $REVIEW_TIMEOUT"
  elif [[ "$status" -ne 0 ]]; then
    _review_halt "$issue" "the session exited $status"
  fi
}

run_review() { # <issue> <brief> <base>
  local issue="$1" mission problem
  [[ "${REVIEW:-on}" != off ]] || return 0
  mission="$(review_mission "$2")"
  git tag -f "$mission/$REVIEW_TAG_SUFFIX" HEAD >/dev/null
  _review_session "$issue" "$2" "$3" "$mission"
  if [[ -z "$REVIEW_OUTCOME" ]]; then
    _review_halt "$issue" "the session ended without a ${REVIEW_OUTCOME_PREFIX}line"
  fi
  _review_record "$mission" "$REVIEW_OUTCOME"
  if [[ "${REVIEW_OUTCOME%% *}" != "$REVIEW_DONE_WORD" ]]; then
    _review_halt "$issue" "$REVIEW_OUTCOME"
  fi
  problem="$(_review_landing_problem "$issue" "$3")" ||
    _review_halt "$issue" "the review left the mission unverifiable: $problem"
}

resume_review() { # <issue>
  local issue="$1" brief mission tree base
  brief="$(brief_of "$issue" || true)"
  [[ -n "$brief" ]] || return 1
  mission="$(review_mission "$brief")"
  tree="$(tree_dir)"
  git -C "$tree" rev-parse --quiet --verify "refs/tags/$mission/$REVIEW_TAG_SUFFIX" >/dev/null 2>&1 || return 1
  base="$(git -C "$tree" rev-parse --quiet --verify "$BASE_REF_PREFIX/$issue" 2>/dev/null)" || return 1
  [[ "$(git -C "$tree" rev-list --count "$base..refs/heads/$WORK_BRANCH" 2>/dev/null)" == 1 ]] || return 1
  say "resuming #$issue at the review (tag $mission/$REVIEW_TAG_SUFFIX, mission commit landed)"
  prepare_tree "$brief"
  base="$(mission_base "$issue")"
  run_review "$issue" "$brief" "$base"
  _exec_land "$issue"
}
