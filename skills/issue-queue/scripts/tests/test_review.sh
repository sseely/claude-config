#!/usr/bin/env bash
# Tests for lib/review.sh (T11): run_review, resume_review, review_prompt and the
# execute_planned call site, against real git in fixture repos with a claude stub
# that commits. One group per step of the D12 review contract (steps 1-6).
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
declare -F say >/dev/null || say() { printf '[mission-driver] %s\n' "$*"; }
EXIT_BLOCKED=2 EXIT_HALTED=4 EXIT_PLAN_LIMIT=5 EXIT_NOT_PLAN_LOGIN=78
TIME_FMT='+%a %H:%M' # from env.sh in the driver
declare -F write_report >/dev/null || write_report() { echo "$1" >>"$ROOT/report.log"; }
declare -F brief_of >/dev/null || brief_of() { printf '%s\n' "${TEST_BRIEF-plans/m1/README.md}"; }
declare -F run_hook >/dev/null || run_hook() { return 0; }
export MISSION_LABEL_WAIT_INTERVAL=0 MISSION_LABEL_WAIT_TIMEOUT=2
for lib in session tree labels execute review; do
  # shellcheck source=/dev/null
  source "$SCRIPTS/lib/$lib.sh" || { echo "cannot load lib/$lib.sh" >&2; exit 2; }
done

ISSUE=108
DONE='MISSION: done'
BRIEF_PATH=plans/m1/README.md
MISSION=m1
TASKS_COPY=
ON_BRANCH_CALL="issue edit $ISSUE --remove-label queue:planned --add-label queue:on-branch"

# setup <inplace|worktree> <P|D|E>: fixture, globals, an actor-wrapped claude.
setup() {
  if [[ -n "${ROOT:-}" ]]; then cd / || exit 2; fixture_cleanup; fi
  fixture_repo "$1" "$2"
  unset QUEUE_DIR WORKTREE_LINKS POLICY_FILES SETTINGS_FILE EXEC_ALLOWED_UNTRACKED \
    EXEC_PROMPT_EXTRA RULING_ISSUE_LABELS EXEC_TIMEOUT LANDED
  # shellcheck disable=SC1091
  source "$IQ_CUSTOM_DIR/config.sh"
  [[ -v WORKTREE_LINKS ]] || WORKTREE_LINKS=()
  [[ -v POLICY_FILES ]] || POLICY_FILES=()
  SETTINGS_FILE="${SETTINGS_FILE:-}"
  EXEC_MODEL=fable EXEC_TIMEOUT=12h REVIEW_MODEL=rmodel REVIEW_TIMEOUT=4h GH_TIMEOUT=30s
  REVIEW=on EXEC_PROMPT_EXTRA='' RULING_ISSUE_LABELS=needs-ruling TEST_BRIEF=$BRIEF_PATH
  LANDED=' '
  mkdir -p "$ROOT/logs"
  IQ_REPO_DIR="$REPO" IQ_QUEUE_DIR="${QUEUE_DIR:-$REPO}" LOG_DIR="$ROOT/logs"
  export IQ_REPO_DIR IQ_QUEUE_DIR LOG_DIR
  TASKS_COPY="$LOG_DIR/$MISSION$REVIEW_TASKS_SUFFIX"
  ensure_worktree
  mkdir -p "$QUEUE/plans/m1" && echo brief >"$QUEUE/$BRIEF_PATH"
  install_actor
  BASE="$(git -C "$REPO" rev-parse origin/main)"
  echo fix >"$ROOT/rmode"
  stub_script claude "$DONE" 'REVIEW: done 2 1'
}

