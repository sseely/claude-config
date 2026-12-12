#!/usr/bin/env bash
# Self-test of the shared test library (T2): fixtures, scripted stubs, fake date,
# runner exit codes, IQ_TEST_LIB loading, and the no-absolute-home-path rule.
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

# cfg <var> -- value of a config variable from the fixture's config.sh
cfg() { (# shellcheck disable=SC1091
  source "$REPO/.claude/issue-queue-custom/config.sh"; eval "printf '%s' \"\${$1-}\""); }
cfg_arr() { (# shellcheck disable=SC1091
  source "$REPO/.claude/issue-queue-custom/config.sh"; eval "printf '%s' \"\${$1[*]-}\""); }

# AC1: inplace
fixture_repo inplace
check "inplace: REPO is a clone of the bare origin" \
  '[[ "$(git -C "$REPO" remote get-url origin)" == "$ORIGIN" && "$(git -C "$ORIGIN" rev-parse --is-bare-repository)" == true ]]'
check "inplace: QUEUE is REPO, QUEUE_DIR empty" '[[ "$QUEUE" == "$REPO" && -z "$(cfg QUEUE_DIR)" ]]'
check "inplace: stubs first on PATH" '[[ "$(command -v gh)" == "$STUB_BIN/gh" ]]'
fixture_cleanup
# AC1: worktree
fixture_repo worktree
check "worktree: QUEUE_DIR is a sibling of REPO and equals QUEUE" \
  '[[ "$(cfg QUEUE_DIR)" == "$QUEUE" && "$(dirname "$QUEUE")" == "$(dirname "$REPO")" && "$QUEUE" != "$REPO" ]]'
fixture_cleanup

# AC2: shapes
fixture_repo inplace P
check "P: branch" '[[ "$(cfg WORK_BRANCH)" == feature/parity-queue ]]'
check "P: cutoff 2" '[[ "$(cfg CUTOFF_HOUR)" == 2 ]]'
check "P: untracked regex" '[[ "$(cfg EXEC_ALLOWED_UNTRACKED)" == "^\\.agent-notes/[^/]+\\.md\$" ]]'
check "P: no links/policy/settings" '[[ -z "$(cfg_arr WORKTREE_LINKS)" && -z "$(cfg_arr POLICY_FILES)" && -z "$(cfg SETTINGS_FILE)" ]]'
fixture_cleanup
fixture_repo worktree D
check "D: branch, cutoff 22" '[[ "$(cfg WORK_BRANCH)" == chore/issue-queue && "$(cfg CUTOFF_HOUR)" == 22 ]]'
check "D: links, 1 policy file, settings" \
  '[[ "$(cfg_arr WORKTREE_LINKS)" == node_modules && "$(cfg_arr POLICY_FILES)" == ".claude/queue-policy.md" && "$(cfg SETTINGS_FILE)" == .claude/queue-settings.json ]]'
check "D: untracked empty" '[[ -z "$(cfg EXEC_ALLOWED_UNTRACKED)" ]]'
fixture_cleanup
fixture_repo worktree E
check "E: branch, cutoff 2, exec timeout 24h" \
  '[[ "$(cfg WORK_BRANCH)" == chore/issue-queue && "$(cfg CUTOFF_HOUR)" == 2 && "$(cfg EXEC_TIMEOUT)" == 24h ]]'
check "E: links, 2 policy files" \
  '[[ "$(cfg_arr WORKTREE_LINKS)" == "node_modules .tools" && "$(cfg_arr POLICY_FILES)" == ".claude/queue-policy.md .claude/queue-rulings.md" ]]'
check "E: {mission} untracked pattern" '[[ "$(cfg EXEC_ALLOWED_UNTRACKED)" == "^\\.agent-notes/{mission}-planning\\.md\$" ]]'
fixture_cleanup

# AC3: scripted stubs
fixture_repo inplace
stub_script gh one two three
out=""; for _ in 1 2 3 4 5; do out+="$(gh issue list):"; done
check "gh: call k returns line k, last repeats" '[[ "$out" == "one:two:three:three:three:" ]]'
check "gh: calls logged" '[[ "$(stub_count gh)" == 5 && "$(stub_calls gh | head -1)" == "issue list" ]]'
stub_script npx first "@exit 3"
npx a >/dev/null; npx b >/dev/null; rc=$?
check "npx: @exit line sets exit code" '[[ "$rc" == 3 ]]'
stub_script npm ''
check "npm: empty script line prints nothing" '[[ -z "$(npm run build)" && "$(stub_count npm)" == 1 ]]'
stub_route gh '*number,title*' 'ROUTED'
check "gh route: matches without consuming the script" \
  '[[ "$(gh issue list --json number,title)" == ROUTED && "$(stub_count gh)" == 6 && "$(gh x)" == three ]]'
