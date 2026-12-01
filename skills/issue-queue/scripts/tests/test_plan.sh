#!/usr/bin/env bash
# Tests for lib/hooks.sh and lib/plan.sh (T8): hook dispatch, pick-issue
# protocol, plan_once, outcome handling, parking. Ported by name from the P
# smoke suite and the D/E realgit suites; the planning pass is exercised through
# a mini loop (a stand-in for T10's run_loop) run under timeout. Claude and gh
# are the T2 stubs; hooks are fake scripts.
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
LOOP_TIMEOUT=60
READY='PLAN-MISSION: ready plans/x/README.md'
BRANCH_P=feature/parity-queue

# Both stand-in scripts share one prelude: the real lib wiring, as the entry
# script does it, minus snapshot/lock/loop.
write_scripts() {
  cat >"$ROOT/prelude.sh" <<PRE
set -euo pipefail
SCRIPTS="$SCRIPTS"
source "\$SCRIPTS/lib/env.sh"
source "\$SCRIPTS/lib/session.sh"
source "\$SCRIPTS/lib/hooks.sh"
export MISSION_LABEL_WAIT_INTERVAL=0 MISSION_LABEL_WAIT_TIMEOUT=2
source "\$SCRIPTS/lib/labels.sh"
source "\$SCRIPTS/lib/plan.sh"
export MISSION_REPO_DIR="$REPO" MISSION_LOG_DIR="$ROOT/logs"
IQ_DRIVER_DIR="\$SCRIPTS"
env_resolve_repo
env_load_config
env_export
mkdir -p "\$LOG_DIR" "\$IQ_QUEUE_DIR"
PRE
  cat >"$ROOT/drive.sh" <<'DRV'
source "$(dirname "${BASH_SOURCE[0]}")/prelude.sh"
parse_usage "$@"
trap 'echo "NOTE=$FINISH_NOTE"' EXIT
pass=0
while :; do
  pass=$((pass + 1))
  ((pass <= 5)) || { echo LOOP-RUNAWAY; exit 99; }
  planned="$(planned_issue)"
  if [[ -n "$planned" ]]; then
    ((IQ_EXECUTE == 1)) || { say "waiting: #$planned has a brief"; exit "$EXIT_WAITING"; }
    echo "EXEC planned=$planned" >>"$EXECLOG"
    exit 0
  fi
  pick_issue "$pass"
  if [[ "$PICKED" == done ]]; then say "queue done"; exit 0; fi
  plan_once "$PICKED"
  handle_outcome "$PLAN_OUTCOME"
  case "$PLAN_RESULT" in
    done) exit 0 ;;
    execute)
      echo "EXEC issue=$PLAN_ISSUE brief=$PLAN_BRIEF" >>"$EXECLOG"
      [[ "$IQ_SOURCE" == next ]] || exit 0
      ;;
    parked) : ;;
  esac
done
DRV
  cat >"$ROOT/callhook.sh" <<'CALL'
source "$(dirname "${BASH_SOURCE[0]}")/prelude.sh"
parse_usage next
rc=0
run_hook "$@" || rc=$?
echo "RC=$rc RAN=$HOOK_RAN OUT=$HOOK_OUT"
CALL
}

