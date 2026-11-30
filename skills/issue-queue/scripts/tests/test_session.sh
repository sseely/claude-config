#!/usr/bin/env bash
# Tests for lib/session.sh (run_claude, require_plan_login, outcome parsing,
# policy joining) and the standalone session.sh helper. Claude is the T2 stub.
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
declare -F say >/dev/null || say() { echo "$*" >&2; }
EXIT_NOT_PLAN_LOGIN=78
EXIT_PLAN_LIMIT=5
# shellcheck source=../lib/session.sh
source "$SCRIPTS/lib/session.sh" || { echo "cannot load lib/session.sh" >&2; exit 2; }

READY='PLAN-MISSION: ready plans/x/README.md'
HELPER="$SCRIPTS/session.sh"
SETTINGS_REL=.claude/queue-settings.json

# rc <cmd...> -- run in a subshell (the lib exits), print the exit code
rc() { ( "$@" ) >/dev/null 2>&1; echo $?; }

# setup <inplace|worktree> <shape> -- fixture + the globals the driver provides
setup() {
  fixture_repo "$1" "$2"
  mkdir -p "$QUEUE" "$ROOT/logs"
  IQ_REPO_DIR="$REPO"; IQ_QUEUE_DIR="$QUEUE"; LOG_DIR="$ROOT/logs"
  SETTINGS_FILE=""; POLICY_FILES=()
  LOGF="$ROOT/logs/s.jsonl"
  stub_script claude "$READY"
}
argv() { stub_calls claude | head -n 1; }
# A timeout(1) that times out the session (`claude -p`) but runs the auth check.
fake_session_timeout() {
  cat >"$STUB_BIN/timeout" <<'E'
#!/usr/bin/env bash
for a; do [[ "$a" == -p ]] && exit 124; done
while [[ "${1:-}" == -* ]]; do shift 2; done
shift
exec "$@"
E
  chmod +x "$STUB_BIN/timeout"
}

# --- plan login ---
setup inplace P
echo console >"$IQ_STUB_DIR/claude.auth"
check 'console login refused' '[[ "$(rc run_claude "$LOGF" opus 5s hi)" == 78 && "$(stub_count claude)" == 0 ]]'
rm "$IQ_STUB_DIR/claude.auth"
check 'api key refused' '[[ "$(ANTHROPIC_API_KEY=x rc run_claude "$LOGF" opus 5s hi)" == 78 && "$(stub_count claude)" == 0 ]]'
check 'auth token refused' '[[ "$(ANTHROPIC_AUTH_TOKEN=x rc run_claude "$LOGF" opus 5s hi)" == 78 && "$(stub_count claude)" == 0 ]]'
check 'bedrock refused' '[[ "$(CLAUDE_CODE_USE_BEDROCK=1 rc run_claude "$LOGF" opus 5s hi)" == 78 ]]'
check 'refusal never prints the secret' '! ( ANTHROPIC_API_KEY=sekret-value run_claude "$LOGF" opus 5s hi ) 2>&1 | grep -q sekret-value'
echo apiKeyHelper >"$IQ_STUB_DIR/claude.keysource"
check 'session on api key stops' '[[ "$(rc run_claude "$LOGF" opus 5s hi)" == 78 && "$(stub_count claude)" == 1 ]]'
rm "$IQ_STUB_DIR/claude.keysource"
check 'ok session returns 0' '[[ "$(rc run_claude "$LOGF" opus 5s hi)" == 0 ]]'

# --- argv ---
stub_reset claude; stub_script claude "$READY"
run_claude "$LOGF" fable 5s 'do the thing' >/dev/null 2>&1
check 'argv carries prompt, model, effort' '[[ "$(argv)" == "-p do the thing --model fable --effort high"* ]]'
check 'no budget flag' '[[ "$(argv)" != *max-budget* && "$(argv)" != *budget* ]]'
check 'no settings flag without SETTINGS_FILE' '[[ "$(argv)" != *--settings* ]]'
check 'no policy flag with 0 policy files' '[[ "$(argv)" != *append-system-prompt-file* ]]'
check 'session runs in the queue tree' '[[ "$(tail -n 1 "$IQ_STUB_DIR/claude.cwds")" == "$(cd "$QUEUE" && pwd -P)" || "$(tail -n 1 "$IQ_STUB_DIR/claude.cwds")" == "$QUEUE" ]]'
fixture_cleanup

