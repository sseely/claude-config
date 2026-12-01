#!/usr/bin/env bash
# Tests for lib/execute.sh (T9): execute_planned, exec_prompt, halt_mission,
# mission_base, already_landed and the after-land call, against real git in
# fixture repos with a claude stub that commits. Ported by name from the P smoke
# suite ('Execution' section) and the P/D/E realgit suites.
# shellcheck disable=SC2016,SC2034,SC2329 # check bodies are eval'd strings; vars are read there
# shellcheck source-path=SCRIPTDIR
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IQ_TEST_LIB="${IQ_TEST_LIB:-$HERE/lib}"
# shellcheck source=lib/assert.sh
source "$IQ_TEST_LIB/assert.sh" || { echo "cannot load $IQ_TEST_LIB/assert.sh" >&2; exit 2; }
# shellcheck source=lib/stubs.sh
source "$IQ_TEST_LIB/stubs.sh" || { echo "cannot load $IQ_TEST_LIB/stubs.sh" >&2; exit 2; }
# shellcheck source=lib/fixture.sh
source "$IQ_TEST_LIB/fixture.sh" || { echo "cannot load $IQ_TEST_LIB/fixture.sh" >&2; exit 2; }
SCRIPTS="$(cd "$HERE/.." && pwd)"
# Shared helpers normally come from env.sh; only fall back when undefined.
declare -F say >/dev/null || say() { printf '[mission-driver] %s\n' "$*"; }
EXIT_BLOCKED=2 EXIT_HALTED=4 EXIT_PLAN_LIMIT=5 EXIT_NOT_PLAN_LOGIN=78
TIME_FMT='+%a %H:%M' # from env.sh in the driver
declare -F write_report >/dev/null || write_report() { echo "$1" >>"$ROOT/report.log"; }
# T8's functions: brief_of <issue> -> brief path; run_hook <name> [args...]
declare -F brief_of >/dev/null || brief_of() { printf '%s\n' "${TEST_BRIEF-plans/m1/README.md}"; }
declare -F run_hook >/dev/null || run_hook() {
  local hook="$IQ_CUSTOM_DIR/scripts/$1"
  [[ -x "$hook" ]] || return 0
  shift
  (cd "$IQ_QUEUE_DIR" && "$hook" "$@")
}
export MISSION_LABEL_WAIT_INTERVAL=0 MISSION_LABEL_WAIT_TIMEOUT=2
for lib in session tree labels execute review; do
  # shellcheck source=/dev/null
  source "$SCRIPTS/lib/$lib.sh" || { echo "cannot load lib/$lib.sh" >&2; exit 2; }
done

ISSUE=108
DONE='MISSION: done'
BRIEF_PATH=plans/m1/README.md
ON_BRANCH_CALL="issue edit $ISSUE --remove-label queue:planned --add-label queue:on-branch"

# setup <inplace|worktree> <P|D|E>: fixture, config, globals, claude that commits
setup() {
  # a fresh stub dir each time: install_session_actor renames the claude stub
  if [[ -n "${ROOT:-}" ]]; then cd / || exit 2; fixture_cleanup; fi
  fixture_repo "$1" "$2"
  unset QUEUE_DIR WORKTREE_LINKS POLICY_FILES SETTINGS_FILE EXEC_ALLOWED_UNTRACKED \
    EXEC_PROMPT_EXTRA RULING_ISSUE_LABELS EXEC_TIMEOUT LANDED
  # shellcheck disable=SC1091
  source "$IQ_CUSTOM_DIR/config.sh"
  [[ -v WORKTREE_LINKS ]] || WORKTREE_LINKS=()
  [[ -v POLICY_FILES ]] || POLICY_FILES=()
  SETTINGS_FILE="${SETTINGS_FILE:-}"
  EXEC_MODEL=fable EXEC_TIMEOUT="${EXEC_TIMEOUT:-12h}" GH_TIMEOUT=30s
  EXEC_PROMPT_EXTRA='' RULING_ISSUE_LABELS=needs-ruling TEST_BRIEF=$BRIEF_PATH
  LANDED=' ' REVIEW=off # the review stage has its own suite (test_review.sh)
  mkdir -p "$ROOT/logs"
  IQ_REPO_DIR="$REPO" IQ_QUEUE_DIR="${QUEUE_DIR:-$REPO}" LOG_DIR="$ROOT/logs"
  export IQ_REPO_DIR IQ_QUEUE_DIR LOG_DIR
  ensure_worktree
  mkdir -p "$QUEUE/plans/m1" && echo brief >"$QUEUE/$BRIEF_PATH"
  install_session_actor
  BASE="$(git -C "$REPO" rev-parse origin/main)"
  echo squash >"$ROOT/mode"
  stub_script claude "$DONE"
}

