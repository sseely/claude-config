#!/usr/bin/env bash
# End-to-end tests for the whole driver (T10): plan, execute, halt, resume and review scenarios (P/D/E realgit
# ports, P smoke, already_landed, resume_review join, real review stage).
# Shared setup lives in e2e_helpers.sh.
# shellcheck disable=SC2016,SC2034,SC2329,SC1091 # check bodies are eval'd strings
# shellcheck source-path=SCRIPTDIR
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/e2e_helpers.sh" || { echo "cannot load e2e_helpers.sh" >&2; exit 2; }

# --- D worktree: plan, halt, resume (D/E realgit) ---
setup worktree D
stub_script claude "$READY"
clock 1
run "#$ISSUE"
check 'plan exits 0' '[[ $RC == 0 ]]'
check 'queue worktree created on the queue branch' '[[ "$(tree_git branch --show-current)" == chore/issue-queue ]]'
check 'queue branch starts at origin/main' '[[ "$(tree_git rev-parse HEAD)" == "$BASE" ]]'
check 'planner ran in the queue worktree' '[[ "$(tail -n 1 "$ROOT/plan.cwds")" == "$(cd "$QUEUE" && pwd -P)" ]]'
check 'planner gets the branch' 'argv | grep -q -- "--unattended #$ISSUE --branch chore/issue-queue"'
check 'children get the queue settings' 'argv | grep -q -- "--settings $REPO/.claude/queue-settings.json"'
check 'children get the queue policy' 'argv | grep -q -- "--append-system-prompt-file $REPO/.claude/queue-policy.md"'
check 'main checkout still on main' '[[ "$(git -C "$REPO" branch --show-current)" == main ]]'
check 'plan-only run leaves the lock released' '[[ ! -d "$LOGD/driver.lock" ]]'

stub_reset claude gh; stub_script claude 'MISSION: halted a question'
echo wip >"$ROOT/mode"
clock 1
run "#$ISSUE" --execute
check 'halt exits 4' '[[ $RC == 4 ]]'
check 'untracked brief reached the session' 'grep -q "^?? plans/m1/" "$ROOT/exec.status"'
check 'base ref survives a halt' '[[ "$(tree_git rev-parse refs/mission-base/$ISSUE)" == "$BASE" ]]'
check 'exec prompt names the base and unsigned commit' 'argv | grep -q "on top of $BASE (git reset --soft $BASE, then one git -c commit.gpgsign=false commit)"'
check 'nothing marked on-branch' '! gh_calls | grep -q -- "--add-label queue:on-branch"'
check 'halt reaches the issue' 'gh_calls | grep -q "Mission halted, needs review: halted a question"'
check 'halted run still writes the report' '[[ -s "$R" ]] && grep -q "a mission halted" "$R"'

stub_reset claude gh; stub_script claude "$DONE"
echo squash >"$ROOT/mode"
clock 1
run "#$ISSUE" --execute
check 'resume exits 0' '[[ $RC == 0 ]]'
check 'resume still squashes to the first base' 'argv | grep -q "on top of $BASE"'
check 'one commit on the base' '[[ "$(tree_git rev-list --count $BASE..HEAD)" == 1 ]]'
check 'base ref cleared' '! tree_git rev-parse -q --verify refs/mission-base/$ISSUE >/dev/null'
check 'marked on-branch' 'gh_calls | grep -qx "issue edit $ISSUE --remove-label queue:planned --add-label queue:on-branch"'
check 'main untouched' '[[ "$(git -C "$REPO" rev-parse main)" == "$BASE" ]]'
check 'nothing pushed' '! git --git-dir="$ORIGIN" branch --list | grep -q issue-queue'
check 'report names the mission commit' 'grep -q "fix: mission" "$R"'
check 'report says how it ended' 'grep -q "finished cleanly" "$R"'

# --- named-issue stops (D/E realgit) ---
setup worktree D
echo 0 >"$ROOT/ready_n"
stub_script claude 'PLAN-MISSION: parked #120 needs a ruling'
clock 1
run '#120'
check 'parking the named issue exits 2' '[[ $RC == 2 ]]'
check 'parked issue relabelled' 'gh_calls | grep -qx "issue edit 120 --remove-label queue:ready --add-label needs-ruling"'

setup worktree D
echo 0 >"$ROOT/ready_n"
stub_script claude "$PDONE"
clock 1
run next
tree_git status >/dev/null 2>&1 && echo dirt >>"$QUEUE/file"
stub_reset claude
clock 1
run next
check 'dirty queue worktree blocks' '[[ $RC == 2 ]] && grep -q "dirty" <<<"$OUT"'
check 'no session started on a dirty tree' '[[ "$(claude_calls)" == 0 ]]'