# --- D shape: settings + one policy file ---
setup worktree D
SETTINGS_FILE=$SETTINGS_REL; POLICY_FILES=(.claude/queue-policy.md)
run_claude "$LOGF" opus 5s hi >/dev/null 2>&1
check 'children get the queue settings' '[[ "$(argv)" == *"--settings $REPO/$SETTINGS_REL"* ]]'
check 'children get the queue policy' '[[ "$(argv)" == *"--append-system-prompt-file $REPO/.claude/queue-policy.md"* ]]'
check '1 policy file: no joined file written' '[[ ! -e "$LOG_DIR/session-policy.md" ]]'
fixture_cleanup

# --- E shape: two policy files joined ---
setup worktree E
SETTINGS_FILE=$SETTINGS_REL; POLICY_FILES=(.claude/queue-policy.md .claude/queue-rulings.md)
printf 'rules\n' >"$REPO/.claude/queue-policy.md"
printf 'rulings\n' >"$REPO/.claude/queue-rulings.md"
run_claude "$LOGF" opus 5s hi >/dev/null 2>&1
check 'children get the session policy' '[[ "$(argv)" == *"--append-system-prompt-file $LOG_DIR/session-policy.md"* ]]'
check 'session policy is the queue rules plus the standing rulings' '[[ "$(cat "$LOG_DIR/session-policy.md")" == "rules"$'"'"'\n\n'"'"'"rulings" ]]'
check 'two policy files joined by exactly one blank line' '[[ "$(sed -n 2p "$LOG_DIR/session-policy.md")" == "" && "$(wc -l <"$LOG_DIR/session-policy.md" | tr -d " ")" == 3 ]]'
check 'missing policy file fails the session without a claude call' '
  stub_reset claude; stub_script claude "$READY"; POLICY_FILES=(.claude/queue-policy.md .claude/gone.md)
  [[ "$(rc run_claude "$LOGF" opus 5s hi)" != 0 && "$(stub_count claude)" == 0 ]]'
POLICY_FILES=(.claude/queue-policy.md .claude/queue-rulings.md)

# --- limit, parsing ---
stub_reset claude; stub_script claude '@limit'
check 'plan limit' '[[ "$(rc run_claude "$LOGF" opus 5s hi)" == 5 ]]'
stub_reset claude; stub_script claude "noise\nPLAN-MISSION: first\nPLAN-MISSION: ready plans/x/README.md\ntail"
run_claude "$LOGF" opus 5s hi >/dev/null 2>&1
check 'result_field reads the final result text' '[[ "$(result_field "$LOGF" result)" == *"tail" ]]'
check 'result_field names a missing field as empty' '[[ -z "$(result_field "$LOGF" nope)" ]]'
check 'outcome_of is the last outcome line without prefix' '[[ "$(outcome_of "$LOGF")" == "ready plans/x/README.md" ]]'
check 'outcome_of takes another prefix' '[[ "$(outcome_of "$LOGF" "PLAN-")" == "MISSION: ready plans/x/README.md" ]]'
check 'outcome_of with an unmatched prefix is empty' '[[ -z "$(outcome_of "$LOGF" "zzz")" ]]'
check 'api_key_source_of reads the init event' '[[ "$(api_key_source_of "$LOGF")" == none ]]'
check 'timeout passes 124 through' '
  fake_session_timeout
  r="$(rc run_claude "$LOGF" opus 5s hi)"; rm "$STUB_BIN/timeout"; [[ "$r" == 124 ]]'
check 'claude failure exit passes through' '
  stub_reset claude; stub_script claude "@exit 3"; [[ "$(rc run_claude "$LOGF" opus 5s hi)" == 3 ]]'
