#!/usr/bin/env bash
# Tests for lib/labels.sh: the label-lag poll (D10, user decision 2026-11-30).
# A local fake gh serves one listing file per call (the last one repeats), so a
# listing can hold several issues; `sleep` is a function that records its args.
# shellcheck source-path=SCRIPTDIR
# shellcheck disable=SC2016,SC2034,SC2329
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS="$(dirname "$HERE")"
IQ_TEST_LIB="${IQ_TEST_LIB:-$HERE/lib}"
# shellcheck source=lib/assert.sh
source "$IQ_TEST_LIB/assert.sh" || { echo "cannot load $IQ_TEST_LIB/assert.sh" >&2; exit 2; }

ROOT="$(mktemp -d)"
trap 'rm -rf "${ROOT:?}"' EXIT
mkdir -p "$ROOT/bin"
cat >"$ROOT/bin/gh" <<'EOF'
#!/usr/bin/env bash
d="$(dirname "$0")/.."
n=$(($(cat "$d/count" 2>/dev/null || echo 0) + 1))
echo "$n" >"$d/count"
echo "$*" >>"$d/calls"
last=$(find "$d" -maxdepth 1 -name 'listing.*' | wc -l | tr -d ' ')
((n <= last)) || n=$last
f="$d/listing.$n"
[[ "$(head -n 1 "$f")" == @fail ]] && exit 1
cat "$f"
EOF
chmod +x "$ROOT/bin/gh"
PATH="$ROOT/bin:$PATH"
GH_TIMEOUT=30s
say() { echo "$*"; }

# listings <listing>...: one argument per gh call; "\n" separates issues
listings() {
  rm -f "${ROOT:?}"/listing.* "$ROOT/count" "$ROOT/calls"
  local i=0 l
  for l in "$@"; do i=$((i + 1)); printf '%b' "$l" >"$ROOT/listing.$i"; done
  SLEPT=()
}
gh_count() { cat "$ROOT/count" 2>/dev/null || echo 0; }
sleep() { SLEPT+=("$1"); }

check 'defaults: every 5s for at most 120s' \
  '( unset LABEL_WAIT_INTERVAL LABEL_WAIT_TIMEOUT MISSION_LABEL_WAIT_INTERVAL MISSION_LABEL_WAIT_TIMEOUT; source "$SCRIPTS/lib/labels.sh"; [[ $LABEL_WAIT_INTERVAL == 5 && $LABEL_WAIT_TIMEOUT == 120 ]] )'
check 'env overrides the poll interval and timeout' \
  '( unset LABEL_WAIT_INTERVAL LABEL_WAIT_TIMEOUT; MISSION_LABEL_WAIT_INTERVAL=1 MISSION_LABEL_WAIT_TIMEOUT=7; source "$SCRIPTS/lib/labels.sh"; [[ $LABEL_WAIT_INTERVAL == 1 && $LABEL_WAIT_TIMEOUT == 7 ]] )'

unset MISSION_LABEL_WAIT_INTERVAL MISSION_LABEL_WAIT_TIMEOUT
LABEL_WAIT_INTERVAL=5 LABEL_WAIT_TIMEOUT=120
# shellcheck source=../lib/labels.sh
source "$SCRIPTS/lib/labels.sh" || { echo "cannot load lib/labels.sh" >&2; exit 2; }

listings 108
wait_for_planned present 108; rc=$?
check 'no lag: one poll, no sleep' '[[ $rc == 0 && $(gh_count) == 1 && ${#SLEPT[@]} == 0 ]]'
check 'polls the open planned listing' \
  'grep -q -- "^issue list --label queue:planned --state open --limit 200 --json number" "$ROOT/calls"'

listings '' 107 '107\n108'
wait_for_planned present 108; rc=$?
check 'present #N: polls every 5s until the listing holds it' \
  '[[ $rc == 0 && $(gh_count) == 3 && "${SLEPT[*]}" == "5 5" ]]'

listings 107
wait_for_planned present 108; rc=$?
check 'present #N: gives up after 120s (25 polls, 24 sleeps of 5s)' \
  '[[ $rc == 1 && $(gh_count) == 25 && ${#SLEPT[@]} == 24 && "${SLEPT[0]}" == 5 ]]'

listings 1080
wait_for_planned present 108; rc=$?
check 'present #N: whole-number match only' '[[ $rc == 1 ]]'

listings '' '' '112\n109'
wait_for_planned present; rc=$?
check 'present, no N: waits for any issue and names the lowest' \
  '[[ $rc == 0 && "$LISTED_ISSUE" == 109 && $(gh_count) == 3 ]]'

listings '108\n109' '108\n109' 109
wait_for_planned absent 108; rc=$?
check 'absent #N: polls until it leaves the listing' '[[ $rc == 0 && $(gh_count) == 3 ]]'

listings '108'
wait_for_planned absent 108; rc=$?
check 'absent #N: gives up after 120s' '[[ $rc == 1 && $(gh_count) == 25 ]]'

listings '@fail' 108
wait_for_planned present 108; rc=$?
check 'a failed gh call counts as not yet listed' '[[ $rc == 0 && $(gh_count) == 2 ]]'

listings '@fail' '@fail' 109
wait_for_planned absent 108; rc=$?
check 'absent #N: a failed gh call never counts as gone' '[[ $rc == 0 && $(gh_count) == 3 && $LABEL_WAIT_GH_FAILED == 1 ]]'

listings '@fail'
wait_for_planned present 108; rc=$?
check 'a timeout during gh failures names gh, not only label lag' \
  '[[ $rc == 1 && "$(label_wait_cause)" == "gh issue list failed during the wait" ]]'

listings 107
wait_for_planned present 108; rc=$?
check 'a timeout on a working listing names label lag' '[[ $rc == 1 && "$(label_wait_cause)" == "label lag" ]]'

check 'non-numeric wait settings are refused, no gh call' \
  '( LABEL_WAIT_INTERVAL="a[0]"; listings 108; ! wait_for_planned present 108 >/dev/null && [[ $(gh_count) == 0 ]] )'

LABEL_WAIT_INTERVAL=0 LABEL_WAIT_TIMEOUT=2
listings 107
wait_for_planned present 108; rc=$?
check 'interval 0 (tests): timeout counts polls, no division by zero' \
  '[[ $rc == 1 && $(gh_count) == 3 ]]'

summary