setup worktree D
echo 0 >"$ROOT/ready_n"
EXTRA_ENV=(ANTHROPIC_API_KEY=x)
clock 1
run next
check 'api key refused' '[[ $RC == 78 ]]'
check 'refused run starts no session' '[[ "$(claude_calls)" == 0 ]]'
check 'refused run is reported' 'grep -q "not on the plan login" "$R"'

# --- D cutoff and queue done ---
setup worktree D
clock 0
run next --execute
check 'cutoff exits 6' '[[ $RC == 6 ]]'
check 'cutoff starts no session' '[[ "$(claude_calls)" == 0 ]] && ! grep -q "planning next" <<<"$OUT"'
check 'cutoff leaves a report' 'grep -q "stopped at the 22:00 cutoff" "$R"'
check 'cutoff releases the lock' '[[ ! -d "$LOGD/driver.lock" ]]'

setup worktree D
echo 0 >"$ROOT/ready_n"
stub_script claude "$PDONE"
clock 1
run next
check 'queue done exits 0' '[[ $RC == 0 ]]'
check 'lock released' '[[ ! -d "$LOGD/driver.lock" ]]'
check 'report says finished cleanly' 'grep -q "finished cleanly" "$R"'

mkdir -p "$LOGD/driver.lock"
echo 999999 >"$LOGD/driver.lock/pid"
stub_reset claude; stub_script claude "$PDONE"
clock 1
run next
check 'dead lock is stale; queue done exits 0' '[[ $RC == 0 ]]'

# --- P in place (P realgit): full queue, halt, resume ---
setup inplace P
stub_script claude "$READY" "$DONE" "$PDONE"
clock 3
run next --execute
check 'queue runs to done' '[[ $RC == 0 ]]'
check 'branch created at main' '[[ "$(git -C "$REPO" rev-parse feature/parity-queue~1)" == "$BASE" ]]'
check 'in-place run stands on the queue branch' '[[ "$(git -C "$REPO" branch --show-current)" == feature/parity-queue ]]'
check 'untracked brief reached the session' 'grep -q "^?? plans/m1/" "$ROOT/exec.status"'
check 'one commit on the base' '[[ "$(git -C "$REPO" rev-list --count $BASE..HEAD)" == 1 ]]'
check 'planner then executor then planner' '[[ "$(claude_calls)" == 3 ]]'
check 'base ref cleared' '! git -C "$REPO" rev-parse -q --verify refs/mission-base/$ISSUE >/dev/null'
check 'marked on-branch' 'gh_calls | grep -qx "issue edit $ISSUE --remove-label queue:planned --add-label queue:on-branch"'
check 'main untouched' '[[ "$(git -C "$REPO" rev-parse main)" == "$BASE" ]]'
check 'nothing pushed' '! git --git-dir="$ORIGIN" branch --list | grep -q parity-queue'
check 'report names the mission commit' 'grep -q "fix: mission" "$R"'
check 'report gives first-push commands' 'grep -q "git rebase --force-rebase -S origin/main" "$R" && grep -q "gh pr create --draft" "$R"'
check 'queue-done run reports a clean finish' 'grep -q "finished cleanly" "$R"'

echo wip >"$ROOT/mode"
echo 1 >"$ROOT/ready_n"
stub_reset claude; stub_script claude "$READY" 'MISSION: halted a question'
clock 2
run '#108' --execute
check 'second mission halts' '[[ $RC == 4 ]]'
check 'report holds signing while halted' 'grep -q "Do not sign or push yet: #$ISSUE halted" "$R"'
git -C "$REPO" update-ref "refs/mission-base/$ISSUE" "$(git -C "$REPO" commit-tree -m rewritten -p "$BASE" "$(git -C "$REPO" rev-parse 'HEAD^{tree}')")"
stub_reset claude; stub_script claude "$DONE"
clock 1
run '#108' --execute
check 'rewritten base halts' '[[ $RC == 4 ]] && grep -q "no longer on the branch" <<<"$OUT"'

# --- P smoke ---
setup inplace P
clock 0
run next --execute
check 'cutoff leaves a report' '[[ $RC == 6 && -s "$R" ]] && grep -q "stopped at the 02:00 cutoff" "$R"'

setup inplace P
stub_script claude 'PLAN-MISSION: waiting on a ruling'
clock 1
run next
check 'a waiting brief exits 10 and leaves a report' '[[ $RC == 10 ]] && grep -q "waiting" "$R"'

setup inplace P
stub_script claude 'no outcome here'
clock 1
run next
check 'no outcome line exits 3 and leaves a report' '[[ $RC == 3 && -s "$R" ]]'