check 'a failed session names its stderr file' '
  stub_reset claude; stub_script claude "@exit 3"; run_claude "$LOGF" opus 5s hi 2>&1 | grep -q "session exited 3; stderr in $LOGF.err"'
check 'a finished session that quotes the limit phrase is not a plan limit' '
  stub_reset claude; stub_script claude "done. The doc says: You'"'"'ve hit your limit when ..."; [[ "$(rc run_claude "$LOGF" opus 5s hi)" == 0 ]]'
check 'a failing auth check refuses with 78, not its own exit' '
  mv "$STUB_BIN/claude" "$STUB_BIN/claude.real"
  printf "#!/usr/bin/env bash\n[[ \$1 == auth ]] && exit 1\nexec \"\$(dirname \"\$0\")/claude.real\" \"\$@\"\n" >"$STUB_BIN/claude"
  chmod +x "$STUB_BIN/claude"
  out="$( (require_plan_login) 2>&1)"; r=$?
  mv "$STUB_BIN/claude.real" "$STUB_BIN/claude"
  [[ $r == 78 && "$out" == *"auth method is '"'"'unknown'"'"'"* ]]'
printf '%s\n' '{"type":"result","result":"ok","session_id":"s9","permission_denials":[{"tool_name":"Bash","tool_input":{"command":"echo SECRET-TOKEN"}},{"tool_name":"Write","tool_input":{"content":"x"}}]}' >"$ROOT/denied.jsonl"
check 'permission denials: count and tool names only, never the inputs' '
  out="$(report_run "$ROOT/denied.jsonl" t 2>&1)"; [[ "$out" == *"denials: 2 (Bash, Write)"* && "$out" != *SECRET-TOKEN* ]]'

# --- helper ---
hrun() { # <extra env...> -- <args...>; prints stdout, sets nothing
  env IQ_REPO_DIR="$REPO" IQ_QUEUE_DIR="$QUEUE" IQ_CUSTOM_DIR="$IQ_CUSTOM_DIR" \
    IQ_LOG_DIR="$LOG_DIR" IQ_DRIVER_DIR="$SCRIPTS" "$@"
}
cat >"$IQ_CUSTOM_DIR/config.sh" <<E
SETTINGS_FILE=$SETTINGS_REL
POLICY_FILES=(.claude/queue-policy.md .claude/queue-rulings.md)
E
stub_reset claude; stub_script claude 'all done'
out="$(hrun "$HELPER" "$LOGF" haiku 5s 'triage it' 2>/dev/null)"; hrc=$?
check 'helper prints the final result text, exits 0' '[[ "$out" == "all done" && "$hrc" == 0 ]]'
check 'helper applies config settings and joined policy' '[[ "$(argv)" == *"--model haiku"*"--settings $REPO/$SETTINGS_REL"*"$LOG_DIR/session-policy.md"* ]]'
check 'helper argv has no budget flag' '[[ "$(argv)" != *budget* ]]'
echo console >"$IQ_STUB_DIR/claude.auth"
check 'helper: console login exits 78' '[[ "$(rc hrun "$HELPER" "$LOGF" haiku 5s p)" == 78 ]]'
rm "$IQ_STUB_DIR/claude.auth"
stub_reset claude; stub_script claude '@limit'
check 'helper: plan limit exits 5' '[[ "$(rc hrun "$HELPER" "$LOGF" haiku 5s p)" == 5 ]]'
stub_reset claude; stub_script claude '@exit 3'
check 'helper: claude failure exit passes through' '[[ "$(rc hrun "$HELPER" "$LOGF" haiku 5s p)" == 3 ]]'
fake_session_timeout
check 'helper: timeout exits 124' '[[ "$(rc hrun "$HELPER" "$LOGF" haiku 5s p)" == 124 ]]'
rm "$STUB_BIN/timeout"
check 'helper: wrong arg count exits 64' '[[ "$(rc hrun "$HELPER" "$LOGF" haiku)" == 64 ]]'
fixture_cleanup
summary