# The claude stub, wrapped so a session changes the tree the way a real one would.
# Modes (file $ROOT/mode): squash (reset --soft onto the prompt's base, one
# commit), wip (one extra commit, not squashed), three (3 commits), branch (squash
# on another branch), none.
install_session_actor() {
  mv "$STUB_BIN/claude" "$STUB_BIN/claude.orig"
  cat >"$STUB_BIN/claude" <<'E'
#!/usr/bin/env bash
if [[ "${1:-}" != auth && -x "${IQ_ACT:-/nonexistent}" ]]; then "$IQ_ACT" "$@" >/dev/null 2>&1 || true; fi
exec "$(dirname "$0")/claude.orig" "$@"
E
  cat >"$ROOT/act.sh" <<'E'
#!/usr/bin/env bash
mode="$(cat "$ROOT/mode")"
base="$(printf '%s' "$2" | sed -n 's/.*on top of \([0-9a-f]\{40\}\) (git reset.*/\1/p')"
work() { echo "w$RANDOM" >>file; git add -A; git commit -q -m "$1"; }
case "$mode" in
  squash) git reset -q --soft "$base"; work 'feat: mission' ;;
  wip) work 'wip: part' ;;
  three) work c1; work c2; work c3 ;;
  branch) git switch -q -c other; git reset -q --soft "$base"; work 'feat: mission' ;;
  none) ;;
esac
E
  chmod +x "$STUB_BIN/claude" "$ROOT/act.sh"
  export IQ_ACT="$ROOT/act.sh"
}

# run_exec: execute_planned in a subshell (it exits); sets RC and OUT
run_exec() { OUT="$( ( execute_planned "${1:-$ISSUE}" ) 2>&1 )"; RC=$?; }
tree_git() { git -C "$QUEUE" "$@"; }
gh_calls() { stub_calls gh; }
prompt_of() { stub_calls claude | sed -n "${1:-1}p"; }
add_after_land() { # body of the fake hook, appended to a bash script
  { echo '#!/usr/bin/env bash'; cat; } >"$IQ_CUSTOM_DIR/scripts/after-land"
  chmod +x "$IQ_CUSTOM_DIR/scripts/after-land"
}

# --- P in place: a planned issue executes ---
setup inplace P
run_exec
check 'execute a planned issue' '[[ $RC == 0 ]]'
check 'marks on-branch' 'gh_calls | grep -qx "$ON_BRANCH_CALL"'
check 'clears the base ref' '! tree_git rev-parse -q --verify refs/mission-base/$ISSUE'
check 'prompt names the base' 'prompt_of | grep -q "on top of $BASE"'
check 'prompt gives the unsigned squash command' 'prompt_of | grep -qF "git reset --soft $BASE, then one git -c commit.gpgsign=false commit"'
check 'one commit on the base' '[[ "$(tree_git rev-list --count $BASE..HEAD)" == 1 ]]'
check 'untracked brief reached the commit' 'tree_git show --stat HEAD | grep -q plans/m1/README.md'
check 'comment names branch and sha' 'gh_calls | grep -q "issue comment $ISSUE --body On .feature/parity-queue. as $(tree_git rev-parse --short HEAD), unsigned and not pushed"'
check 'main untouched' '[[ "$(git -C "$REPO" rev-parse main)" == "$BASE" ]]'
check 'nothing pushed' '! git --git-dir="$ORIGIN" branch --list | grep -q parity-queue'
check 'report says running' 'grep -q "running #$ISSUE" "$ROOT/report.log"'
check 'exec model and timeout reach claude' 'prompt_of | grep -q -- "--model fable"'
check 'review stage runs between verify_landed and the relabel' \
  'v=$(grep -n "^  verify_landed " "$SCRIPTS/lib/execute.sh" | cut -d: -f1); [[ -n $v && "$(sed -n "$((v + 1))p" "$SCRIPTS/lib/execute.sh")" == "  run_review \"\$issue\" \"\$brief\" \"\$base\""* && "$(sed -n "$((v + 2))p" "$SCRIPTS/lib/execute.sh")" == "  _exec_land \"\$issue\"" ]]'
