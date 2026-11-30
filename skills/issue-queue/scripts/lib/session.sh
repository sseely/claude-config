#!/usr/bin/env bash
# Claude session wrapper: every claude call (plan, exec, review, hook sessions)
# goes through run_claude. Source this file after lib/env.sh.
#
# Expects from lib/env.sh (not defined here):
#   functions  say
#   variables  EXIT_NOT_PLAN_LOGIN (78), EXIT_PLAN_LIMIT (5)
# Expects from the driver / config.sh:
#   IQ_REPO_DIR   repo root (settings/policy paths are repo-relative)
#   IQ_QUEUE_DIR  tree the session runs in (optional; default cwd)
#   LOG_DIR       where the joined policy file is written
#   SETTINGS_FILE (optional) repo-relative; POLICY_FILES array, repo-relative
#
# API
#   require_plan_login            exit 78 on an API/cloud env var or a non-plan login
#                                 (a failing or hung `claude auth status` counts
#                                 as not logged in)
#   session_log <kind>            $LOG_DIR/<stamp>-<kind>.jsonl
#   stop_session                  TERM the running session, if any (signal traps)
#   run_claude <log> <model> <timeout> <prompt>
#                                 login check, one `claude -p` session in the queue
#                                 tree, stream-json to <log> (stderr to <log>.err);
#                                 exits 78 when the session reports an api key source,
#                                 5 on plan-limit text; else returns claude's exit
#   report_run <log> <label>      the post-session checks above (called by run_claude)
#   api_key_source_of <log>       apiKeySource of the init event
#   result_field <log> <field>    field of the last result event
#   outcome_of <log> [prefix]     last result line starting with prefix (default
#                                 SESSION_OUTCOME_PREFIX), prefix removed
# Child sessions never get a budget flag.

SESSION_PLAN_LOGIN_METHOD='claude.ai'
SESSION_PLAN_LIMIT_PATTERN="You've hit your"
SESSION_OUTCOME_PREFIX='PLAN-MISSION: '
SESSION_POLICY_NAME='session-policy.md'
SESSION_NO_KEY_SOURCE='none'
SESSION_BYPASS_ENV=(ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN CLAUDE_CODE_USE_BEDROCK
  CLAUDE_CODE_USE_VERTEX CLAUDE_CODE_USE_FOUNDRY)
SESSION_AUTH_TIMEOUT=30s
# timeout(1) sends TERM at the limit, then KILL this long after if it lingers.
SESSION_KILL_AFTER=60s
SESSION_LOG_STAMP='+%Y%m%dT%H%M%S'
SESSION_ERR_TAIL=5
# The pid of the running session (its timeout(1)), so the driver's TERM/INT
# trap can stop it instead of waiting up to EXEC_TIMEOUT.
SESSION_PID=''

require_plan_login() {
  local name method
  for name in "${SESSION_BYPASS_ENV[@]}"; do
    if [[ -n "${!name:-}" ]]; then
      say "refusing to run: $name is set, which would bypass the plan login"
      exit "$EXIT_NOT_PLAN_LOGIN"
    fi
  done
  method="$(timeout "$SESSION_AUTH_TIMEOUT" claude auth status 2>/dev/null |
    jq -r '.authMethod // empty' 2>/dev/null)" || method=''
  if [[ "$method" != "$SESSION_PLAN_LOGIN_METHOD" ]]; then
    say "refusing to run: auth method is '${method:-unknown}', not $SESSION_PLAN_LOGIN_METHOD"
    exit "$EXIT_NOT_PLAN_LOGIN"
  fi
}

# The init event names the credential a session really used; "none" is the plan.
api_key_source_of() {
  jq -Rr 'fromjson? | select(.type == "system" and .subtype == "init") | .apiKeySource // empty' "$1" |
    awk 'NR == 1'
}

# A session that waits on background work emits one result per turn; the last
# one is the session's answer. Streamed line by line: a 12h log is never held
# in memory whole.
_session_last_result() {
  jq -Rc 'fromjson? | select(.type == "result")' "$1" | tail -n 1
}

result_field() {
  _session_last_result "$1" |
    jq -r --arg field "$2" '.[$field] // empty | if type == "string" then . else tojson end'
}

session_log() { printf '%s/%s-%s.jsonl' "$LOG_DIR" "$(date "$SESSION_LOG_STAMP")" "$1"; }

stop_session() {
  [[ -n "$SESSION_PID" ]] && kill -TERM "$SESSION_PID" 2>/dev/null
  return 0
}

