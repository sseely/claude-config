#!/usr/bin/env bash
# Tests for lib/tree.sh (T6): ensure_worktree, prepare_tree, verify_landed and
# the dirty/untracked policy, against real git in fixture repos. Ported by name
# from the P smoke suite and the D/E realgit suites.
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
# shellcheck source=../lib/tree.sh
source "$HERE/../lib/tree.sh" || { echo "cannot load lib/tree.sh" >&2; exit 2; }

# Shared helpers normally come from env.sh; only fall back when undefined.
declare -F say >/dev/null || say() { printf '%s\n' "$*" >&2; }
EXIT_BLOCKED="${EXIT_BLOCKED:-2}"
halt_mission() { echo "HALT #$1: $2"; return 7; }

BRIEF=plans/m1/README.md
OTHER_BRIEF=plans/other/README.md

# setup <inplace|worktree> <P|D|E>: fixture + config loaded, links not ignored
setup() {
  fixture_repo "$1" "$2"
  unset QUEUE_DIR WORKTREE_LINKS EXEC_ALLOWED_UNTRACKED
  # shellcheck disable=SC1091
  source "$IQ_CUSTOM_DIR/config.sh"
  IQ_REPO_DIR="$REPO"
  # links must show up as untracked entries, as they do in the real projects
  printf '.claude/\n' >"$REPO/.git/info/exclude"
}

# prep [brief]: run prepare_tree in a subshell; sets RC and OUT
prep() { OUT="$( ( prepare_tree "$@" ) 2>&1 )"; RC=$?; }

head_of() { git -C "$1" rev-parse HEAD; }
branch_of() { git -C "$1" branch --show-current; }
origin_main() { git -C "$REPO" rev-parse origin/main; }
untracked() { mkdir -p "$(dirname "$QUEUE/$1")"; echo x >"$QUEUE/$1"; }
# advance origin/main by one commit from a scratch clone
advance_main() {
  git clone -q "$ORIGIN" "$ROOT/other" 2>/dev/null
  git -C "$ROOT/other" -c user.email=t@e -c user.name=t -c commit.gpgsign=false \
    commit -q --allow-empty -m 'chore: advance'
  git -C "$ROOT/other" push -q origin main
  rm -rf "${ROOT:?}/other"
}

# --- in place (P) ---
setup inplace P
prep
check 'branch created from main' '[[ $RC == 0 && "$(branch_of "$REPO")" == feature/parity-queue ]]'
check 'creates from origin/main' '[[ "$(head_of "$REPO")" == "$(origin_main)" ]]'
git -C "$REPO" -c user.email=t@e -c user.name=t commit -q --allow-empty -m 'feat: work'
work_head="$(head_of "$REPO")"
git -C "$REPO" switch -q main
advance_main
prep
check 'branch reused, main not merged' '[[ $RC == 0 && "$(branch_of "$REPO")" == feature/parity-queue && "$(head_of "$REPO")" == "$work_head" ]]'
check 'reuses without merging' '[[ -z "$(git -C "$REPO" log --merges --oneline)" && "$(git -C "$REPO" merge-base HEAD origin/main)" != "$(origin_main)" ]]'
check 'in place: ensure_worktree is a no-op' '[[ -z "$(git -C "$REPO" worktree list | sed 1d)" ]]'
fixture_cleanup

setup inplace P
echo changed >>"$REPO/file"
prep
check 'dirty refuses planning' '[[ $RC == 2 && "$OUT" == *"dirty"* && "$OUT" == *" M file"* ]]'
check 'dirty refusal leaves the branch alone' '[[ "$(branch_of "$REPO")" == main ]]'
fixture_cleanup

setup inplace P
untracked .plan-mission-progress.md
prep
check 'progress file may stay' '[[ $RC == 0 && "$(branch_of "$REPO")" == feature/parity-queue ]]'
fixture_cleanup

