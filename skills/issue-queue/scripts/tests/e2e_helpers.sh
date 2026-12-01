#!/usr/bin/env bash
# Shared setup for the end-to-end suites (test_e2e.sh, test_e2e_hooks.sh);
# sourced, not run (run.sh only runs test_*.sh). Provides the driver copy, the
# fake queue (gh wrapper + claude actor), fixtures, the scripted clock, run()
# and the small helpers the scenarios use. Loads the T2 library fail-fast.
#
# The queue is faked by a gh wrapper and a claude "actor" (see install_actors):
#   $ROOT/planned     the issue 108 carries queue:planned
#   $ROOT/ready_n     plan sessions that still produce a brief + planned label
#   $ROOT/mode        what an exec session does (squash|wip|none)
#   $ROOT/stale       the planned label is not removed on relabel (lag)
#   $ROOT/nolabel     a named issue's view never shows queue:planned
#   $ROOT/gh_list_fails, $ROOT/gh_edit_fails   those gh calls exit 1
# Every driver run is wrapped in `timeout` and gets a fake clock that reaches
# the cutoff: a constant clock would loop forever.
# shellcheck disable=SC2016,SC2034,SC2329,SC1091 # check bodies are eval'd strings
# shellcheck source-path=SCRIPTDIR
# the cutoff: a constant clock would loop forever.
# shellcheck disable=SC2016,SC2034,SC2329,SC1091 # check bodies are eval'd strings
# shellcheck source-path=SCRIPTDIR
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IQ_TEST_LIB="${IQ_TEST_LIB:-$HERE/lib}"
source "$IQ_TEST_LIB/assert.sh" || { echo "cannot load assert.sh" >&2; exit 2; }
source "$IQ_TEST_LIB/stubs.sh" || { echo "cannot load stubs.sh" >&2; exit 2; }
source "$IQ_TEST_LIB/fixture.sh" || { echo "cannot load fixture.sh" >&2; exit 2; }
((BASH_VERSINFO[0] >= 4)) || { echo "tests need bash >= 4"; exit 2; }

SCRIPTS="$(cd "$HERE/.." && pwd)"
DRV_ROOT="$(mktemp -d)"
DRV="$DRV_ROOT/scripts"
trap 'fixture_cleanup; rm -rf "${DRV_ROOT:?}"' EXIT
RUN_TIMEOUT=120
READY='PLAN-MISSION: ready plans/m1/README.md'
DONE='MISSION: done'
PDONE='PLAN-MISSION: done'
ISSUE=108
CUTOFF_BASE_2=998  # fake date: -v2H -> 1000
CUTOFF_BASE_22=978 # fake date: -v22H -> 1000
BEFORE=500
PAST=1001
UNSET_ENV=(-u MISSION_BRANCH -u MISSION_QUEUE_DIR -u MISSION_CUTOFF_HOUR
  -u MISSION_CUTOFF_EPOCH -u MISSION_PLAN_MODEL -u MISSION_EXEC_MODEL
  -u MISSION_REVIEW_MODEL -u MISSION_EXEC_TIMEOUT -u IQ_SNAPSHOT)

make_driver_copy() {
  local item
  mkdir -p "$DRV"
  for item in "$SCRIPTS"/*; do
    [[ "$(basename "$item")" == tests ]] || cp -R "$item" "$DRV/"
  done
}

make_driver_copy

# install_actors: a gh wrapper that models the planned label, and a claude
# wrapper that acts on the tree the way a real session would.
install_actors() {
  cat >"$STUB_BIN/gh" <<'E'
#!/usr/bin/env bash
NAME=gh
. "$(dirname "$0")/.iq_common"
iq_log "$@"
case "$*" in
  "issue list"*) [[ -f "$ROOT/gh_list_fails" ]] && exit 1; [[ -f "$ROOT/planned" ]] && echo 108 ;;
  "api user"*) echo queue-bot ;;
  "api graphql"*) cat "$ROOT/gate.json" ;;
  "issue view"*"--json comments"*) echo "brief: plans/m1/README.md" ;;
  "issue view"*labels*) [[ -f "$ROOT/planned" && ! -f "$ROOT/nolabel" ]] && echo 108 ;;
  "issue edit"*) [[ -f "$ROOT/gh_edit_fails" ]] && exit 1
    [[ "$*" == *"--remove-label queue:planned"* && ! -f "$ROOT/stale" ]] && rm -f "$ROOT/planned" ;;
esac
exit 0
E
  mv "$STUB_BIN/claude" "$STUB_BIN/claude.orig"
  cat >"$STUB_BIN/claude" <<'E'
#!/usr/bin/env bash
if [[ "${1:-}" != auth ]]; then "$IQ_ACT" "$@" >/dev/null 2>&1 || true; fi
exec "$(dirname "$0")/claude.orig" "$@"
E
  cat >"$ROOT/act.sh" <<'E'
#!/usr/bin/env bash
prompt="$*"
work() { echo "w$RANDOM" >>file; git add -A; git commit -q -m "$1"; }
case "$prompt" in
  *"/plan-mission"*)
    pwd -P >>"$ROOT/plan.cwds"
    n="$(cat "$ROOT/ready_n" 2>/dev/null || echo 0)"
    if ((n > 0)); then
      echo $((n - 1)) >"$ROOT/ready_n"
      mkdir -p plans/m1; echo brief >plans/m1/README.md; touch "$ROOT/planned"
    fi ;;
  *"Execute the mission brief"*)
    git status --porcelain --untracked-files=all >"$ROOT/exec.status"
    base="$(printf '%s' "$prompt" | sed -n 's/.*on top of \([0-9a-f]\{40\}\) (git reset.*/\1/p')"
    case "$(cat "$ROOT/mode" 2>/dev/null || echo squash)" in
      squash) git reset -q --soft "$base"; work 'fix: mission' ;;
      wip) work 'wip: part' ;;
    esac ;;
