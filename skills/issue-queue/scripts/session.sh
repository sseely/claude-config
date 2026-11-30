#!/usr/bin/env bash
# session.sh <log> <model> <timeout> <prompt>
# Starts one claude session for a project hook: applies SETTINGS_FILE and the
# joined POLICY_FILES from $IQ_CUSTOM_DIR/config.sh, checks the plan login, prints
# the session's final result text. Exit 0 ok, 5 plan limit, 78 not plan login,
# 124 timeout, 64 usage, else claude's exit.
# Env (exported by the driver): IQ_REPO_DIR, IQ_QUEUE_DIR, IQ_CUSTOM_DIR, IQ_LOG_DIR.
# Runs as a fresh process, so it carries its own `say` and exit-code defaults
# (lib/env.sh's `say` writes to stdout, which here is the result text).
set -u
EXIT_USAGE=64
if [[ "${BASH_VERSINFO[0]}" -lt 4 ]]; then
  echo "session.sh needs bash >= 4" >&2
  exit "$EXIT_USAGE"
fi
if [[ $# -ne 4 ]]; then
  echo "usage: session.sh <log> <model> <timeout> <prompt>" >&2
  exit "$EXIT_USAGE"
fi
# shellcheck disable=SC2329 # called by lib/session.sh
declare -F say >/dev/null || say() { echo "$*" >&2; }
: "${EXIT_NOT_PLAN_LOGIN:=78}" "${EXIT_PLAN_LIMIT:=5}"

SESSION_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR
# shellcheck source=lib/session.sh
source "$SESSION_DIR/lib/session.sh" || { echo "session.sh: cannot load $SESSION_DIR/lib/session.sh" >&2; exit 2; }

main() {
  local log="$1" model="$2" limit="$3" prompt="$4" status=0
  case "$log" in /*) ;; *) log="$PWD/$log" ;; esac
  # shellcheck disable=SC2034 # read by lib/session.sh
  SETTINGS_FILE=""
  # shellcheck disable=SC2034 # read by lib/session.sh
  POLICY_FILES=()
  # shellcheck disable=SC1091
  source "${IQ_CUSTOM_DIR:?}/config.sh" || { echo "session.sh: cannot load $IQ_CUSTOM_DIR/config.sh" >&2; exit 2; }
  LOG_DIR="${LOG_DIR:-${IQ_LOG_DIR:?}}"
  run_claude "$log" "$model" "$limit" "$prompt" || status=$?
  result_field "$log" result
  return "$status"
}

main "$@"
exit $?