# A plan-limit result: the error result that carries the CLI's limit text, or a
# result that starts with it. A finished session that merely quotes the phrase
# is not a limit.
_session_hit_limit() {
  local text
  text="$(result_field "$1" result)"
  [[ "$text" == "$SESSION_PLAN_LIMIT_PATTERN"* ]] && return 0
  [[ "$(result_field "$1" is_error)" == true && "$text" == *"$SESSION_PLAN_LIMIT_PATTERN"* ]]
}

# permission_denials -> "<count> (<tool>, <tool>...)": the inputs can carry
# file contents or secrets, so only the tool names reach the driver output.
_session_denials() {
  result_field "$1" permission_denials |
    jq -r 'if type == "array" and length > 0 then "\(length) (\(map(.tool_name // "?") | unique | join(", ")))" else empty end' 2>/dev/null
}

# The last result line that starts with the prefix, without the prefix.
outcome_of() {
  result_field "$1" result | awk -v p="${2:-$SESSION_OUTCOME_PREFIX}" \
    'index($0, p) == 1 { line = substr($0, length(p) + 1); found = 1 } END { if (found) print line }'
}

report_run() {
  local source denials
  source="$(api_key_source_of "$1")"
  say "$2 session $(result_field "$1" session_id), api key source ${source:-unknown}"
  if [[ -n "$source" && "$source" != "$SESSION_NO_KEY_SOURCE" ]]; then
    say "stopping: $2 session used API key source $source, not the plan login"
    exit "$EXIT_NOT_PLAN_LOGIN"
  fi
  if _session_hit_limit "$1"; then
    say "stopping: plan usage limit reached; rerun after it resets"
    exit "$EXIT_PLAN_LIMIT"
  fi
  denials="$(_session_denials "$1" || true)"
  if [[ -n "$denials" ]]; then
    say "$2 permission denials: $denials; details in $1"
  fi
}

# Repo-relative path -> absolute (absolute paths pass through).
session_abs() {
  case "$1" in
    /*) printf '%s' "$1" ;;
    *) printf '%s/%s' "${IQ_REPO_DIR:?}" "$1" ;;
  esac
}

# POLICY_FILES joined with one blank line between files -> $LOG_DIR/session-policy.md
join_policy_files() {
  local out="${LOG_DIR:?}/$SESSION_POLICY_NAME" i
  mkdir -p "$LOG_DIR" && : >"$out" || return 1
  for ((i = 0; i < ${#POLICY_FILES[@]}; i++)); do
    if ((i > 0)); then printf '\n' >>"$out"; fi
    cat "$(session_abs "${POLICY_FILES[$i]}")" >>"$out" || {
      say "cannot read policy file $(session_abs "${POLICY_FILES[$i]}")"
      return 1
    }
  done
}

# Fills SESSION_FLAGS with --settings / --append-system-prompt-file as configured.
session_flags() {
  local count policy
  SESSION_FLAGS=()
  [[ -v POLICY_FILES ]] || POLICY_FILES=()
  count=${#POLICY_FILES[@]}
  if [[ -n "${SETTINGS_FILE:-}" ]]; then
    SESSION_FLAGS+=(--settings "$(session_abs "$SETTINGS_FILE")")
  fi
  if ((count == 0)); then return 0; fi
  if ((count == 1)); then
    policy="$(session_abs "${POLICY_FILES[0]}")"
  else
    join_policy_files || return 1
    policy="$LOG_DIR/$SESSION_POLICY_NAME"
  fi
  SESSION_FLAGS+=(--append-system-prompt-file "$policy")
}

# Non-zero exit: name the stderr file and show its tail (driver output only,
# never an issue comment).
_session_failed() { # <log> <status>
  say "session exited $2; stderr in $1.err"
  local line
  [[ -s "$1.err" ]] || return 0
  while IFS= read -r line; do say "  $line"; done < <(tail -n "$SESSION_ERR_TAIL" "$1.err")
  return 0
}

run_claude() {
  local log="$1" model="$2" limit="$3" prompt="$4" status=0
  require_plan_login
  session_flags || { say "cannot build the session flags; no session started"; return 1; }
  # In the background and waited on, so a TERM to the driver runs its trap now.
  (cd "${IQ_QUEUE_DIR:-.}" && exec timeout -k "$SESSION_KILL_AFTER" "$limit" claude -p "$prompt" \
    --model "$model" --effort high --permission-prompts none \
    ${SESSION_FLAGS[@]+"${SESSION_FLAGS[@]}"} \
    --output-format stream-json --verbose </dev/null >"$log" 2>"$log.err") &
  SESSION_PID=$!
  wait "$SESSION_PID" || status=$?
  SESSION_PID=''
  ((status == 0)) || _session_failed "$log" "$status"
  [[ -f "$log" ]] && report_run "$log" "${log##*/}"
  return "$status"
}