# setup <inplace|worktree> <shape>
setup() {
  fixture_repo "$1" "$2"
  EXECLOG="$ROOT/exec.log"; export EXECLOG
  : >"$EXECLOG"
  write_scripts
  stub_script claude "$READY"
  gate_routes
}
GATE_LOGIN=queue-bot
GATE_EDIT_TIME=2026-11-30T11:00:00Z
GATE_EARLY_EDIT_TIME=2026-11-30T09:00:00Z
# gate_routes [json]: the gh login and the gate's GraphQL answer (default:
# queue:ready applied by GATE_LOGIN, body never edited). Routed calls never
# consume the gh script.
gate_routes() {
  stub_route gh 'api user*' "$GATE_LOGIN"
  stub_route gh 'api graphql*' "${1:-$(fixture_gate_json "$GATE_LOGIN")}"
}
# gh calls other than the gate's (gh api user / gh api graphql)
gh_queue_calls() { stub_calls gh | grep -v '^api '; }
# hook <name> <body...>: write an executable fake hook
hook() {
  local name="$1"; shift
  printf '#!/usr/bin/env bash\n%s\n' "$*" >"$IQ_CUSTOM_DIR/scripts/$name"
  chmod +x "$IQ_CUSTOM_DIR/scripts/$name"
}
# go <args>: the mini loop under timeout; sets RC and OUT
go() { OUT="$(timeout "$LOOP_TIMEOUT" "$BASH" "$ROOT/drive.sh" "$@" 2>&1)"; RC=$?; }
callhook() { OUT="$(timeout "$LOOP_TIMEOUT" "$BASH" "$ROOT/callhook.sh" "$@" 2>&1)"; RC=$?; }
claude_calls() { stub_count claude; }
claude_argv() { stub_calls claude | head -n 1; }
phys() { (cd "$1" && pwd -P); }

# --- planning only (P smoke) ---
setup inplace P
go '#108'
check 'plan one issue' '[[ $RC == 0 && "$(claude_calls)" == 1 ]]'
check 'planner gets the branch' '[[ "$(claude_argv)" == *"--unattended #108 --branch $BRANCH_P"* ]]'
check 'plan prompt stays short' '[[ "$(claude_argv)" != *needs-ruling* ]]'
check 'plan exits 0 and logs the outcome' '[[ "$OUT" == *"outcome: ready plans/x/README.md"* ]]'
stub_reset claude; stub_script claude "$READY"
go next
check 'absent pick-issue hook: planner picks' '[[ $RC == 0 && "$(claude_argv)" == *"--unattended next --branch"* ]]'
stub_reset claude; stub_script claude "$READY"
hook pick-issue 'echo "#108"'
go next
check 'plan next' '[[ $RC == 0 && "$(claude_calls)" == 1 ]]'
check 'next plans the picked issue' '[[ "$(claude_argv)" == *"--unattended #108 --branch"* ]]'

stub_reset claude; stub_script claude "$READY"
hook pick-issue 'echo done'
go next
check 'queue done' '[[ $RC == 0 && "$(claude_calls)" == 0 && "$OUT" == *"queue done"* ]]'

hook pick-issue 'echo "hold cluster #120 with #121, #122 via A.java"'
go next
check 'cluster stops before planning' '[[ $RC == 11 && "$(claude_calls)" == 0 ]]'
check 'hold text reaches the output and the report note' '[[ "$OUT" == *"cluster #120 with #121"* && "$OUT" == *"NOTE=hold: cluster #120"* ]]'
hook pick-issue 'echo FAIL >&2; exit 1'
go next
check 'failed cluster check blocks' '[[ $RC == 2 && "$(claude_calls)" == 0 && "$OUT" == *"pick-issue exited 1"* ]]'
hook pick-issue 'echo weird'
go next
check 'unexpected pick blocks' '[[ $RC == 2 && "$OUT" == *"pick-issue said '"'weird'"'"* ]]'
hook pick-issue 'echo next; echo stray'
go next
check 'stray extra output blocks, quoted' '[[ $RC == 2 && "$OUT" == *"next | stray"* ]]'
hook pick-issue ':'
go next
check 'empty pick output blocks' '[[ $RC == 2 && "$(claude_calls)" == 0 ]]'

hook pick-issue 'echo "hold x"; echo ran >>"$IQ_LOG_DIR/pick.calls"'
stub_reset claude; stub_script claude "$READY"
go '#108'
check 'named issue skips the check' '[[ $RC == 0 && "$(claude_calls)" == 1 ]]'
check 'named issue never runs the check' '[[ ! -s "$ROOT/logs/pick.calls" ]]'