check 'REVIEW=off skips the review stage here' '! grep -q "REVIEW: " "$ROOT/logs/"*-review-tasks.md 2>/dev/null'

# --- label lag after the on-branch relabel (lib/labels.sh, source next) ---
setup inplace P
IQ_SOURCE=next run_exec
check 'source next: a listing without the issue needs no wait or warning' \
  '[[ $RC == 0 && "$OUT" != *"label lag"* && "$(gh_calls | grep -c "issue list --label queue:planned")" == 1 ]]'
setup inplace P
stub_route gh 'issue list*' "$ISSUE"
IQ_SOURCE=next run_exec
check 'source next: a listing that keeps the issue warns, the landing stands' \
  '[[ $RC == 0 && "$OUT" == *"still lists #$ISSUE after 2s (label lag)"* && "$(gh_calls | grep -c "issue list --label queue:planned")" == 3 ]]'
check 'the wait comes after the relabel' \
  '[[ "$(gh_calls | grep -n "" | grep -m1 "issue list" | cut -d: -f1)" -gt "$(gh_calls | grep -nx "$ON_BRANCH_CALL" | cut -d: -f1)" ]]'
setup inplace P
run_exec
check 'a named source never polls the listing' '! gh_calls | grep -q "issue list"'

# --- LANDED guard ---
setup inplace P
execute_planned "$ISSUE" >"$ROOT/out" 2>&1
check 'a landed issue is recorded' '[[ "$LANDED" == *" $ISSUE "* ]]'
check 'stale planned label is not re-run' 'OUT="$(already_landed $ISSUE)"; [[ $? == 0 ]]'
check 'says why it skipped' '[[ "$OUT" == *"#$ISSUE landed in this run"* ]]'
check 'another issue is not landed' '! already_landed 109 >/dev/null'
cd / || exit 2
fixture_cleanup

# --- after-land hook: called after relabel and comment, exit ignored ---
setup inplace P
add_after_land <<'E'
echo "$1 $2 gh-calls=$(wc -l <"$IQ_STUB_DIR/gh.calls" | tr -d ' ')" >>"$ROOT/afterland.log"
echo hook-stdout
exit 9
E
run_exec
check 'after-land exit is ignored' '[[ $RC == 0 ]]'
check 'after-land gets issue and short sha' '[[ "$(cut -d" " -f1,2 "$ROOT/afterland.log")" == "$ISSUE $(tree_git rev-parse --short HEAD)" ]]'
check 'after-land runs after relabel and comment' 'grep -q "gh-calls=2" "$ROOT/afterland.log"'
check 'after-land exit is logged' '[[ "$OUT" == *"after-land hook exited 9"* ]]'
check 'after-land stdout reaches the log' '[[ "$OUT" == *hook-stdout* ]]'
cd / || exit 2
fixture_cleanup

# --- halt: base ref kept, nothing marked, issue told, planned label kept ---
setup inplace P
stub_script claude 'MISSION: halted needs a ruling'
echo wip >"$ROOT/mode"
run_exec
check 'halted stops the run' '[[ $RC == 4 ]]'
check 'base ref survives a halt' '[[ "$(tree_git rev-parse refs/mission-base/$ISSUE)" == "$BASE" ]]'
check 'halt reaches the issue' 'gh_calls | grep -q "issue comment $ISSUE --body Mission halted, needs review: halted needs a ruling"'
check 'halt keeps planned label' '! gh_calls | grep -q "queue:planned"'
check 'nothing marked on-branch' '! gh_calls | grep -q "queue:on-branch"'
check 'halt is not recorded as landed' '[[ "$OUT" != *landed* ]]'

# --- resume: old base kept, prompt names it, one commit on the base ---
stub_script claude "$DONE"
echo squash >"$ROOT/mode"
check 'HEAD moved past the base' '[[ "$(tree_git rev-parse HEAD)" != "$BASE" ]]'
run_exec
check 'resume exits 0' '[[ $RC == 0 ]]'
check 'resume keeps the old base' 'prompt_of | grep -q "on top of $BASE"'
check 'resume squashes onto it' '[[ "$(tree_git rev-list --count $BASE..HEAD)" == 1 ]]'
check 'resume clears the base ref' '! tree_git rev-parse -q --verify refs/mission-base/$ISSUE'
check 'resume marks on-branch' 'gh_calls | grep -qx "$ON_BRANCH_CALL"'