# --- already_landed guard ---
setup inplace P
touch "$ROOT/stale"
stub_script claude "$READY" "$DONE" "$PDONE"; clock 3
run next --execute
check 'a stale planned label is not run again' '[[ $RC == 0 && "$(claude_calls)" == 3 ]] && grep -q "#$ISSUE landed in this run" <<<"$OUT"'
check 'stale planned label: one mission commit only' '[[ "$(git -C "$REPO" rev-list --count $BASE..HEAD)" == 1 ]]'

# --- planned brief waits without --execute ---
setup inplace P
touch "$ROOT/planned"; mkdir -p "$REPO/plans/m1"; echo brief >"$REPO/plans/m1/README.md"
clock 1
run next
check 'planned issue without --execute exits 10' '[[ $RC == 10 ]] && grep -q "pass --execute" <<<"$OUT"'
check 'waiting run starts no session' '[[ "$(claude_calls)" == 0 ]]'

# --- resume_review join (T11): defined and undefined ---
fake_review() { # <rc>: define the resume join in the driver copy; 0 resumes, 1 does not, 99 = exit 4
  rm -f "$DRV/lib/zz_no_resume.sh"
  cat >"$DRV/lib/zz_fake_review.sh" <<E
resume_applies() {
  echo "\$1" >>"$ROOT/review.calls"
  [[ "$1" == 1 ]] && return 1
  return 0
}
resume_run() {
  [[ "$1" == 99 ]] && exit 4
  rm -rf "$ROOT/planned" "$REPO/plans"
}
E
}
planned_setup() {
  setup inplace P
  echo 0 >"$ROOT/ready_n"
  touch "$ROOT/planned"; mkdir -p "$REPO/plans/m1"; echo brief >"$REPO/plans/m1/README.md"
  stub_script claude "$DONE"
}

planned_setup
clock 1
run "#$ISSUE" --execute
check 'no resume join: execute_planned runs' '[[ $RC == 0 && "$(claude_calls)" == 1 ]] && gh_calls | grep -q queue:on-branch'

planned_setup; fake_review 0
clock 1
run "#$ISSUE" --execute
check 'resume_review 0: ran the review and landing, no execution' '[[ $RC == 0 && "$(claude_calls)" == 0 ]]'
check 'resume_review gets the issue' '[[ "$(cat "$ROOT/review.calls")" == "$ISSUE" ]]'

planned_setup; fake_review 1
clock 1
run "#$ISSUE" --execute
check 'resume_review 1: execute_planned runs' '[[ $RC == 0 && "$(claude_calls)" == 1 && "$(cat "$ROOT/review.calls")" == "$ISSUE" ]]'

planned_setup; fake_review 99
clock 1
run "#$ISSUE" --execute
check 'resume_review exiting 4 ends the run, no execution' '[[ $RC == 4 && "$(claude_calls)" == 0 ]]'

planned_setup; fake_review 0
stub_script claude "$PDONE"
clock 2
run next --execute
check 'resume_review 0 in a queue run: loop continues to planner done' '[[ $RC == 0 ]]'


# --- gh failures and a missing label never re-plan or pass silently ---
setup inplace P; touch "$ROOT/gh_list_fails"
clock 1
run next --execute
check 'gh failing to list queue:planned blocks (2) and says so' '[[ $RC == 2 && "$(claude_calls)" == 0 ]] && grep -q "could not list the queue:planned issues" <<<"$OUT"'

setup inplace P; touch "$ROOT/nolabel"
stub_script claude "$READY" "$READY"; clock 3
run "#$ISSUE" --execute
check 'named source: a brief with no planned label blocks instead of planning again' '[[ $RC == 2 && "$(claude_calls)" == 1 ]] && grep -q "has a brief (plans/m1/README.md) but queue:planned does not list it" <<<"$OUT"'

# --- TERM stops the running session, not only the driver ---
setup inplace P
# the session itself sleeps (a real claude would be stopped the same way)
printf '%s\n' '#!/usr/bin/env bash' 'if [[ "${1:-}" == auth ]]; then echo "{\"authMethod\":\"claude.ai\"}"; exit 0; fi' \
  "echo \$\$ >'$ROOT/session.pid'; pwd -P >>'$ROOT/plan.cwds'" 'exec sleep 31.5' >"$STUB_BIN/claude"
clock 2
(cd "$ROOT" && exec env "${UNSET_ENV[@]}" MISSION_LOG_DIR="$LOGD" MISSION_REPO_DIR="$REPO" MISSION_REVIEW=off \
  IQ_STUB_CUTOFF_BASE="$CUTOFF_BASE" "$BASH" "$DRV/mission-driver.sh" next --execute >"$ROOT/sig.out" 2>&1) &