# --- outcomes ---
rm "$IQ_CUSTOM_DIR/scripts/pick-issue"
stub_reset claude; stub_script claude 'PLAN-MISSION: blocked needs a ruling'
go '#108'
check 'blocked' '[[ $RC == 2 && "$(claude_calls)" == 1 && "$OUT" == *"needs a ruling"* ]]'
stub_reset claude; stub_script claude ''
go '#108'
check 'no outcome' '[[ $RC == 3 && "$(claude_calls)" == 1 ]]'
stub_reset claude; stub_script claude '@exit 1'
go '#108'
check 'planner crash' '[[ $RC == 3 && "$(claude_calls)" == 1 && "$OUT" == *"planner exited 1"* ]]'
stub_reset claude; stub_script claude '@limit'
go '#108'
check 'plan limit' '[[ $RC == 5 && "$(claude_calls)" == 1 ]]'
stub_reset claude; stub_script claude 'PLAN-MISSION: waiting #108'
go '#108'
check 'waiting exits 10' '[[ $RC == 10 ]]'
stub_reset claude gh; stub_script claude "$READY"; stub_script gh 108; gate_routes
go next
check 'planned brief, no execute' '[[ $RC == 10 && "$(claude_calls)" == 0 ]]'
go Bad_Source
check 'bad source' '[[ $RC == 64 ]]'
go next --nope
check 'bad flag' '[[ $RC == 64 ]]'

# --- parking ---
stub_reset claude gh; stub_script claude 'PLAN-MISSION: parked #120 needs a ruling'; gate_routes
hook pick-issue 'n=$(cat "$IQ_LOG_DIR/pick.n" 2>/dev/null || echo 0); echo $((n+1)) >"$IQ_LOG_DIR/pick.n"; echo "$IQ_PASS" >>"$IQ_LOG_DIR/pick.pass"; if [[ $n == 0 ]]; then echo "#120"; else echo done; fi'
go next
check 'parked issue, queue moves on' '[[ $RC == 0 && "$(claude_calls)" == 1 ]]'
check 'parked issue relabelled' 'stub_calls gh | grep -qx "issue edit 120 --remove-label queue:ready --add-label needs-ruling"'
check 'pick-issue sees a 1-based pass number' '[[ "$(tr "\n" " " <"$ROOT/logs/pick.pass")" == "1 2 " ]]'
rm "$IQ_CUSTOM_DIR/scripts/pick-issue"
stub_reset claude gh; stub_script claude 'PLAN-MISSION: parked #108 needs a ruling'; gate_routes
go '#108'
check 'parking the named issue stops' '[[ $RC == 2 && "$(claude_calls)" == 1 ]]'
check 'parking the named issue exits 2 and relabels' 'stub_calls gh | grep -q "issue edit 108 --remove-label queue:ready --add-label needs-ruling"'

# --- D10: brief path from the ready line, no planned re-query ---
stub_reset claude gh; stub_script claude "$READY"; stub_script gh ''; gate_routes
go '#108' --execute
check 'ready line gives the brief' '[[ $RC == 0 && "$(cat "$EXECLOG")" == "EXEC issue=108 brief=plans/x/README.md" ]]'
check 'lagging planned list is not re-queried' '[[ "$(gh_queue_calls | grep -c .)" == 1 ]]'
: >"$EXECLOG"; stub_reset claude gh; stub_script claude "$READY"; stub_script gh ''; gate_routes
hook pick-issue 'n=$(cat "$IQ_LOG_DIR/pick2.n" 2>/dev/null || echo 0); echo $((n+1)) >"$IQ_LOG_DIR/pick2.n"; if [[ $n == 0 ]]; then echo "#108"; else echo done; fi'
stub_script gh '' 108 108 ''
go next --execute
check 'picked #N + ready: waits until queue:planned lists #N, then runs it' '[[ $RC == 0 && "$(head -n 1 "$EXECLOG")" == "EXEC issue=108 brief=plans/x/README.md" && "$(gh_queue_calls | head -n 2 | grep -c "issue list --label queue:planned")" == 2 ]]'
: >"$EXECLOG"; rm -f "$ROOT/logs/pick2.n"; stub_reset claude gh; stub_script claude "$READY"; stub_script gh '' 107; gate_routes
go next --execute
check 'picked #N + ready: a listing that never shows #N blocks (label lag)' '[[ $RC == 2 && "$OUT" == *"did not list #108 within 2s (label lag)"* && "$(gh_queue_calls | grep -c .)" == 4 && ! -s "$EXECLOG" ]]'
rm "$IQ_CUSTOM_DIR/scripts/pick-issue"
: >"$EXECLOG"; stub_reset claude gh; stub_script claude "$READY" 'PLAN-MISSION: done'; stub_script gh '' 108 ''; gate_routes
go next --execute
check 'planner pick: planned listed once to name the issue' '[[ "$(head -n 1 "$EXECLOG")" == "EXEC issue=108 brief=plans/x/README.md" ]]'
stub_reset claude gh; stub_script claude "$READY"; stub_script gh ''; gate_routes
go next --execute
check 'planner pick with an empty listing blocks' '[[ $RC == 2 && "$OUT" == *"no planned issue found"* && "$OUT" == *"(label lag)"* ]]'
stub_reset claude gh; stub_script claude 'PLAN-MISSION: ready somewhere/else.md'; gate_routes
go '#108' --execute
check 'ready without a plans/ path is no outcome' '[[ $RC == 3 ]]'
: >"$EXECLOG"; stub_reset claude gh; stub_script claude 'PLAN-MISSION: ready plans/../README.md'; gate_routes
go '#108' --execute
check 'a ready path whose brief dir is .. is no outcome' '[[ $RC == 3 && ! -s "$EXECLOG" ]]'