# --- a rewritten base halts, a repeated halt halts ---
setup inplace P
stub_script claude 'MISSION: halted again'
echo wip >"$ROOT/mode"
run_exec
check 'second mission halts' '[[ $RC == 4 ]]'
tree_git update-ref "refs/mission-base/$ISSUE" "$(tree_git commit-tree -m rewritten -p "$BASE" "$(tree_git rev-parse 'HEAD^{tree}')")"
stub_reset claude
run_exec
check 'rewritten base halts' '[[ $RC == 4 && "$OUT" == *"no longer on the branch"* ]]'
check 'rewritten base never reaches claude' '[[ "$(stub_count claude)" == 0 ]]'

# --- verification failures: always exit 4, never done ---
setup inplace P
stub_script claude ''
echo none >"$ROOT/mode"
run_exec
check 'no mission outcome halts' '[[ $RC == 4 && "$OUT" == *"without an outcome line"* ]]'
check 'no outcome keeps the base ref' 'tree_git rev-parse -q --verify refs/mission-base/$ISSUE >/dev/null'

setup inplace P
stub_script claude '@exit 1'
run_exec
check 'exec crash halts' '[[ $RC == 4 && "$OUT" == *"the session exited 1"* ]]'

setup inplace P
stub_script claude '@limit'
run_exec
check 'exec limit stops' '[[ $RC == 5 ]]'
check 'exec limit marks nothing' '! gh_calls | grep -q "queue:on-branch"'

setup inplace P
echo three >"$ROOT/mode"
run_exec
check 'three commits is not done' '[[ $RC == 4 && "$OUT" == *"3 commits"* ]]'

setup inplace P
echo branch >"$ROOT/mode"
run_exec
check 'wrong branch is not done' '[[ $RC == 4 && "$OUT" == *"left branch '"'"'other'"'"'"* ]]'

setup inplace P
echo none >"$ROOT/mode"
echo stray >"$QUEUE/stray.txt"
run_exec
check 'dirty tree blocks before any session' '[[ $RC == 2 && "$(stub_count claude)" == 0 ]]'

setup inplace P
TEST_BRIEF=plans/gone/README.md
run_exec
check 'missing brief halts' '[[ $RC == 4 && "$OUT" == *"no brief found"*"plans/gone/README.md"* ]]'
check 'missing brief never reaches claude' '[[ "$(stub_count claude)" == 0 ]]'
TEST_BRIEF=''
run_exec
check 'no brief at all halts and says so' '[[ $RC == 4 && "$OUT" == *"nothing in the comments"* ]]'

# --- D10: the brief the planner just named wins over the comments ---
setup inplace P
TEST_BRIEF=plans/elsewhere/README.md PLAN_ISSUE=$ISSUE PLAN_BRIEF=plans/m1/README.md
run_exec
check 'D10: execute_planned runs the ready line'"'"'s brief for the planned issue' '[[ $RC == 0 ]] && prompt_of | grep -q "mission brief at plans/m1/README.md"'
PLAN_ISSUE='' PLAN_BRIEF=''

# --- gh failures: reading the brief, relabelling after the landing ---
setup inplace P
brief_of() { return 2; }
run_exec
check 'unreadable comments block (2) without a halt comment or a session' \
  '[[ $RC == 2 && "$OUT" == *"could not read #$ISSUE'"'"'s comments"* && "$(stub_count claude)" == 0 ]] && ! gh_calls | grep -q "issue comment"'
brief_of() { printf '%s\n' "${TEST_BRIEF-plans/m1/README.md}"; }
setup inplace P
stub_script gh '@exit 1'
run_exec
check 'a failed relabel after landing halts (4) and keeps the base ref' \
  '[[ $RC == 4 && "$OUT" == *"relabelling queue:planned -> queue:on-branch failed"* ]] && tree_git rev-parse -q --verify refs/mission-base/$ISSUE >/dev/null'
check 'the landed mission commit stays on the branch' '[[ "$(tree_git rev-list --count $BASE..HEAD)" == 1 ]]'

