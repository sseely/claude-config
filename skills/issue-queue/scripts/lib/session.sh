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

require_plan_login() {
  local name method
  for name in "${SESSION_BYPASS_ENV[@]}"; do
    if [[ -n "${!name:-}" ]]; then
      say "refusing to run: $name is set, which would bypass the plan login"
      exit "$EXIT_NOT_PLAN_LOGIN"
    fi
  done
  method="$(claude auth status | jq -r '.authMethod // empty')"
  if [[ "$method" != "$SESSION_PLAN_LOGIN_METHOD" ]]; then
    say "refusing to run: auth method is '${method:-unknown}', not $SESSION_PLAN_LOGIN_METHOD"
    exit "$EXIT_NOT_PLAN_LOGIN"
  fi
}

# The init event names the credential a session really used; "none" is the plan.
api_key_source_of() {
  jq -Rr 'fromjson? | select(.type == "system" and .subtype == "init") | .apiKeySource // empty' "$1" |
    head -n 1
}

# A session that waits on background work emits one result per turn; the last
# one is the session's answer.
result_field() {
  jq -Rrs --arg field "$2" \
    'split("\n") | map(fromjson? | select(.type == "result")) | last // {} | .[$field] // empty | if type == "string" then . else tojson end' \
    "$1"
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
  if result_field "$1" result | grep -qF "$SESSION_PLAN_LIMIT_PATTERN"; then
    say "stopping: plan usage limit reached; rerun after it resets"
    exit "$EXIT_PLAN_LIMIT"
  fi
  denials="$(result_field "$1" permission_denials)"
  if [[ -n "$denials" && "$denials" != '[]' ]]; then
    say "$2 permission denials: $denials"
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
    cat "$(session_abs "${POLICY_FILES[$i]}")" >>"$out" || return 1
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

run_claude() {
  local log="$1" model="$2" limit="$3" prompt="$4" status=0
  require_plan_login
  session_flags || return 1
  (cd "${IQ_QUEUE_DIR:-.}" && timeout "$limit" claude -p "$prompt" --model "$model" \
    --effort high --permission-prompts none \
    ${SESSION_FLAGS[@]+"${SESSION_FLAGS[@]}"} \
    --output-format stream-json --verbose </dev/null >"$log" 2>"$log.err") || status=$?
  report_run "$log" "${log##*/}"
  return "$status"
}
