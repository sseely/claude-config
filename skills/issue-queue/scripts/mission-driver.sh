#!/usr/bin/env bash
# Shared issue-queue driver entry. Launched by each project's pointer script,
# which sets MISSION_REPO_DIR and execs this file.
#   mission-driver.sh [next|#<issue>|<mode-word>] [--execute]
# Steps: usage, repo (D1), snapshot + re-exec (D3), config, REQUIRED_FILES,
# lock, cutoff epoch, then run_loop when a lib defines it. The body is one
# function so that bash never reads a half-edited file; the real protection is
# the snapshot copy, which is what runs. See lib/env.sh for the helpers.

# shellcheck source-path=SCRIPTDIR
# Literal 64 = EXIT_USAGE: lib/env.sh is not loaded yet at this point.
if ((BASH_VERSINFO[0] < 4)); then
  echo "mission-driver: bash >= 4 is required, found $BASH_VERSION (on macOS: brew install bash)" >&2
  exit 64
fi

set -euo pipefail

load_libs() {
  local lib
  shopt -s nullglob
  for lib in "$IQ_DRIVER_DIR"/lib/*.sh; do
    # shellcheck source=/dev/null
    source "$lib" || {
      echo "mission-driver: cannot load $lib" >&2
      exit 2
    }
  done
  shopt -u nullglob
}

main() {
  IQ_DRIVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  # shellcheck source=lib/env.sh
  source "$IQ_DRIVER_DIR/lib/env.sh" || {
    echo "mission-driver: cannot load $IQ_DRIVER_DIR/lib/env.sh" >&2
    exit 2
  }
  parse_usage "$@"
  env_resolve_repo || exit $?
  if [[ "${IQ_SNAPSHOT:-}" != 1 ]]; then
    snapshot_exec "$@"
  fi
  load_libs
  env_load_config || exit $?
  env_export
  require_files
  mkdir -p "$LOG_DIR"
  acquire_lock
  IQ_CUTOFF_EPOCH="$(next_cutoff_epoch)"
  export IQ_CUTOFF_EPOCH
  say "queue tree $IQ_QUEUE_DIR, branch $IQ_WORK_BRANCH"
  say "no mission starts after $(date -r "$IQ_CUTOFF_EPOCH" '+%a %H:%M')"
  if declare -F run_loop >/dev/null; then
    run_loop
  fi
}

main "$@"
exit
