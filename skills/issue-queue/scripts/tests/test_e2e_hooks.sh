#!/usr/bin/env bash
# End-to-end tests for the whole driver (T10): after-queue matrix, status join, before-planning, mode hooks,
# EXTRA_EXIT_MEANINGS.
# Shared setup lives in e2e_helpers.sh.
# shellcheck disable=SC2016,SC2034,SC2329,SC1091 # check bodies are eval'd strings
# shellcheck source-path=SCRIPTDIR
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/e2e_helpers.sh" || { echo "cannot load e2e_helpers.sh" >&2; exit 2; }

# --- after-queue conditions matrix ---
# aq_case <name> <expected-rc> <fires 0|1> <args...>; claude/clock/hooks preset
aq_case() {
  local name="$1" rc="$2" fires="$3"
  shift 3
  run "$@"
  check "after-queue $name: exit $rc" '[[ $RC == '"$rc"' ]]'
  check "after-queue $name: fires $fires time(s)" '[[ "$(aq_count)" == '"$fires"' ]]'
}

setup inplace P; echo 0 >"$ROOT/ready_n"
hook after-queue 'echo fired >>"$ROOT/aq.log"; [[ -d "$IQ_LOG_DIR/driver.lock" ]] && echo locked >>"$ROOT/aq.state"; cp "$IQ_LOG_DIR/morning-report.md" "$ROOT/report.at-hook"'
clock 0
aq_case 'cutoff (lock and report)' 6 1 next --execute
check 'after-queue runs with the lock held' 'grep -qx locked "$ROOT/aq.state"'
check 'report says running after-queue checks first' 'grep -q "running after-queue checks" "$ROOT/report.at-hook"'

setup inplace P; aq_hook; echo 0 >"$ROOT/ready_n"
stub_script claude "$PDONE"; clock 1
aq_case 'planner done' 0 1 next --execute

setup inplace P; aq_hook; echo 0 >"$ROOT/ready_n"
hook pick-issue 'echo done'; clock 1
aq_case 'picker done' 0 1 next --execute
check 'picker done starts no session' '[[ "$(claude_calls)" == 0 ]]'

setup inplace P; aq_hook; echo 0 >"$ROOT/ready_n"
stub_script claude 'PLAN-MISSION: blocked needs a human'; clock 1
aq_case 'blocked (2)' 2 0 next --execute

setup inplace P; aq_hook; echo 0 >"$ROOT/ready_n"
stub_script claude 'no outcome'; clock 1
aq_case 'no outcome (3)' 3 0 next --execute

setup inplace P; aq_hook
stub_script claude "$READY" 'MISSION: halted x'; clock 2
aq_case 'halted (4)' 4 0 next --execute

setup inplace P; aq_hook; echo 0 >"$ROOT/ready_n"
stub_script claude '@limit'; clock 1
aq_case 'plan limit (5)' 5 0 next --execute

setup inplace P; aq_hook; echo 0 >"$ROOT/ready_n"
echo api >"$IQ_STUB_DIR/claude.auth"; clock 1
aq_case 'not on plan login (78)' 78 0 next --execute

setup inplace P; aq_hook; echo 0 >"$ROOT/ready_n"
hook pick-issue 'echo done'; clock 1
aq_case 'plan-only run' 0 0 next

setup inplace P; aq_hook; echo 0 >"$ROOT/ready_n"
stub_script claude "$PDONE"; clock 1
aq_case 'named source' 0 0 '#108' --execute

setup inplace P; aq_hook; echo 0 >"$ROOT/ready_n"
hook pick-issue 'echo hold waiting for CI'; clock 1
aq_case 'hold (11)' 11 0 next --execute

# --- status join and dirty-tree warning ---
setup inplace P; echo 0 >"$ROOT/ready_n"
hook after-queue 'echo "survey ok"; echo "gate pass"; echo ""'
stub_script claude "$PDONE"; clock 1
run next --execute
check 'after-queue lines are joined with "; " into the status' 'grep -q "finished cleanly, .*; survey ok; gate pass" "$R"'
check 'after-queue output is not logged line by line' '! grep -q "hook after-queue:" <<<"$OUT"'
check 'a clean tree adds no warning' '! grep -q "left the tree dirty" "$R"'

