#!/usr/bin/env bash
# Execution stage: run the exec session on a planned issue, verify the landing,
# relabel, and halt/resume. Source after lib/env.sh, lib/session.sh, lib/tree.sh
# and lib/hooks.sh; no top-level side effects beyond default variables.
#
# Expects from env.sh / config: say, write_report, TIME_FMT, EXIT_HALTED, LOG_DIR,
#   GH_TIMEOUT, WORK_BRANCH, EXEC_MODEL, EXEC_TIMEOUT, EXEC_PROMPT_EXTRA,
#   RULING_ISSUE_LABELS.
# Expects from session.sh / tree.sh: run_claude, outcome_of, session_log,
#   prepare_tree, tree_dir, verify_landed.
# Expects from plan.sh / hooks.sh: brief_of <issue> (brief path; 1 none, 2 gh
#   failed), PLAN_BRIEF / PLAN_ISSUE (the brief the planner just named, D10),
#   run_hook <name> [args...] (returns the hook's exit code).
# Expects from labels.sh: label names, wait_for_planned, label_wait_cause.
#
# API
#   execute_planned <issue>   one exec session on the issue's brief and its landing
#                             (relabel queue:planned -> queue:on-branch, comment,
#                             after-land hook). Exits 4 on any halt (including a
#                             failed relabel after landing), 2 on a dirty tree or
#                             unreadable comments, 5/78 from the session.
#   exec_prompt <brief> <base> <issue>   the exec session prompt
#   halt_mission <issue> <reason>        comment on the issue, exit EXIT_HALTED;
#                             the base ref and the planned label are kept
#   mission_base <issue>      the mission's start commit, kept in
#                             refs/mission-base/<issue> across restarts
#   already_landed <issue>    0 (and says why) when the issue landed in this run
#
# The base ref is cleared only after a landing; a halt keeps it so a rerun
# squashes onto, and verifies against, the first base.

BASE_REF_PREFIX=refs/mission-base
EXEC_OUTCOME_PREFIX='MISSION: '
AFTER_LAND_HOOK=after-land
EXEC_TIMEOUT_STATUS=124
# Halt reasons are model-written text posted on a GitHub issue: one line, no
# @-mentions, at most this long. The full text stays in the driver output.
HALT_COMMENT_MAX=500
# Issues landed by this run, space-delimited. The planned-label listing can lag
# the relabel by minutes, which once re-dispatched an issue onto its own commit.
LANDED=' '

# comment_text <text>: one line, mentions defused, capped at HALT_COMMENT_MAX.
comment_text() {
  local text="${1//$'\n'/ }"
  text="${text//@/(at)}"
  printf '%s' "${text:0:$HALT_COMMENT_MAX}"
}

halt_mission() {
  say "mission halted on #$1: $2"
  timeout "$GH_TIMEOUT" gh issue comment "$1" --body "Mission halted, needs review: $(comment_text "$2")" ||
    say "could not comment on #$1"
  exit "$EXIT_HALTED"
}

# The mission's start commit survives a restart in a ref, so a resumed mission
# still squashes onto, and is verified against, its true base. Prints the base;
# never calls say (callers capture stdout).
mission_base() {
  local ref="$BASE_REF_PREFIX/$1"
  if ! git rev-parse --quiet --verify "$ref"; then
    git update-ref "$ref" HEAD
    git rev-parse "$ref"
  fi
}

already_landed() {
  [[ "$LANDED" == *" $1 "* ]] || return 1
  say "#$1 landed in this run; its planned label is stale, so it is not run again"
}

exec_prompt() { # <brief> <base> <issue>
  local extra=""
  [[ -z "${EXEC_PROMPT_EXTRA:-}" ]] || extra="$EXEC_PROMPT_EXTRA "
  printf '%s' "Execute the mission brief at $1, on branch $WORK_BRANCH only, and never push. Follow the queue rules appended to your system prompt; where the brief's gates, write rules or stop conditions differ, those rules win. When it is finished, squash all of this mission's commits into exactly one commit on top of $2 (git reset --soft $2, then one git -c commit.gpgsign=false commit), keeping the per-task history under a pre-squash tag, with 'Refs: #$3' in the footer and no 'Closes'. A task's write-set is a plan, not a limit: change any other file inside this repository when the work needs it and note why in the decision journal, which replaces any stop condition about the write-set. A question that only blocks some rows does not stop the mission, even where the brief lists it as a stop condition: file it with gh issue create, labelled $RULING_ISSUE_LABELS, naming the rows, leave those rows as they are, and finish everything else. Failures still halt: a red gate, a stop condition with no way to carry on. Finishing work: finish every unblocked task in the brief before you end, list each blocked task and what blocks it in your final message, and never end a turn while unblocked work remains. ${extra}This session is headless: about 10 minutes after a turn ends, it stops any background agent or command still running and exits, so never end a turn while background work runs. Run subagents in the foreground, and keep any background command short enough to finish inside those 10 minutes. End your final message with exactly one line: '${EXEC_OUTCOME_PREFIX}done', or '${EXEC_OUTCOME_PREFIX}halted <reason>'. Leave halted work committed."
}