# The claude stub, wrapped. A prompt naming /code-review is the review session
# (modes in $ROOT/rmode: fix, none, extra, dirty); any other is the exec session,
# which squashes onto the prompt's base and tags pre-squash.
install_actor() {
  mv "$STUB_BIN/claude" "$STUB_BIN/claude.orig"
  cat >"$STUB_BIN/claude" <<'E'
#!/usr/bin/env bash
if [[ "${1:-}" != auth && -x "${IQ_ACT:-/nonexistent}" ]]; then "$IQ_ACT" "$@" >/dev/null 2>&1 || true; fi
exec "$(dirname "$0")/claude.orig" "$@"
E
  cat >"$ROOT/act.sh" <<'E'
#!/usr/bin/env bash
work() { echo "w$RANDOM" >>file; git add -A; git -c commit.gpgsign=false commit -q "$@"; }
if [[ "$2" == *'/code-review'* ]]; then
  case "$(cat "$ROOT/rmode")" in
    fix) printf -- '- fixed one\n## Refuted\n- refuted one file:1\n' >"$LOG_DIR/m1-review-tasks.md"
         echo fixed >>file; git add -A; git -c commit.gpgsign=false commit -q --amend --no-edit ;;
    extra) work -m 'fix: extra' ;;
    dirty) echo stray >stray.txt ;;
  esac
else
  base="$(printf '%s' "$2" | sed -n 's/.*on top of \([0-9a-f]\{40\}\) (git reset.*/\1/p')"
  git tag -f m1/pre-squash HEAD
  echo "w$RANDOM" >>file; git add -A; git reset -q --soft "$base"; work -m 'feat: mission'
fi
E
  chmod +x "$STUB_BIN/claude" "$ROOT/act.sh"
  export IQ_ACT="$ROOT/act.sh"
}

run_exec() { OUT="$( ( execute_planned "${1:-$ISSUE}" ) 2>&1 )"; RC=$?; }
tree_git() { git -C "$QUEUE" "$@"; }
gh_calls() { stub_calls gh; }
prompt_of() { stub_calls claude | sed -n "${1:-1}p"; }
halt_comment() { gh_calls | grep -q "issue comment $ISSUE --body Review stage: $1"; }

# --- steps 1-3: a landed mission is reviewed, fixed and relabeled ---
setup inplace P
run_exec
PRE_SQUASH="$(tree_git rev-parse m1/pre-squash)"
check 'review runs after the exec session lands' '[[ $RC == 0 && "$(stub_count claude)" == 2 ]]'
check 'step 2: pre-review tag exists' 'tree_git rev-parse -q --verify refs/tags/m1/pre-review >/dev/null'
check 'step 2: pre-review tag is the landed sha, before the fixes' '[[ "$(tree_git rev-parse m1/pre-review)" != "$(tree_git rev-parse HEAD)" && "$(tree_git rev-parse m1/pre-review^)" == "$BASE" ]]'
check 'step 2: pre-squash is untouched' '[[ "$PRE_SQUASH" != "$(tree_git rev-parse m1/pre-review)" ]]'
check 'step 3: review prompt carries the commit range' 'prompt_of 2 | grep -qF "/code-review \"commit range $BASE..HEAD\""'
check 'step 3: review prompt fixes every level incl. Notes' 'prompt_of 2 | grep -q "Critical, Warning, Suggestion and Note" && prompt_of 2 | grep -q "adding the comment it suggests"'
check 'step 3: review prompt lists refuted findings with file:line' 'prompt_of 2 | grep -q "list it with file:line evidence"'
check 'step 3: review prompt amends unsigned and copies the tasks file' 'prompt_of 2 | grep -qF "commit.gpgsign=false commit --amend" && prompt_of 2 | grep -qF "copy code-review-tasks.md to $TASKS_COPY"'
check 'step 3: review prompt names its outcome lines' 'prompt_of 2 | grep -qF "REVIEW: done <fixed> <refuted>" && prompt_of 2 | grep -qF "REVIEW: halted <reason>"'
check 'step 3: review uses REVIEW_MODEL' 'prompt_of 2 | grep -q -- "--model rmodel"'
check 'step 4: one commit on the base, tree clean' '[[ "$(tree_git rev-list --count $BASE..HEAD)" == 1 && -z "$(tree_git status --porcelain)" ]]'
check 'step 3: the fix is amended into the commit' 'tree_git show HEAD:file | grep -q fixed'
check 'step 3: tasks file copied to LOG_DIR' 'grep -q "fixed one" "$TASKS_COPY"'
check 'step 3: tasks file absent from the tree' '[[ ! -e "$QUEUE/code-review-tasks.md" ]]'
check 'step 3: final line appended for the report' '[[ "$(tail -n 1 "$TASKS_COPY")" == "REVIEW: done 2 1" ]]'
check 'review outcome is logged' '[[ "$OUT" == *"REVIEW: done 2 1"* ]]'
check 'review lands, then relabels' '[[ $RC == 0 ]] && gh_calls | grep -qx "$ON_BRANCH_CALL"'
check 'base ref cleared after the review' '! tree_git rev-parse -q --verify refs/mission-base/$ISSUE'