# --- planner text is never trusted as an argument ---
stub_reset claude gh; stub_script claude 'PLAN-MISSION: parked --repo evil/x needs a ruling'; gate_routes
go next
check 'a parked line without #N is no outcome and relabels nothing' '[[ $RC == 3 && "$(stub_count gh)" -le 1 ]] && ! stub_calls gh | grep -q "issue edit"'
stub_reset claude gh; stub_script claude 'PLAN-MISSION: parked #120 needs a ruling'; stub_script gh '' '@exit 1'; gate_routes
go next
check 'a failed park relabel blocks and says to relabel by hand' '[[ $RC == 2 && "$OUT" == *"relabel it by hand"* ]]'
stub_reset claude gh; stub_script claude 'PLAN-MISSION: frobnicate #3'; gate_routes
go '#108'
check 'an unrecognised outcome is named' '[[ $RC == 3 && "$OUT" == *"unrecognised planner outcome: frobnicate #3"* ]]'
stub_reset claude gh; stub_script gh 'not-a-number'; gate_routes
go '#108'
check 'a non-numeric planned answer fails before any session' '[[ $RC != 0 && "$(claude_calls)" == 0 ]]'

# --- driver gate (D6, T14): newest queue:ready by the gh account, no later
# body edit by anyone else; every other state refuses and parks ---
GATE_EDITED='queue: body edited after queue:ready'
GATE_NOT_BY="queue: queue:ready not applied by $GATE_LOGIN"
GATE_PARK_READY='issue edit 108 --remove-label queue:ready --add-label needs-ruling'
gate_case() { stub_reset claude gh; stub_script claude "$READY"; gate_routes "$1"; }
gate_case "$(fixture_gate_json "$GATE_LOGIN")"
go '#108'
check 'gate (a): labelled by the gh account, never edited: planning proceeds' '[[ $RC == 0 && "$(claude_calls)" == 1 ]] && ! stub_calls gh | grep -q "issue edit"'
check 'gate (a): the label events and last edit come from gh api graphql' 'stub_calls gh | grep -q "^api graphql .*number=108 .*lastEditedAt editor{login}.*LabeledEvent"'
gate_case "$(fixture_gate_json "$GATE_LOGIN" "$GATE_EARLY_EDIT_TIME" mallory)"
go '#108'
check 'gate (a): an edit before the label by another login: planning proceeds' '[[ $RC == 0 && "$(claude_calls)" == 1 ]]'
gate_case "$(fixture_gate_json "$GATE_LOGIN" "$GATE_EDIT_TIME" mallory)"
go '#108'
check 'gate (b): edited after the label by another login: no planner session, exit 2' '[[ $RC == 2 && "$(claude_calls)" == 0 ]]'
check 'gate (b): parked to needs-ruling' 'stub_calls gh | grep -qx "$GATE_PARK_READY"'
check 'gate (b): the comment starts with the contract text' 'stub_calls gh | grep -q "^issue comment 108 --body $GATE_EDITED"'
check 'gate (b): one refusal line names the issue and the reason, also in the note' '[[ "$OUT" == *"refused #108: $GATE_EDITED"* && "$OUT" == *"NOTE=refused #108: $GATE_EDITED"* ]]'
gate_case "$(fixture_gate_json "$GATE_LOGIN" "$GATE_EDIT_TIME" "$GATE_LOGIN")"
go '#108'
check 'gate (b2): edited after the label by the gh account itself: planning proceeds' '[[ $RC == 0 && "$(claude_calls)" == 1 ]] && ! stub_calls gh | grep -q "issue edit"'
gate_case "$(fixture_gate_json mallory)"
go '#108'
check 'gate (c): label applied by another login: refused, parked, contract comment' '[[ $RC == 2 && "$(claude_calls)" == 0 ]] && stub_calls gh | grep -qx "$GATE_PARK_READY" && stub_calls gh | grep -q "^issue comment 108 --body $GATE_NOT_BY"'
gate_case '{"data":{"repository":{"issue":{"lastEditedAt":null,"editor":null,"timelineItems":{"nodes":[]}}}}}'
go '#108'
check 'gate (c): no queue:ready label event at all: refused' '[[ $RC == 2 && "$(claude_calls)" == 0 ]] && stub_calls gh | grep -q "^issue comment 108 --body $GATE_NOT_BY"'
stub_reset claude gh; stub_script claude "$READY"; stub_route gh 'api user*' "$GATE_LOGIN"; stub_script gh '' '@exit 1' ''
go '#108'
check 'gate (d): gh api graphql failing refuses (fail closed): no planner session' '[[ $RC == 2 && "$(claude_calls)" == 0 ]]'
check 'gate (d): the gh failure has its own log line' '[[ "$OUT" == *"refused #108: could not verify the gate: gh api graphql failed or timed out"* ]]'
check 'gate (d): parked with the contract comment' 'stub_calls gh | grep -qx "$GATE_PARK_READY" && stub_calls gh | grep -q "^issue comment 108 --body $GATE_NOT_BY"'
gate_case "$(fixture_gate_json "$GATE_LOGIN" 2026-11-30T11:00:00.5Z mallory)"
go '#108'
check 'gate (d): an unparseable timestamp refuses with its own log line' '[[ $RC == 2 && "$(claude_calls)" == 0 && "$OUT" == *"refused #108: could not verify the gate: unreadable answer"* ]]'
: >"$EXECLOG"; stub_reset claude gh; stub_script claude "$READY" 'PLAN-MISSION: done'; stub_script gh '' 108 ''
gate_routes "$(fixture_gate_json "$GATE_LOGIN" "$GATE_EDIT_TIME" mallory)"
go next --execute
check 'gate (e): source next: the planned issue fails the check and never executes' '[[ $RC == 0 && ! -s "$EXECLOG" && "$(claude_calls)" == 2 ]]'
check 'gate (e): parked queue:planned -> needs-ruling with the contract comment' 'stub_calls gh | grep -qx "issue edit 108 --remove-label queue:planned --add-label needs-ruling" && stub_calls gh | grep -q "^issue comment 108 --body $GATE_EDITED"'
check 'gate (e): the run moves on as for a parked issue' '[[ "$OUT" == *"refused #108: $GATE_EDITED"* && "$OUT" == *"outcome: done"* ]]'