stub_script claude 'PLAN-MISSION: ready plans/x/README.md' 'MISSION: done'
r1="$(claude -p "prompt one" --output-format stream-json | jq -r 'select(.type=="result").result')"
r2="$(claude -p "prompt two" | jq -r 'select(.type=="result").result')"
check "claude: result text per call" \
  '[[ "$r1" == *"PLAN-MISSION: ready plans/x/README.md" && "$r2" == *"MISSION: done" ]]'
check "claude: argv logged, auth not counted" \
  '[[ "$(claude auth status)" == *claude.ai* && "$(stub_count claude)" == 2 ]]'
stub_script claude '@limit'
check "claude: @limit emits session-limit error and exit 1" \
  '[[ "$(claude -p x 2>&1; echo "rc=$?")" == *"hit your session limit"*"rc=1" ]]'
stub_script date 100 200
check "date +%s: scripted clock" '[[ "$(date +%s):$(date +%s):$(date +%s)" == 100:200:200 ]]'
fixture_cleanup

# AC4: fake date honours any CUTOFF_HOUR
fixture_repo inplace
check "date: -v2H and -v22H answer for their hour" \
  '[[ "$(date -v2H -v0M -v0S +%s)" == 1002 && "$(date -v22H -v0M -v0S +%s)" == 1022 ]]'
check "date: weekday is fixed unless scripted" \
  '[[ "$(date +%u)" == 3 && "$(IQ_STUB_WEEKDAY=6 date +%u)" == 6 ]]'
check "date: -v+2d answers the Monday constant only at 02:00" \
  '[[ "$(date -v+2d -v2H -v0M -v0S +%s)" == 3000 && "$(date -v+2d -v22H -v0M -v0S +%s)" == 0 ]]'
check "date: -v+1d answers next-day constant" '[[ "$(date -v+1d -v2H +%s)" == 2000 ]]'
fixture_cleanup

# AC5: no absolute home paths in the library
home_pat='/Use''rs/'
check "no absolute home path in lib or runner" \
  '! grep -rn -e "$home_pat" -e "/ho""me/" "$IQ_TEST_LIB" "$HERE/run.sh"'

# AC6: run.sh exit codes
T="$(mktemp -d)"
printf '#!/usr/bin/env bash\nexit 0\n' >"$T/test_ok.sh"
printf '#!/usr/bin/env bash\nexit 1\n' >"$T/test_bad.sh"
rout="$(bash "$HERE/run.sh" "$T" 2>&1)"; rrc=$?
check "run.sh: failure exits non-zero and names the test" '[[ "$rrc" != 0 && "$rout" == *test_bad.sh* ]]'
rm "$T/test_bad.sh"
bash "$HERE/run.sh" "$T" >/dev/null 2>&1; rrc=$?
check "run.sh: all pass exits 0" '[[ "$rrc" == 0 ]]'
rm -rf "$T"

# AC7: library loads from IQ_TEST_LIB
L="$(mktemp -d)"; cp "$IQ_TEST_LIB"/*.sh "$L/"
check "IQ_TEST_LIB: stubs.sh loads from the given path" \
  '[[ "$(IQ_TEST_LIB="$L" bash -c "source \"\$IQ_TEST_LIB/stubs.sh\"; declare -F stub_script")" == "stub_script" ]]'
rm -rf "$L"

# AC8: no suite with git fixtures runs when git would ignore the fixture's path
NOGIT="$(mktemp -d)/none"
gout="$(GIT_DIR="$NOGIT" bash -c "source '$IQ_TEST_LIB/fixture.sh'" 2>&1)"; grc=$?
check "fixture.sh refuses an inherited GIT_DIR" '[[ "$grc" == 2 && "$gout" == *"GIT_DIR is set"* ]]'
gout="$(GIT_DIR="$NOGIT" node "$HERE/report-entry.test.mjs" 2>&1)"; grc=$?
check "report-entry refuses an inherited GIT_DIR" '[[ "$grc" != 0 && "$gout" == *"GIT_DIR is set"* ]]'
rm -rf "$(dirname "$NOGIT")"

summary