# --- step 3: a session that copied no file still leaves the line ---
setup inplace P
echo none >"$ROOT/rmode"
run_exec
check 'no copied file: the line alone is recorded' '[[ $RC == 0 && "$(grep -c . "$TASKS_COPY")" == 1 && "$(cat "$TASKS_COPY" | tr -d "\n")" == "REVIEW: done 2 1" ]]'

# --- step 4: every failure is exit 4 with a Review stage comment ---
setup inplace P
stub_script claude "$DONE" 'REVIEW: halted needs a ruling'
echo none >"$ROOT/rmode"
run_exec
check 'step 4: halted line exits 4' '[[ $RC == 4 ]]'
check 'step 4: halt comment starts with Review stage:' 'halt_comment "halted needs a ruling"'
check 'step 4: halted outcome recorded for the report' '[[ "$(tail -n 1 "$TASKS_COPY")" == "REVIEW: halted needs a ruling" ]]'
check 'step 4: halt marks nothing on-branch' '! gh_calls | grep -q "queue:on-branch"'
check 'step 4: halt keeps the base ref' 'tree_git rev-parse -q --verify refs/mission-base/$ISSUE >/dev/null'

setup inplace P
stub_script claude "$DONE" ''
run_exec
check 'step 4: missing last line exits 4' '[[ $RC == 4 ]] && halt_comment "the session ended without a REVIEW: line"'

setup inplace P
stub_script claude "$DONE" '@exit 124'
run_exec
check 'step 4: timeout exits 4' '[[ $RC == 4 ]] && halt_comment "the session timed out after 4h"'

setup inplace P
stub_script claude "$DONE" '@exit 1'
run_exec
check 'step 4: crash exits 4' '[[ $RC == 4 ]] && halt_comment "the session exited 1"'

setup inplace P
echo extra >"$ROOT/rmode"
run_exec
check 'step 4: failed verify_landed exits 4' '[[ $RC == 4 ]] && halt_comment "the review left the mission unverifiable: reported done but left branch .feature/parity-queue., 2 commits"'
check 'step 4: failed verify marks nothing on-branch' '! gh_calls | grep -q "queue:on-branch"'

setup inplace P
echo dirty >"$ROOT/rmode"
run_exec
check 'step 4: a dirty tree after review exits 4' '[[ $RC == 4 ]] && halt_comment "the review left the mission unverifiable"'

# --- step 5: resume at the review, no exec session ---
setup inplace P
stub_script claude "$DONE" 'REVIEW: halted not yet'
echo none >"$ROOT/rmode"
run_exec
EXEC_CALLS="$(stub_count claude)"
stub_script claude 'REVIEW: done 3 0'
RESUME_OUT="$( ( resume_review "$ISSUE"; echo "rc=$?" ) 2>&1 )"
check 'step 5: resume_review returns 0 and runs the review' '[[ "$RESUME_OUT" == *"rc=0"* && "$RESUME_OUT" == *"REVIEW: done 3 0"* ]]'
check 'step 5: only the review session ran again' '[[ "$(stub_count claude)" == $((EXEC_CALLS + 1)) && "$(stub_calls claude | tail -n 1 | grep -c "commit range")" == 1 && "$(stub_calls claude | grep -c "Execute the mission brief")" == 1 ]]'
check 'step 5: resumed review prompt uses the first base' 'prompt_of "$((EXEC_CALLS + 1))" | grep -qF "commit range $BASE..HEAD"'
check 'step 5: resume relabels on-branch' 'gh_calls | grep -qx "$ON_BRANCH_CALL"'
check 'step 5: resume clears the base ref' '! tree_git rev-parse -q --verify refs/mission-base/$ISSUE'
check 'step 5: resume records the new outcome' '[[ "$(tail -n 1 "$TASKS_COPY")" == "REVIEW: done 3 0" ]]'