# --- brief_of: the planner's own comments only; gh failure is distinct ---
cat >"$ROOT/brief.sh" <<'B'
source "$(dirname "${BASH_SOURCE[0]}")/prelude.sh"
rc=0; out="$(brief_of 108)" || rc=$?; echo "RC=$rc OUT=$out"
B
stub_reset gh; stub_route gh 'api user*' 'queue-bot'
stub_route gh 'issue view*' 'see plans/old/README.md\nready plans/new-one/README.md'
check 'brief_of: the last brief path, from comments filtered to the gh account' '
  out="$(bash "$ROOT/brief.sh" 2>&1)"; [[ "$out" == "RC=0 OUT=plans/new-one/README.md" ]] &&
  stub_calls gh | grep -q "select(.author.login == \"queue-bot\")"'
stub_reset gh; stub_route gh 'api user*' 'queue-bot'; stub_script gh 'no path here'
check 'brief_of: no path named returns 1' '[[ "$(bash "$ROOT/brief.sh" 2>&1)" == "RC=1 OUT=" ]]'
stub_reset gh; stub_script gh '@exit 1'
check 'brief_of: gh failing returns 2' '[[ "$(bash "$ROOT/brief.sh" 2>&1)" == "RC=2 OUT=" ]]'
fixture_cleanup