setup inplace P; echo 0 >"$ROOT/ready_n"
hook after-queue 'echo checked; echo x >stray-file'
stub_script claude "$PDONE"; clock 1
run next --execute
check 'dirty tree after after-queue: warning in the status' 'grep -q "checked; .*warning: after-queue left the tree dirty" "$R"'
check 'a dirty tree does not change the exit' '[[ $RC == 0 ]]'
check 'the dirty files are listed in the driver output' 'grep -q "^?? stray-file" <<<"$OUT"'

setup inplace P; echo 0 >"$ROOT/ready_n"
hook after-queue 'echo partial; exit 3'
stub_script claude "$PDONE"; clock 1
run next --execute
check 'after-queue failure never changes the driver exit' '[[ $RC == 0 ]] && grep -q "after-queue hook exited 3" <<<"$OUT"'

setup worktree D; echo 0 >"$ROOT/ready_n"
hook after-queue 'pwd -P >"$ROOT/aq.cwd"'
clock 0
run next --execute
check 'after-queue at cutoff runs in the queue tree even when it was never created' '[[ "$(cat "$ROOT/aq.cwd")" == "$(cd "$QUEUE" && pwd -P)" ]]'

# --- EXTRA_EXIT_MEANINGS ---
setup inplace P
echo 'EXTRA_EXIT_MEANINGS=("11:held by the project")' >>"$IQ_CUSTOM_DIR/config.sh"
hook pick-issue 'echo "hold waiting for CI"'; clock 1
run next
check 'hold exits 11' '[[ $RC == 11 ]]'
check 'EXTRA_EXIT_MEANINGS shown for exit 11' 'grep -q "held by the project" "$R" && grep -q "hold: waiting for CI" "$R"'

# --- before-planning ---
setup inplace P
hook before-planning 'echo before >>"$ROOT/bp.log"'
hook pick-issue 'echo "pick $IQ_PASS" >>"$ROOT/bp.log"; echo next'
echo 0 >"$ROOT/ready_n"
stub_script claude 'PLAN-MISSION: parked #120 needs a ruling' "$PDONE"; clock 2
run next --execute
check 'before-planning runs once, before the first pick-issue' '[[ "$(tr "\n" " " <"$ROOT/bp.log")" == "before pick 1 pick 2 " ]]'
check 'several planning passes ran' '[[ "$(claude_calls)" == 2 && $RC == 0 ]]'

setup inplace P
hook before-planning 'echo no >&2; exit 1'
clock 1
run next
check 'before-planning exit 1 becomes 2' '[[ $RC == 2 ]] && [[ "$(claude_calls)" == 0 ]]'

setup inplace P
hook before-planning 'exit 7'
clock 1
run next
check 'before-planning other exit passes through' '[[ $RC == 7 ]]'

setup inplace P
hook before-planning 'echo go; exit 0'
echo 0 >"$ROOT/ready_n"
stub_script claude "$PDONE"; clock 1
run next
check 'before-planning exit 0 continues; stdout in the driver log' '[[ $RC == 0 ]] && grep -q "hook before-planning: go" <<<"$OUT"'

setup worktree D
hook before-planning 'pwd -P >"$ROOT/bp.cwd"'
echo 0 >"$ROOT/ready_n"
stub_script claude "$PDONE"; clock 1
run next
check 'before-planning runs in the prepared queue tree' '[[ "$(cat "$ROOT/bp.cwd")" == "$(cd "$QUEUE" && pwd -P)" ]]'

setup inplace P
hook before-planning 'echo ran >>"$ROOT/bp.log"'
stub_script claude "$READY" "$DONE"; clock 2
run '#108'
check 'before-planning is not run for a named source' '[[ ! -f "$ROOT/bp.log" ]]'

# --- mode hooks ---
setup inplace P
hook mode-triage 'echo hi; [[ -d "$IQ_LOG_DIR/driver.lock" ]] && echo locked >"$ROOT/mode.state"; echo "$IQ_SOURCE" >"$ROOT/mode.src"; exit 7'
clock 1
run triage
check 'mode hook exit becomes the driver exit' '[[ $RC == 7 ]]'
check 'mode hook runs with the lock held' '[[ "$(cat "$ROOT/mode.state")" == locked ]]'
check 'mode hook gets IQ_SOURCE' '[[ "$(cat "$ROOT/mode.src")" == triage ]]'
check 'mode hook stdout is logged' 'grep -q "hook mode-triage: hi" <<<"$OUT"'
check 'mode run starts no planning session' '[[ "$(claude_calls)" == 0 ]]'
check 'mode run is reported' '[[ -s "$R" ]]'