# _exec_check_base <issue> <base>: a base that signing rewrote is not resumable.
_exec_check_base() {
  git merge-base --is-ancestor "$2" HEAD && return 0
  halt_mission "$1" "its base $2 is no longer on the branch, probably because signing rewrote it. Point $BASE_REF_PREFIX/$1 at the rewritten commit, then rerun."
}

# _exec_session <issue> <brief> <base>: the exec session; halts unless it ended
# with the done outcome line (run_claude itself exits on 5/78).
_exec_session() {
  local issue="$1" log status=0 outcome
  log="$(session_log exec)"
  say "executing #$issue from $2 onto $3 (log $log)"
  write_report "running #$issue since $(date "$TIME_FMT")"
  run_claude "$log" "$EXEC_MODEL" "$EXEC_TIMEOUT" \
    "$(exec_prompt "$2" "$3" "$issue")" || status=$?
  outcome="$(outcome_of "$log" "$EXEC_OUTCOME_PREFIX" 2>/dev/null || true)"
  say "mission outcome: ${outcome:-none}"
  if ((status == EXEC_TIMEOUT_STATUS)); then
    halt_mission "$issue" "the session timed out after $EXEC_TIMEOUT"
  elif ((status != 0)); then
    halt_mission "$issue" "the session exited $status"
  fi
  if [[ "$outcome" != "done" ]]; then
    halt_mission "$issue" "${outcome:-the session ended without an outcome line}"
  fi
}

# _exec_after_land <issue> <sha>: project hook; its exit never changes ours.
_exec_after_land() {
  local rc=0
  run_hook "$AFTER_LAND_HOOK" "$1" "$2" || rc=$?
  say "$AFTER_LAND_HOOK hook exited $rc"
}

# _exec_land <issue>: relabel, then clear the base ref and record, comment,
# hook. The relabel comes first: if it fails, the base ref still marks the
# mission as in progress, so a rerun resumes or halts instead of re-executing
# the brief onto its own landed commit.
_exec_land() {
  local issue="$1" sha warning
  sha="$(git rev-parse --short HEAD)"
  timeout "$GH_TIMEOUT" gh issue edit "$issue" --remove-label "$PLANNED_LABEL" --add-label "$ON_BRANCH_LABEL" ||
    halt_mission "$issue" "landed as $sha, but relabelling $PLANNED_LABEL -> $ON_BRANCH_LABEL failed; relabel it by hand, then delete $BASE_REF_PREFIX/$issue"
  git update-ref -d "$BASE_REF_PREFIX/$issue"
  LANDED="$LANDED$issue "
  say "landed #$issue as $sha on $WORK_BRANCH; relabelled $PLANNED_LABEL -> $ON_BRANCH_LABEL"
  # The next pass lists queue:planned (source next): wait out the label lag
  # (lib/labels.sh); the LANDED guard still covers a listing that never catches up.
  if [[ "${IQ_SOURCE:-}" == next ]] && ! wait_for_planned absent "$issue"; then
    warning="$PLANNED_LABEL still lists #$issue after ${LABEL_WAIT_TIMEOUT}s ($(label_wait_cause)); the LANDED guard skips it"
    say "warning: $warning"
    FINISH_NOTE="${FINISH_NOTE:+$FINISH_NOTE; }$warning"
  fi
  timeout "$GH_TIMEOUT" gh issue comment "$issue" --body "On \`$WORK_BRANCH\` as $sha, unsigned and not pushed. Closes when the branch merges." ||
    say "could not comment on #$issue (landed and relabelled)"
  _exec_after_land "$issue" "$sha"
  write_report "running: #$issue landed, $(date "$TIME_FMT")"
}

# exec_brief <issue>: the brief the planner just named for this issue (D10),
# else the last one named in the issue's comments. Exits 2 when gh fails.
exec_brief() {
  local rc=0
  if [[ "$1" == "${PLAN_ISSUE:-}" && -n "${PLAN_BRIEF:-}" ]]; then
    printf '%s\n' "$PLAN_BRIEF"
    return 0
  fi
  brief_of "$1" || rc=$?
  ((rc != 2)) && return 0
  say "blocked: could not read #$1's comments to find its brief (gh failed)" >&2
  exit "$EXIT_BLOCKED"
}

execute_planned() {
  local issue="$1" brief base
  brief="$(exec_brief "$issue")" || exit $?
  if [[ -z "$brief" || ! -f "$(tree_dir)/$brief" ]]; then
    halt_mission "$issue" "no brief found in the queue tree at '${brief:-nothing in the comments}'"
  fi
  prepare_tree "$brief"
  base="$(mission_base "$issue")"
  say "mission base for #$issue: $base ($BASE_REF_PREFIX/$issue)"
  _exec_check_base "$issue" "$base"
  _exec_session "$issue" "$brief" "$base"
  verify_landed "$issue" "$base"
  run_review "$issue" "$brief" "$base" # D12 review stage (lib/review.sh)
  _exec_land "$issue"
}