esac
E
  chmod +x "$STUB_BIN/gh" "$STUB_BIN/claude" "$ROOT/act.sh"
  export IQ_ACT="$ROOT/act.sh"
}

# setup <inplace|worktree> <P|D|E>
setup() {
  [[ -n "${ROOT:-}" ]] && { cd / || exit 2; fixture_cleanup; }
  fixture_repo "$1" "$2"
  [[ "$(command -v claude)" == "$STUB_BIN/claude" ]] || { echo "stub claude does not shadow the real one"; exit 2; }
  LOGD="$ROOT/logs"
  R="$LOGD/morning-report.md"
  CUTOFF_BASE=$CUTOFF_BASE_2
  [[ "$2" == D ]] && CUTOFF_BASE=$CUTOFF_BASE_22
  BASE="$(git -C "$REPO" rev-parse origin/main)"
  install_actors
  fixture_gate_json queue-bot >"$ROOT/gate.json"
  echo squash >"$ROOT/mode"
  echo 1 >"$ROOT/ready_n"
  rm -f "$DRV/lib/zz_"*.sh
  # default: no resume join, whatever lib/review.sh provides
  echo 'unset -f resume_applies' >"$DRV/lib/zz_no_resume.sh"
  EXTRA_ENV=()
}

# clock <gates-before-cutoff>: the first read is the cutoff calculation, then
# one read per loop pass; after the given passes the clock is past the cutoff.
clock() {
  local -a lines=("$BEFORE") i
  for ((i = 0; i < $1; i++)); do lines+=("$BEFORE"); done
  stub_script date "${lines[@]}" "$PAST"
}

# run <args...>: sets OUT and RC; run under timeout with the real report
run() {
  OUT="$(cd "$ROOT" && env "${UNSET_ENV[@]}" MISSION_LOG_DIR="$LOGD" MISSION_REPO_DIR="$REPO" \
    MISSION_REVIEW=off MISSION_LABEL_WAIT_INTERVAL=0 MISSION_LABEL_WAIT_TIMEOUT=2 \
    IQ_STUB_CUTOFF_BASE="$CUTOFF_BASE" ${EXTRA_ENV[@]+"${EXTRA_ENV[@]}"} \
    timeout "$RUN_TIMEOUT" "$BASH" "$DRV/mission-driver.sh" "$@" 2>&1)"
  RC=$?
}

hook() { # <name> <body...>: an executable fake hook
  local name="$1"; shift
  printf '#!/usr/bin/env bash\n%s\n' "$*" >"$IQ_CUSTOM_DIR/scripts/$name"
  chmod +x "$IQ_CUSTOM_DIR/scripts/$name"
}
claude_calls() { stub_count claude; }
gh_calls() { stub_calls gh; }
argv() { stub_calls claude | sed -n "${1:-1}p"; }
tree_git() { git -C "$QUEUE" "$@"; }
aq_count() { if [[ -f "$ROOT/aq.log" ]]; then grep -c . "$ROOT/aq.log"; else echo 0; fi; }
# an after-queue hook that logs one line per call
aq_hook() { hook after-queue 'echo fired >>"$ROOT/aq.log"; '"${1:-}"; }