setup inplace P
untracked plans/x/README.md
prep
check 'stray brief refuses planning' '[[ $RC == 2 && "$OUT" == *"plans/x/README.md"* ]]'
prep plans/x/README.md
check 'its own brief reaches the session' '[[ $RC == 0 ]]'
prep plans/other/README.md
check 'another brief refuses execution' '[[ $RC == 2 && "$OUT" == *"plans/x/"* ]]'
fixture_cleanup

setup inplace P
untracked plans/m1/README.md; untracked plans/m1/tasks/t1.md; untracked .agent-notes/m1-planning.md
prep "$BRIEF"
check 'P pattern allows notes and the whole brief dir' '[[ $RC == 0 ]]'
untracked .agent-notes/notes.txt
prep "$BRIEF"
check 'P pattern allows only .md notes' '[[ $RC == 2 && "$OUT" == *"notes.txt"* ]]'
fixture_cleanup

# --- worktree (D) ---
setup worktree D
mkdir "$REPO/node_modules"
prep
check 'queue worktree created on the queue branch' '[[ $RC == 0 && "$(branch_of "$QUEUE")" == chore/issue-queue ]]'
check 'queue branch starts at origin/main' '[[ "$(head_of "$QUEUE")" == "$(origin_main)" ]]'
check 'main checkout stays on main' '[[ "$(branch_of "$REPO")" == main ]]'
check 'node_modules linked into the queue worktree' '[[ -L "$QUEUE/node_modules" && "$(readlink "$QUEUE/node_modules")" == "$REPO/node_modules" ]]'
check 'links never make the tree dirty' '[[ -z "$(tree_dirty_report)" ]]'
check 'the links are visible to git as untracked' '[[ -n "$(git -C "$QUEUE" status --porcelain)" ]]'
prep
check 'worktree created once' '[[ $RC == 0 && "$OUT" != *"created the queue worktree"* && "$(git -C "$REPO" worktree list | wc -l | tr -d " ")" == 2 ]]'
rm "$QUEUE/node_modules"
prep
check 'missing link is added to an existing worktree' '[[ $RC == 0 && -L "$QUEUE/node_modules" ]]'
fixture_cleanup

setup worktree D
prep
git -C "$QUEUE" switch -q --detach origin/main
git -C "$REPO" branch -q -D chore/issue-queue
advance_main
prep
check 'deleted queue branch restarts from origin/main' '[[ $RC == 0 && "$(branch_of "$QUEUE")" == chore/issue-queue && "$(head_of "$QUEUE")" == "$(origin_main)" ]]'
fixture_cleanup

setup worktree D
git -C "$REPO" branch chore/issue-queue
prep
check 'existing branch is checked out in a new worktree' '[[ $RC == 0 && "$(branch_of "$QUEUE")" == chore/issue-queue ]]'
fixture_cleanup

setup worktree D
echo dirty >>"$REPO/file"
prep
echo dirty >>"$QUEUE/file"
before="$(stub_count claude)"
prep
check 'dirty queue worktree blocks' '[[ $RC == 2 && "$OUT" == *"queue worktree is dirty"* ]]'
check 'no session started' '[[ "$(stub_count claude)" == "$before" && "$(stub_count claude)" == 0 ]]'
check 'main checkout still on main and still dirty' '[[ "$(branch_of "$REPO")" == main && -n "$(git -C "$REPO" status --porcelain)" ]]'
fixture_cleanup

# --- worktree (E): links, {mission} pattern ---
setup worktree E
mkdir "$REPO/node_modules" "$REPO/.tools"
prep
check 'node_modules and .tools linked into the queue worktree' '[[ -L "$QUEUE/node_modules" && -L "$QUEUE/.tools" ]]'
check 'E: links do not count as dirty' '[[ -z "$(tree_dirty_report)" ]]'
untracked plans/m1/README.md; untracked .agent-notes/m1-planning.md
prep "$BRIEF"
check 'E: only the mission own planning note is allowed' '[[ $RC == 0 ]]'
rm "$QUEUE/.agent-notes/m1-planning.md"; untracked .agent-notes/m2-planning.md
prep "$BRIEF"
check 'E: another mission note refuses execution' '[[ $RC == 2 && "$OUT" == *"m2-planning.md"* ]]'
fixture_cleanup

