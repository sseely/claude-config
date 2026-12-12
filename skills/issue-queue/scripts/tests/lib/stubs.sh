#!/usr/bin/env bash
# Scriptable command stubs (claude, gh, npx, npm, date) for issue-queue suites.
# Source this file; load it from "$IQ_TEST_LIB" (default
# "$HOME/.claude/skills/issue-queue/scripts/tests/lib"). Suites must stop when
# a source fails (`source "$IQ_TEST_LIB/stubs.sh" || exit 2`); otherwise a bad
# path sends test calls to the real claude/gh.
#
# API
#   stubs_install              create STUB_DIR (mktemp) with STUB_BIN and the
#                              state dir IQ_STUB_DIR, write the stubs, put
#                              STUB_BIN first on PATH. No-op if already installed.
#   stubs_remove               delete STUB_DIR and restore the original PATH.
#   stub_script <name> <line>...  set the script for <name>; call k returns line
#                              k, the last line repeats. Resets that stub's call
#                              counter. Special lines: "@exit N" exits N after
#                              printing nothing; claude only: "@limit" emits the
#                              session-limit error result and exits 1.
#   stub_route <name> <glob> <out>  when "$*" matches <glob> the stub prints <out>
#                              (printf %b) and exits 0 without consuming the
#                              script. Routes are tried in the order added.
#   stub_calls <name>          print the call log, one line per call ("$*" with
#                              newlines turned into spaces).
#   stub_count <name>          number of logged calls.
#   stub_reset [name...]       drop scripts, routes, counters and logs (all stubs
#                              when no name is given).
# Per-stub behaviour
#   gh, npx, npm   print the scripted line (or route output); nothing when no
#                  script. Also log the cwd to <name>.cwds.
#   claude         `claude auth ...` prints {"authMethod": <claude.auth file or
#                  claude.ai>} and is not logged. Otherwise prints an init event
#                  (apiKeySource from the claude.keysource file, default none)
#                  and a result event whose text is the scripted line (printf %b);
#                  an empty line gives "no outcome here". Logs argv and cwd.
#   date           `+%u` -> $IQ_STUB_WEEKDAY (default 3, so no suite depends on
#                  the day it runs; 6 is Saturday); `-v+2d` -> $IQ_STUB_MONDAY
#                  (default 3000) when the hour is `-v2H`, else 0;
#                  `-v+1d` -> $IQ_STUB_NEXTDAY (default 2000); `-v<N>H` (any N)
#                  -> $((IQ_STUB_CUTOFF_BASE + N)), base default 1000; `+%s` ->
#                  next line of the date script when one is set, else the real
#                  clock; everything else is the real /bin/date.
# State files live in $IQ_STUB_DIR as <name>.{script,routes,count,calls,cwds}.