setup inplace P
hook mode-triage 'exit 0'
clock 1
run triage
check 'mode hook exit 0 exits 0' '[[ $RC == 0 ]]'

setup inplace P
clock 1
run triage
check 'mode word with no hook exits 64' '[[ $RC == 64 ]] && grep -q "mode-triage" <<<"$OUT"'

setup inplace P
clock 1
run nonsense
check 'nonsense is a valid mode word: no hook exits 64' '[[ $RC == 64 ]]'

setup inplace P
hook mode-triage 'echo ran >"$ROOT/mode.ran"'
clock 0
run triage
check 'mode hook runs after the cutoff gate' '[[ $RC == 6 && ! -f "$ROOT/mode.ran" ]]'

setup inplace P
hook mode-triage 'echo ran >"$ROOT/mode.ran"'
echo api >"$IQ_STUB_DIR/claude.auth"; clock 1
run triage
check 'mode run needs the plan login' '[[ $RC == 78 && ! -f "$ROOT/mode.ran" ]]'

setup inplace P
hook mode-triage 'exit 5'
clock 1
run triage
check 'mode hook exit 5 passes through' '[[ $RC == 5 ]]'

setup worktree D
hook mode-triage 'pwd -P >"$ROOT/mode.cwd"'
clock 1
run triage
check 'mode hook runs in the queue tree' '[[ "$(cat "$ROOT/mode.cwd")" == "$(cd "$QUEUE" && pwd -P)" ]]'


# --- D4: 5/78 pass through from every hook, including after-queue ---
setup inplace P; echo 0 >"$ROOT/ready_n"
hook after-queue 'echo partial; exit 5'
stub_script claude "$PDONE"; clock 1
run next --execute
check 'after-queue exit 5 passes through (D4), with its stdout logged' '[[ $RC == 5 ]] && grep -q "hook after-queue exited 5" <<<"$OUT"'

setup inplace P
hook before-planning 'echo why >&2; exit 78'
clock 1
run next
check 'before-planning exit 78 passes through' '[[ $RC == 78 && "$(claude_calls)" == 0 ]]'

setup inplace P
hook mode-triage 'echo not logged in; exit 78'
clock 1
run triage
check 'mode hook exit 78 passes through, its stdout logged first' '[[ $RC == 78 ]] && grep -q "hook mode-triage: not logged in" <<<"$OUT"'

setup inplace P
mkdir "$IQ_CUSTOM_DIR/scripts/before-planning"
clock 1
run next
check 'a directory at a hook path is not an executable hook (exit 2)' '[[ $RC == 2 ]] && grep -q "hook before-planning is not executable" <<<"$OUT"'

setup inplace P
hook after-land 'true'; chmod -x "$IQ_CUSTOM_DIR/scripts/after-land"
touch "$ROOT/planned"; mkdir -p "$REPO/plans/m1"; echo brief >"$REPO/plans/m1/README.md"
stub_script claude "$DONE"; clock 1
run '#108' --execute
check 'a non-executable after-land blocks (exit 2) and names itself' '[[ $RC == 2 ]] && grep -q "hook after-land is not executable" <<<"$OUT"'

# --- exit meaning for hold without a project entry; IQ_PASS counts planning passes ---
setup inplace P
sed -i '' '/EXTRA_EXIT_MEANINGS/d' "$IQ_CUSTOM_DIR/config.sh"
hook pick-issue 'echo "hold waiting for CI"'; clock 1
run next
check 'hold without EXTRA_EXIT_MEANINGS still reads as a hold' '[[ $RC == 11 ]] && grep -q "the pick-issue hook said hold" "$R"'

setup inplace P
hook pick-issue 'echo "$IQ_PASS" >>"$ROOT/pass.log"; if [[ ! -f "$ROOT/picked" ]]; then touch "$ROOT/picked"; echo "#108"; else echo done; fi'
stub_script claude "$READY" "$DONE"; clock 3
run next --execute
check 'IQ_PASS counts planning passes only (an execution pass in between)' '[[ $RC == 0 && "$(tr "\n" " " <"$ROOT/pass.log")" == "1 2 " ]]'

summary