# --- exec_prompt ---
setup inplace P
RULING_ISSUE_LABELS='parity and needs-ruling'
EXEC_PROMPT_EXTRA='WRITE-BOUNDARY-X FILING-RULES-Y'
PROMPT="$(exec_prompt "$BRIEF_PATH" abc1234 "$ISSUE")"
check 'exec prompt parks row questions' '[[ "$PROMPT" == *"labelled parity and needs-ruling"* ]]'
check 'exec prompt carries EXEC_PROMPT_EXTRA' '[[ "$PROMPT" == *"WRITE-BOUNDARY-X FILING-RULES-Y"* ]]'
check 'exec prompt names brief, branch and base' '[[ "$PROMPT" == *"mission brief at $BRIEF_PATH, on branch feature/parity-queue"* && "$PROMPT" == *"on top of abc1234 (git reset --soft abc1234,"* ]]'
check 'exec prompt asks for an unsigned commit' '[[ "$PROMPT" == *"git -c commit.gpgsign=false commit"* ]]'
check 'exec prompt footer rule' '[[ "$PROMPT" == *"Refs: #$ISSUE"*"no '"'"'Closes'"'"'"* ]]'
check 'exec prompt asks to finish all unblocked work (P3-105)' '[[ "$PROMPT" == *"Finishing work: finish every unblocked task"*"list each blocked task"*"never end a turn while unblocked work remains"* ]]'
check 'exec prompt ends with the outcome line rule' '[[ "$PROMPT" == *"exactly one line: '"'"'${EXEC_OUTCOME_PREFIX}done'"'"'"* ]]'
RULING_ISSUE_LABELS=needs-ruling EXEC_PROMPT_EXTRA=''
PROMPT="$(exec_prompt "$BRIEF_PATH" abc1234 "$ISSUE")"
check 'default ruling label' '[[ "$PROMPT" == *"labelled needs-ruling"* ]]'
check 'empty extra adds nothing' '[[ "$PROMPT" != *"  "* ]]'

# --- halt_mission and mission_base ---
setup inplace P
check 'halt_mission exits 4' '( halt_mission 7 "why not" ) >/dev/null 2>&1; [[ $? == 4 ]]'
check 'halt_mission comments the reason' 'gh_calls | grep -q "issue comment 7 --body Mission halted, needs review: why not"'
cd "$REPO" || exit 2
head_now="$(git rev-parse HEAD)"
check 'mission_base records HEAD on first use' '[[ "$(mission_base 5)" == "$head_now" && "$(git rev-parse refs/mission-base/5)" == "$head_now" ]]'
git commit -q --allow-empty -m 'chore: later'
check 'mission_base keeps the recorded base' '[[ "$(mission_base 5)" == "$head_now" ]]'

# --- D and E (worktree): full cycle, halt, resume ---
for shape in D E; do
  setup worktree "$shape"
  stub_script claude 'MISSION: halted a question'
  echo wip >"$ROOT/mode"
  run_exec
  check "$shape halt exits 4" '[[ $RC == 4 ]]'
  check "$shape untracked brief reached the session" 'tree_git show --stat HEAD | grep -q plans/m1/README.md'
  check "$shape base ref survives a halt" '[[ "$(tree_git rev-parse refs/mission-base/$ISSUE)" == "$BASE" ]]'
  check "$shape prompt names the base" 'prompt_of | grep -q "on top of $BASE"'
  check "$shape nothing marked on-branch" '! gh_calls | grep -q "queue:on-branch"'
  check "$shape halt reaches the issue" 'gh_calls | grep -q "Mission halted, needs review: halted a question"'
  stub_script claude "$DONE"
  echo squash >"$ROOT/mode"
  add_after_land <<'E'
for member in 150 151; do
  gh issue edit "$member" --remove-label queue:subsumed --add-label queue:on-branch
done
E
  run_exec
  check "$shape resume exits 0" '[[ $RC == 0 ]]'
  check "$shape resume still squashes to the first base" 'prompt_of | grep -q "on top of $BASE"'
  check "$shape one commit on the base" '[[ "$(tree_git rev-list --count $BASE..HEAD)" == 1 ]]'
  check "$shape base ref cleared" '! tree_git rev-parse -q --verify refs/mission-base/$ISSUE'
  check "$shape marked on-branch" 'gh_calls | grep -qx "$ON_BRANCH_CALL"'
  check "$shape main untouched" '[[ "$(git -C "$REPO" rev-parse main)" == "$BASE" && "$(git -C "$REPO" branch --show-current)" == main ]]'
  check "$shape nothing pushed" '! git --git-dir="$ORIGIN" branch --list | grep -q issue-queue'
  check "$shape members marked on-branch with it" 'gh_calls | grep -qx "issue edit 150 --remove-label queue:subsumed --add-label queue:on-branch" && gh_calls | grep -qx "issue edit 151 --remove-label queue:subsumed --add-label queue:on-branch"'
  cd / || exit 2
  fixture_cleanup
done

cd / || exit 2
fixture_cleanup
summary