# --- worktree shape: hooks and planner run in the queue dir ---
setup worktree D
hook pick-issue 'echo next'
go next
check 'worktree: plan exits 0' '[[ $RC == 0 && "$(claude_argv)" == *"--branch chore/issue-queue"* ]]'
fixture_cleanup

# --- hook dispatch ---
setup inplace P
callhook after-land 1 2
check 'absent hook returns 0, nothing ran' '[[ $RC == 0 && "$OUT" == "RC=0 RAN=0 OUT=" ]]'
hook after-land 'echo "args: $*"; echo "cwd: $(pwd -P)"; env | sort >"$IQ_LOG_DIR/hook.env"; exit 3'
callhook after-land 108 abc1234
check 'run_hook returns the hook exit code' '[[ $RC == 0 && "$OUT" == *"RC=3 RAN=1"* ]]'
check 'hook receives its args' '[[ "$OUT" == *"args: 108 abc1234"* ]]'
check 'hook stdout is logged' '[[ "$OUT" == *"hook after-land: args: 108 abc1234"* ]]'
check 'hook cwd is the queue dir' '[[ "$OUT" == *"cwd: $(phys "$QUEUE")"* ]]'
for v in IQ_REPO_DIR IQ_QUEUE_DIR IQ_CUSTOM_DIR IQ_WORK_BRANCH IQ_LOG_DIR IQ_DRIVER_DIR IQ_SOURCE IQ_EXECUTE GH_TIMEOUT; do
  check "hooks get $v" "grep -q '^$v=.' \"\$ROOT/logs/hook.env\""
done
check 'hook env values match the contract' 'grep -qx "IQ_REPO_DIR=$REPO" "$ROOT/logs/hook.env" && grep -qx "IQ_WORK_BRANCH=$BRANCH_P" "$ROOT/logs/hook.env" && grep -qx "IQ_SOURCE=next" "$ROOT/logs/hook.env" && grep -qx "IQ_EXECUTE=0" "$ROOT/logs/hook.env"'
hook pick-issue 'env | sort >"$IQ_LOG_DIR/pick.env"; echo next'
go next
check 'pick-issue gets IQ_PASS' 'grep -qx "IQ_PASS=1" "$ROOT/logs/pick.env"'
hook after-land 'exit 5'
callhook after-land
check 'hook exit 5 passes through' '[[ $RC == 5 ]]'
hook after-land 'exit 78'
callhook after-land
check 'hook exit 78 passes through' '[[ $RC == 78 ]]'
stub_reset claude
hook pick-issue 'exit 5'
go next
check 'pick-issue exit 5 passes through the loop' '[[ $RC == 5 && "$(claude_calls)" == 0 ]]'
hook pick-issue 'exit 78'
go next
check 'pick-issue exit 78 passes through the loop' '[[ $RC == 78 ]]'
hook pick-issue 'echo next'
chmod -x "$IQ_CUSTOM_DIR/scripts/pick-issue"
go next
check 'non-executable hook exits 2' '[[ $RC == 2 && "$OUT" == *"hook pick-issue is not executable"* && "$(claude_calls)" == 0 ]]'
fixture_cleanup
summary