setup worktree E
mkdir "$REPO/node_modules"
prep
check 'link source missing in the repo is skipped' '[[ ! -e "$QUEUE/.tools" && ! -L "$QUEUE/.tools" ]]'
fixture_cleanup

# --- fail closed: a broken pattern or git is never a clean tree; fetch only warns ---
setup worktree E
mkdir "$REPO/node_modules" "$REPO/.tools"
prep
untracked xtools
check 'a look-alike of a link name (.tools vs xtools) is dirty' '[[ "$(tree_dirty_report)" == "?? xtools" ]]'
rm "$QUEUE/xtools"
untracked plans/mX1/README.md
check 'a regex-special mission name is escaped (m.1 does not allow mX1)' '[[ "$(tree_dirty_report plans/m.1/README.md)" == "?? plans/mX1/README.md" ]]'
rm -r "$QUEUE/plans"
EXEC_ALLOWED_UNTRACKED='(unclosed'
untracked plans/m1/README.md
prep "$BRIEF"
check 'an invalid allow pattern blocks instead of reading clean' '[[ $RC == 2 && "$OUT" == *"could not check whether"* ]]'
fixture_cleanup
setup inplace P
git -C "$REPO" remote set-url origin "$ROOT/no-such-remote.git"
git -C "$REPO" update-ref refs/remotes/origin/main "$(git -C "$REPO" rev-parse HEAD)"
prep
check 'a failed fetch warns and carries on with the refs already there' '[[ $RC == 0 && "$OUT" == *"git fetch origin failed or timed out"* && "$(branch_of "$REPO")" == feature/parity-queue ]]'
fixture_cleanup

# --- allowed_untracked ---
setup worktree E
check 'allowed_untracked is empty without a brief' '[[ -z "$(allowed_untracked "")" ]]'
check 'allowed_untracked substitutes {mission}' '[[ "$(allowed_untracked plans/m1/README.md)" == *"agent-notes/m1-planning"* && "$(allowed_untracked plans/m1/README.md)" != *"{mission}"* ]]'
fixture_cleanup
setup worktree D
check 'allowed_untracked: brief dir only when config is empty' '[[ "$(allowed_untracked plans/m1/README.md)" == "^\?\? (plans/m1/)" ]]'
fixture_cleanup

# --- verify_landed ---
setup worktree D
mkdir "$REPO/node_modules"
prep
base="$(head_of "$QUEUE")"
git -C "$QUEUE" -c user.email=t@e -c user.name=t commit -q --allow-empty -m 'feat: m1'
vl() { OUT="$( cd "$QUEUE" && verify_landed 5 "$1" )"; RC=$?; }
vl "$base"
check 'one commit, right branch, links tolerated' '[[ $RC == 0 && -z "$OUT" ]]'
git -C "$QUEUE" -c user.email=t@e -c user.name=t commit -q --allow-empty -m 'feat: m2'
git -C "$QUEUE" -c user.email=t@e -c user.name=t commit -q --allow-empty -m 'feat: m3'
vl "$base"
check 'three commits is not done' '[[ $RC == 7 && "$OUT" == "HALT #5:"*"3 commits on $base"* ]]'
git -C "$QUEUE" reset -q --hard "$base"
git -C "$QUEUE" -c user.email=t@e -c user.name=t commit -q --allow-empty -m 'feat: m1'
git -C "$QUEUE" switch -q -c other
vl "$base"
check 'wrong branch is not done' '[[ $RC == 7 && "$OUT" == *"left branch '"'"'other'"'"'"* ]]'
git -C "$QUEUE" switch -q chore/issue-queue
echo stray >"$QUEUE/stray.txt"
vl "$base"
check 'untracked stray file is not done' '[[ $RC == 7 && "$OUT" == *"stray.txt"* ]]'
fixture_cleanup

summary
