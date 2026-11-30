#!/usr/bin/env bash
# Main loop: the one place that orders cutoff gate, planned-issue check,
# before-planning, pick, plan, execute and after-queue. Source after every
# other lib; mission-driver.sh calls run_loop once the lock and cutoff exist.
#
# Expects (from the other libs): say, EXIT_*, IQ_SOURCE, IQ_EXECUTE, CUTOFF_LABEL,
#   FINISH_NOTE, write_report, past_cutoff, stop_at_cutoff (env.sh);
#   require_plan_login (session.sh); ensure_worktree, prepare_tree,
#   tree_dirty_report (tree.sh); run_hook, hook_path, HOOK_OUT (hooks.sh);
#   planned_issue, pick_issue, plan_once, handle_outcome, PICKED, PLAN_OUTCOME,
#   PLAN_RESULT (plan.sh); execute_planned, already_landed (execute.sh);
#   resume_review <issue> (review.sh, optional: 0 ran the review and landing,
#   1 no resume applies; it may exit 4/5/78 itself).
#
# API
#   run_loop              the driver's flow; never returns (always exits):
#     1. ensure_worktree (so every exit can write its report), then
#        require_plan_login (78)
#     2. a mode word (not next, not #N): run_mode_hook, whose exit is ours
#     3. loop, one clock read per pass:
#        past cutoff -> after-queue, exit 6
#        planned issue (not landed in this run): without --execute exit 10;
#          else resume_review (when defined) or execute_planned; a named
#          source exits 0 afterwards
#        else prepare_tree, before-planning (once, source next), pick_issue,
#          plan_once, handle_outcome; `done` -> after-queue, exit 0
#   run_mode_hook <word>  run mode-<word> after the cutoff gate; exit with its
#                         code; no hook -> exit 64
#   run_after_queue       `next --execute` only: write "running after-queue
#                         checks", run the hook, append its stdout lines joined
#                         "; " to FINISH_NOTE, warn on a dirty tree; never
#                         changes the exit code
#   run_before_planning   once per run, source next; hook exit 1 -> 2, else the
#                         hook's code; 0 continues

LOOP_MODE_HOOK_PREFIX=mode-
LOOP_BEFORE_HOOK=before-planning
LOOP_AFTER_QUEUE_HOOK=after-queue
LOOP_STATUS_SEPARATOR='; '
LOOP_AFTER_QUEUE_STATUS='running after-queue checks'
LOOP_DIRTY_WARNING='warning: after-queue left the tree dirty'
LOOP_BEFORE_DONE=0
LOOP_PASS=0
LOOP_PLANNED=''

# Status lines of the after-queue hook, blank ones dropped, joined with "; ".
loop_join_lines() {
  local line joined=''
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    joined="${joined:+$joined$LOOP_STATUS_SEPARATOR}$line"
  done <<<"$1"
  printf '%s' "$joined"
}

loop_add_note() {
  [[ -n "$1" ]] || return 0
  FINISH_NOTE="${FINISH_NOTE:+$FINISH_NOTE$LOOP_STATUS_SEPARATOR}$1"
}

run_after_queue() {
  local rc=0 path dirty
  [[ "$IQ_SOURCE" == next ]] && ((IQ_EXECUTE == 1)) || return 0
  path="$(hook_path "$LOOP_AFTER_QUEUE_HOOK")"
  [[ -e "$path" ]] || return 0
  write_report "$LOOP_AFTER_QUEUE_STATUS"
  run_hook "$LOOP_AFTER_QUEUE_HOOK" || rc=$?
  say "$LOOP_AFTER_QUEUE_HOOK hook exited $rc"
  loop_add_note "$(loop_join_lines "$HOOK_OUT")"
  dirty="$(tree_dirty_report)"
  [[ -z "$dirty" ]] || loop_add_note "$LOOP_DIRTY_WARNING"
  return 0
}

# The queue is finished for this run: after-queue (when it applies), then exit.
loop_end() { # <exit code>
  run_after_queue
  exit "$1"
}

run_mode_hook() {
  local name="$LOOP_MODE_HOOK_PREFIX$1" rc=0
  if [[ ! -e "$(hook_path "$name")" ]]; then
    say "no hook $name in $IQ_CUSTOM_DIR/scripts: unknown mode '$1'"
    exit "$EXIT_USAGE"
  fi
  run_hook "$name" || rc=$?
  exit "$rc"
}

run_before_planning() {
  local rc=0
  [[ "$IQ_SOURCE" == next ]] && ((LOOP_BEFORE_DONE == 0)) || return 0
  LOOP_BEFORE_DONE=1
  run_hook "$LOOP_BEFORE_HOOK" || rc=$?
  ((rc == 0)) && return 0
  say "blocked: $LOOP_BEFORE_HOOK exited $rc"
  ((rc == 1)) && rc=$EXIT_BLOCKED
  exit "$rc"
}

# A planned issue: resume an interrupted review first, else execute it.
loop_run_planned() { # <issue>
  local rc=1
  if declare -F resume_review >/dev/null; then
    rc=0
    resume_review "$1" || rc=$?
  fi
  ((rc <= 1)) || exit "$rc"
  ((rc == 0)) || execute_planned "$1"
  [[ "$IQ_SOURCE" == next ]] || exit "$EXIT_OK"
}

# The issue to run now into LOOP_PLANNED: empty when none or when it already
# landed in this run. Never call in `$(...)`: already_landed logs with say.
loop_planned() {
  LOOP_PLANNED="$(planned_issue)"
  if [[ -n "$LOOP_PLANNED" ]] && already_landed "$LOOP_PLANNED"; then
    LOOP_PLANNED=''
  fi
  return 0
}

loop_plan_pass() {
  prepare_tree
  run_before_planning
  pick_issue "$LOOP_PASS"
  if [[ "$PICKED" == "done" ]]; then
    say "queue done: the pick-issue hook has nothing more"
    loop_end "$EXIT_OK"
  fi
  plan_once "$PICKED"
  handle_outcome "$PLAN_OUTCOME"
  [[ "$PLAN_RESULT" != "done" ]] || loop_end "$EXIT_OK"
  return 0
}

loop_pass() {
  LOOP_PASS=$((LOOP_PASS + 1))
  if past_cutoff; then
    say "cutoff: it is past $CUTOFF_LABEL, so no mission starts"
    loop_end "$EXIT_CUTOFF"
  fi
  loop_planned
  if [[ -z "$LOOP_PLANNED" ]]; then
    loop_plan_pass
    return 0
  fi
  if ((IQ_EXECUTE == 0)); then
    say "waiting: #$LOOP_PLANNED has a brief; pass --execute to run it"
    exit "$EXIT_WAITING"
  fi
  loop_run_planned "$LOOP_PLANNED"
}

run_loop() {
  ensure_worktree
  require_plan_login
  if [[ "$IQ_SOURCE" != next && "$IQ_SOURCE" != '#'* ]]; then
    stop_at_cutoff
    run_mode_hook "$IQ_SOURCE"
  fi
  while true; do
    loop_pass
  done
}