setup inplace P
echo none >"$ROOT/rmode"
check 'step 5: no pre-review tag means no resume' '! resume_review $ISSUE >/dev/null 2>&1 && [[ "$(stub_count claude)" == 0 ]]'
tree_git tag m1/pre-review HEAD
check 'step 5: a tag without a landed mission commit means no resume' '! resume_review $ISSUE >/dev/null 2>&1 && [[ "$(stub_count claude)" == 0 && -z "$(gh_calls)" ]]'
TEST_BRIEF=''
check 'step 5: no brief means no resume' '! resume_review $ISSUE >/dev/null 2>&1'

setup inplace P
stub_script claude "$DONE" 'REVIEW: halted after a fix'
run_exec
TAG1="$(tree_git rev-parse refs/tags/m1/pre-review)"
stub_script claude 'REVIEW: done 1 0'
( resume_review "$ISSUE" ) >/dev/null 2>&1
check 'step 2: a resumed review keeps pre-review at the first landed sha' \
  '[[ "$(tree_git rev-parse refs/tags/m1/pre-review)" == "$TAG1" && "$TAG1" != "$(tree_git rev-parse HEAD)" ]]'

setup inplace P
stub_script claude "$DONE" 'REVIEW: halted not yet'
echo none >"$ROOT/rmode"
run_exec
CALLS="$(stub_count claude)"
OUT="$( ( REVIEW=off; resume_review "$ISSUE"; echo "rc=$?" ) 2>&1 )"
check 'REVIEW=off with a left-over pre-review tag: lands without a review session' \
  '[[ "$OUT" == *"rc=0"* && "$OUT" == *"review stage skipped"* && "$(stub_count claude)" == "$CALLS" ]] && gh_calls | grep -qx "$ON_BRANCH_CALL"'

# --- step 6: exit 5 and 78 inside the review session ---
setup inplace P
stub_script claude "$DONE" '@limit'
run_exec
check 'step 6: plan limit in the review exits 5' '[[ $RC == 5 ]] && ! gh_calls | grep -q "queue:on-branch"'

setup inplace P
prepare_tree "$BRIEF_PATH"
git -c commit.gpgsign=false commit -q --allow-empty -m 'feat: mission'
echo bogus >"$IQ_STUB_DIR/claude.keysource"
stub_script claude 'REVIEW: done 0 0'
( run_review "$ISSUE" "$BRIEF_PATH" "$BASE" ) >/dev/null 2>&1
RC=$?
check 'step 6: a keyed review session exits 78' '[[ $RC == 78 ]]'

# --- REVIEW=off ---
setup inplace P
REVIEW=off
run_exec
check 'off: mission lands without a review' '[[ $RC == 0 ]] && gh_calls | grep -qx "$ON_BRANCH_CALL"'
check 'off: only the exec session ran' '[[ "$(stub_count claude)" == 1 ]]'
check 'off: no pre-review tag' '! tree_git rev-parse -q --verify refs/tags/m1/pre-review >/dev/null'
check 'off: no review-tasks file' '[[ ! -e "$TASKS_COPY" ]]'

# --- D and E (worktree) ---
for shape in D E; do
  setup worktree "$shape"
  run_exec
  check "$shape review lands one commit" '[[ $RC == 0 && "$(tree_git rev-list --count $BASE..HEAD)" == 1 && -z "$(tree_git status --porcelain | grep -v "^?? node_modules\|^?? .tools")" ]]'
  check "$shape pre-review tag and report line" 'tree_git rev-parse -q --verify refs/tags/m1/pre-review >/dev/null && [[ "$(tail -n 1 "$TASKS_COPY")" == "REVIEW: done 2 1" ]]'
done

cd / || exit 2
fixture_cleanup
summary
