#!/usr/bin/env bash
# Hook dispatch: the single place project hooks are validated and invoked, so
# every hook shares one exit/stdout protocol (decisions.md "Contract: hooks").
# Source after lib/env.sh.
#
# Expects from lib/env.sh: say, EXIT_BLOCKED, EXIT_PLAN_LIMIT, EXIT_NOT_PLAN_LOGIN
# and the exported IQ_* contract variables (IQ_CUSTOM_DIR, IQ_QUEUE_DIR, ...);
# hooks inherit that environment as-is.
#
# API
#   hook_path <name>        $IQ_CUSTOM_DIR/scripts/<name>
#   run_hook <name> [args]  run one hook as a fresh process, cwd = $IQ_QUEUE_DIR,
#                           stdin /dev/null, stderr passed through to the driver
#                           output. Sets (no subshell, so callers read them):
#                             HOOK_RAN  1 when a hook file ran, 0 when absent
#                             HOOK_OUT  its stdout, trailing newlines removed
#                           Return/exit:
#                             absent hook          return 0, HOOK_RAN=0, HOOK_OUT=''
#                             not an executable file  say "hook <name> is not
#                                                  executable", exit EXIT_BLOCKED (2)
#                             hook exits 5 or 78   `exit` with that code (the
#                                                  driver's finish trap still runs)
#                             any other exit       return the hook's exit code
#   Hook stdout is logged line by line ("hook <name>: <line>") through say,
#   except for the hooks whose stdout is protocol or status text read by the
#   caller from HOOK_OUT (HOOK_QUIET_STDOUT: pick-issue, after-queue).
#   Hooks that need extra env (pick-issue's IQ_PASS) get it as a prefix
#   assignment on the call: `IQ_PASS=2 run_hook pick-issue`.

# Constants are read by other libs, not all used here.
# shellcheck disable=SC2034
HOOK_QUIET_STDOUT=(pick-issue after-queue)
HOOK_OUT=''
HOOK_RAN=0

hook_path() { printf '%s/scripts/%s' "$IQ_CUSTOM_DIR" "$1"; }

hook_is_quiet() {
  local quiet
  for quiet in "${HOOK_QUIET_STDOUT[@]}"; do
    [[ "$quiet" == "$1" ]] && return 0
  done
  return 1
}

hook_log_stdout() { # name; logs HOOK_OUT
  local line
  hook_is_quiet "$1" && return 0
  while IFS= read -r line; do
    say "hook $1: $line"
  done <<<"$HOOK_OUT"
  return 0
}

run_hook() {
  local name="$1" path status=0
  shift
  HOOK_OUT=''
  HOOK_RAN=0
  path="$(hook_path "$name")"
  [[ -e "$path" ]] || return 0
  if [[ ! -f "$path" || ! -x "$path" ]]; then
    say "hook $name is not executable: $path"
    exit "$EXIT_BLOCKED"
  fi
  HOOK_RAN=1
  # Captured, so stdout reaches the driver output only once the hook exits.
  HOOK_OUT="$(cd "$IQ_QUEUE_DIR" && "$path" "$@" </dev/null)" || status=$?
  [[ -n "$HOOK_OUT" ]] && hook_log_stdout "$name"
  if ((status == EXIT_PLAN_LIMIT || status == EXIT_NOT_PLAN_LOGIN)); then
    say "hook $name exited $status"
    exit "$status"
  fi
  return "$status"
}