stubs_install() {
  [[ -n "${STUB_DIR:-}" && -d "$STUB_DIR" ]] && return 0
  STUB_DIR="$(mktemp -d)"
  STUB_BIN="$STUB_DIR/bin"
  IQ_STUB_DIR="$STUB_DIR/state"
  STUBS_ORIG_PATH="$PATH"
  mkdir -p "$STUB_BIN" "$IQ_STUB_DIR"
  _stubs_write_common
  _stubs_write_generic gh
  _stubs_write_generic npx
  _stubs_write_generic npm
  _stubs_write_claude
  _stubs_write_date
  chmod +x "$STUB_BIN"/*
  export STUB_DIR STUB_BIN IQ_STUB_DIR
  export PATH="$STUB_BIN:$PATH"
}

stubs_remove() {
  [[ -n "${STUB_DIR:-}" ]] || return 0
  rm -rf "${STUB_DIR:?}"
  [[ -n "${STUBS_ORIG_PATH:-}" ]] && export PATH="$STUBS_ORIG_PATH"
  unset STUB_DIR STUB_BIN IQ_STUB_DIR STUBS_ORIG_PATH
}

stub_script() {
  local name="$1"; shift
  # Refuse to script a stub that does not shadow the real binary: a suite
  # whose library failed to load must never reach the real claude or gh.
  if [[ "$(command -v "$name")" != "${STUB_BIN:-}/$name" ]]; then
    echo "stub_script: $name is not stubbed (run stubs_install first)" >&2
    exit 2
  fi
  rm -f "${IQ_STUB_DIR:?}/${name:?}.count"
  : >"$IQ_STUB_DIR/$name.script"
  [[ $# -gt 0 ]] && printf '%s\n' "$@" >"$IQ_STUB_DIR/$name.script"
  return 0
}

stub_route() {
  printf '%s\t%s\n' "$2" "$3" >>"$IQ_STUB_DIR/$1.routes"
}

stub_calls() { cat "$IQ_STUB_DIR/$1.calls" 2>/dev/null; return 0; }

stub_count() {
  local n=0
  [[ -f "$IQ_STUB_DIR/$1.calls" ]] && n="$(wc -l <"$IQ_STUB_DIR/$1.calls" | tr -d ' ')"
  echo "$n"
}

stub_reset() {
  local n ext
  if [[ $# -eq 0 ]]; then set -- gh npx npm claude date; fi
  for n in "$@"; do
    for ext in script routes count calls cwds; do
      rm -f "${IQ_STUB_DIR:?}/${n:?}.$ext"
    done
  done
}

# --- stub bodies (written to STUB_BIN; quoted heredocs, no expansion here) ---

_stubs_write_common() {
  cat >"$STUB_BIN/.iq_common" <<'E'
# Shared by every stub. NAME must be set by the caller.
iq_log() {
  local a="$*"
  printf '%s\n' "${a//$'\n'/ }" >>"$IQ_STUB_DIR/$NAME.calls"
  printf '%s\n' "$PWD" >>"$IQ_STUB_DIR/$NAME.cwds"
}
iq_route() {
  local f="$IQ_STUB_DIR/$NAME.routes" pat out
  [[ -f "$f" ]] || return 1
  while IFS=$'\t' read -r pat out; do
    # shellcheck disable=SC2053
    if [[ "$*" == $pat ]]; then printf '%b\n' "$out"; return 0; fi
  done <"$f"
  return 1
}
# iq_next -> sets LINE to the next scripted line (last repeats); returns 1 when
# no script has lines.
iq_next() {
  local s="$IQ_STUB_DIR/$NAME.script" n total
  [[ -s "$s" ]] || return 1
  n=$(( $(cat "$IQ_STUB_DIR/$NAME.count" 2>/dev/null || echo 0) + 1 ))
  echo "$n" >"$IQ_STUB_DIR/$NAME.count"
  total=$(wc -l <"$s" | tr -d ' ')
  (( n > total )) && n=$total
  LINE="$(sed -n "${n}p" "$s")"
}
iq_exit_line() { # exits when LINE is "@exit N"
  if [[ "$LINE" =~ ^@exit\ ([0-9]+)$ ]]; then exit "${BASH_REMATCH[1]}"; fi
}
E
}

_stubs_write_generic() {
  {
    echo '#!/usr/bin/env bash'
    echo "NAME=$1"
    cat <<'E'
. "$(dirname "$0")/.iq_common"
iq_log "$@"
iq_route "$@" && exit 0
iq_next || exit 0
iq_exit_line
printf '%s\n' "$LINE"
E
  } >"$STUB_BIN/$1"
}

_stubs_write_claude() {
  cat >"$STUB_BIN/claude" <<'E'
#!/usr/bin/env bash
NAME=claude
. "$(dirname "$0")/.iq_common"
if [[ "${1:-}" == auth ]]; then
  jq -nc --arg m "$(cat "$IQ_STUB_DIR/claude.auth" 2>/dev/null || echo claude.ai)" '{authMethod:$m}'
  exit 0
fi
iq_log "$@"
jq -nc --arg s "$(cat "$IQ_STUB_DIR/claude.keysource" 2>/dev/null || echo none)" \
  '{type:"system",subtype:"init",apiKeySource:$s}'
LINE=""
iq_next
iq_exit_line
if [[ "$LINE" == @limit* ]]; then
  jq -nc '{type:"result",is_error:true,result:"You'"'"'ve hit your session limit",session_id:"s1"}'
  exit 1
fi
[[ -z "$LINE" ]] && LINE='no outcome here'
jq -nc --arg r "$(printf '%b' "$LINE")" \
  '{type:"result",result:$r,session_id:"s1",permission_denials:[]}'
E
}

_stubs_write_date() {
  cat >"$STUB_BIN/date" <<'E'
#!/usr/bin/env bash
NAME=date
. "$(dirname "$0")/.iq_common"
args="$*"
if [[ "$args" == "+%u" ]]; then echo "${IQ_STUB_WEEKDAY:-3}"; exit 0; fi
if [[ "$args" == *-v+2d* ]]; then
  if [[ "$args" == *"-v2H -v0M -v0S +%s"* ]]; then echo "${IQ_STUB_MONDAY:-3000}"; else echo 0; fi
  exit 0
fi
if [[ "$args" == *-v+1d* ]]; then echo "${IQ_STUB_NEXTDAY:-2000}"; exit 0; fi
if [[ "$args" =~ -v([0-9]+)H ]]; then
  echo $(( ${IQ_STUB_CUTOFF_BASE:-1000} + 10#${BASH_REMATCH[1]} )); exit 0
fi
if [[ "$args" == "+%s" ]] && iq_next; then
  iq_exit_line
  printf '%s\n' "$LINE"; exit 0
fi
exec /bin/date "$@"
E
}