SIG_PID=$!
for _ in $(seq 100); do [[ -s "$ROOT/plan.cwds" ]] && break; sleep 0.1; done
sleep 0.5
SIG_T0=$SECONDS
kill -TERM "$SIG_PID"
wait "$SIG_PID"; RC=$?
SESSION_SLEEPER="$(cat "$ROOT/session.pid")"
for _ in $(seq 50); do kill -0 "$SESSION_SLEEPER" 2>/dev/null || break; sleep 0.1; done
check 'TERM during a session: exit 143 within seconds' '[[ $RC == 143 && $((SECONDS - SIG_T0)) -lt 15 ]]'
check 'TERM during a session: the session is stopped too' '[[ -n "$SESSION_SLEEPER" ]] && ! kill -0 "$SESSION_SLEEPER" 2>/dev/null'
check 'TERM during a session: lock released, report says so' '[[ ! -d "$LOGD/driver.lock" ]] && grep -q "stopped by a signal" "$R"'

# --- review stage through the full driver: the real lib/review.sh, REVIEW on ---
real_review() { rm -f "$DRV/lib/zz_no_resume.sh"; EXTRA_ENV=(MISSION_REVIEW=on); }
TASKS="$LOGD/m1-review-tasks.md"

planned_setup; real_review; TASKS="$LOGD/m1-review-tasks.md"
stub_script claude "$DONE" 'REVIEW: done 1 0'
clock 1
run "#$ISSUE" --execute
check 'review: exec then review session, exit 0' '[[ $RC == 0 && "$(claude_calls)" == 2 ]] && argv 2 | grep -q "Review the mission just landed"'
check 'review: relabelled on-branch' 'gh_calls | grep -qx "issue edit $ISSUE --remove-label queue:planned --add-label queue:on-branch"'
check 'review: pre-review tag at the landed commit' '[[ "$(git -C "$REPO" rev-parse m1/pre-review)" == "$(git -C "$REPO" rev-parse HEAD)" ]]'
check 'review: tasks file ends with the REVIEW line' '[[ "$(tail -n 1 "$TASKS")" == "REVIEW: done 1 0" ]]'
check 'review: one commit on the base' '[[ "$(git -C "$REPO" rev-list --count $BASE..HEAD)" == 1 ]]'

planned_setup; real_review; TASKS="$LOGD/m1-review-tasks.md"
stub_script claude "$DONE" 'REVIEW: halted needs a ruling'
clock 1
run "#$ISSUE" --execute
check 'review halt exits 4' '[[ $RC == 4 && "$(claude_calls)" == 2 ]]'
check 'review halt comments Review stage' 'gh_calls | grep -q "issue comment $ISSUE --body Review stage: halted needs a ruling"'
check 'review halt: issue not relabelled' '! gh_calls | grep -q -- "--add-label queue:on-branch"'
check 'review halt keeps the base ref' '[[ "$(git -C "$REPO" rev-parse refs/mission-base/$ISSUE)" == "$BASE" ]]'
check 'review halt records the REVIEW line' '[[ "$(tail -n 1 "$TASKS")" == "REVIEW: halted needs a ruling" ]]'

stub_reset claude gh
stub_script claude 'REVIEW: done 0 0'
clock 1
run "#$ISSUE" --execute
check 'review resume: exit 0' '[[ $RC == 0 ]]'
check 'review resume: only the review session ran, no exec session' '[[ "$(claude_calls)" == 1 ]] && argv 1 | grep -q "Review the mission just landed" && ! argv 1 | grep -q "Execute the mission brief"'
check 'review resume: relabelled on-branch' 'gh_calls | grep -qx "issue edit $ISSUE --remove-label queue:planned --add-label queue:on-branch"'
check 'review resume: base ref cleared' '! git -C "$REPO" rev-parse -q --verify refs/mission-base/$ISSUE >/dev/null'
check 'review resume: tasks file ends with the new REVIEW line' '[[ "$(tail -n 1 "$TASKS")" == "REVIEW: done 0 0" ]]'

planned_setup; real_review; TASKS="$LOGD/m1-review-tasks.md"
stub_script claude "$DONE" 'REVIEW: halted needs a ruling'
clock 1
run "#$ISSUE" --execute
stub_reset claude gh; touch "$ROOT/gh_edit_fails"
stub_script claude 'REVIEW: done 0 0'
clock 1
run "#$ISSUE" --execute
check 'review resume: a failed relabel halts (set -e holds on the resume path)' '[[ $RC == 4 ]] && grep -q "relabelling queue:planned -> queue:on-branch failed" <<<"$OUT"'
check 'review resume: the base ref is kept for the next try' 'git -C "$REPO" rev-parse -q --verify refs/mission-base/$ISSUE >/dev/null'

summary
