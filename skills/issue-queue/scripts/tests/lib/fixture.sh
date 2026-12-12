#!/usr/bin/env bash
# Temp git fixtures for issue-queue suites. Source this file (it sources
# stubs.sh from its own directory, so "$IQ_TEST_LIB" must hold both).
#
#   fixture_repo inplace|worktree [P|D|E]
#       creates ROOT (mktemp), a bare ORIGIN ($ROOT/origin.git), a clone REPO
#       ($ROOT/repo, one commit on main, pushed), writes
#       $REPO/.claude/issue-queue-custom/config.sh, installs the stubs first on
#       PATH. Exports ROOT, REPO, ORIGIN, QUEUE, IQ_CUSTOM_DIR.
#       Shape default: inplace -> P, worktree -> D. Config shape and queue
#       placement are independent: QUEUE_DIR is empty for inplace and
#       $ROOT/repo-queue for worktree. QUEUE = $REPO (inplace) or that path
#       (worktree; not created, the driver creates it).
#   fixture_cleanup   remove ROOT, restore PATH, unset the exported variables.
#   fixture_gate_json <label-actor> [<edited-at> <editor>]
#       one-line `gh api graphql` answer for plan.sh's verify_issue_body: an
#       older queue:ready LabeledEvent by FIXTURE_OTHER_LOGIN, then the newest
#       one by <label-actor> at FIXTURE_LABEL_TIME; the body's last edit is
#       <edited-at> by <editor>, or none when omitted.
# Shapes (decisions.md "Contract: config.sh"):
#   P  branch feature/parity-queue, cutoff 2, no links/policy/settings,
#      untracked ERE ^\.agent-notes/[^/]+\.md$
#   D  chore/issue-queue, cutoff 22, settings, 1 policy file, links node_modules
#   E  chore/issue-queue, cutoff 2, settings, 2 policy files, links node_modules
#      .tools, EXEC_TIMEOUT 24h, untracked ^\.agent-notes/{mission}-planning\.md$
# Settings/policy/rulings files named by D/E are created empty in REPO.

# An inherited GIT_DIR (git sets it for hooks) beats `git -C`, so these fixtures
# would commit to the caller's repo and push to its remote. Refuse instead.
for _git_var in GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR; do
  if [[ -n "${!_git_var:-}" ]]; then
    echo "refusing to run: $_git_var is set, so fixtures would hit a real repo" >&2
    return 2
  fi
done
unset _git_var

FIXTURE_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR
# shellcheck source=stubs.sh
source "$FIXTURE_LIB_DIR/stubs.sh"

FIXTURE_QUEUE_NAME=repo-queue
FIXTURE_SETTINGS=.claude/queue-settings.json
FIXTURE_POLICY=.claude/queue-policy.md
FIXTURE_RULINGS=.claude/queue-rulings.md
FIXTURE_LABEL_TIME=2026-11-30T10:00:00Z
FIXTURE_OLD_LABEL_TIME=2026-11-29T10:00:00Z
FIXTURE_OTHER_LOGIN=someone-else

fixture_gate_json() {
  jq -nc --arg actor "$1" --arg at "${2:-}" --arg editor "${3:-}" \
    --arg t "$FIXTURE_LABEL_TIME" --arg old "$FIXTURE_OLD_LABEL_TIME" \
    --arg other "$FIXTURE_OTHER_LOGIN" '
    def ev($when; $name; $who): {createdAt: $when, label: {name: $name}, actor: {login: $who}};
    {data: {repository: {issue: {
      lastEditedAt: (if $at == "" then null else $at end),
      editor: (if $editor == "" then null else {login: $editor} end),
      timelineItems: {nodes: [ev($old; "queue:ready"; $other), ev($old; "bug"; $actor),
        ev($t; "queue:ready"; $actor)]}}}}}'
}

fixture_repo() {
  local placement="$1" shape="${2:-}"
  [[ -n "$shape" ]] || { [[ "$placement" == inplace ]] && shape=P || shape=D; }
  ROOT="$(mktemp -d)"
  ORIGIN="$ROOT/origin.git"
  REPO="$ROOT/repo"
  stubs_install
  _fixture_init_git
  IQ_CUSTOM_DIR="$REPO/.claude/issue-queue-custom"
  mkdir -p "$IQ_CUSTOM_DIR/scripts"
  local qdir=""
  QUEUE="$REPO"
  if [[ "$placement" == worktree ]]; then
    qdir="$ROOT/$FIXTURE_QUEUE_NAME"; QUEUE="$qdir"
  fi
  _fixture_config "$shape" "$qdir" >"$IQ_CUSTOM_DIR/config.sh"
  _fixture_touch_files "$shape"
  export ROOT REPO ORIGIN QUEUE IQ_CUSTOM_DIR
}

fixture_cleanup() {
  [[ -n "${ROOT:-}" ]] && rm -rf "${ROOT:?}"
  stubs_remove
  unset ROOT REPO ORIGIN QUEUE IQ_CUSTOM_DIR
}

_fixture_init_git() {
  git init -q --bare -b main "$ORIGIN"
  git clone -q "$ORIGIN" "$REPO" 2>/dev/null
  git -C "$REPO" config user.email t@example.com
  git -C "$REPO" config user.name t
  git -C "$REPO" config commit.gpgsign false
  echo base >"$REPO/file"
  git -C "$REPO" add file
  git -C "$REPO" commit -qm 'chore: base'
  git -C "$REPO" branch -M main
  git -C "$REPO" push -q origin main
  # as the real projects ignore their local tooling
  printf '.claude/\nnode_modules\n.tools\n' >>"$REPO/.git/info/exclude"
}

_fixture_touch_files() {
  [[ "$1" == P ]] && return 0
  : >"$REPO/$FIXTURE_SETTINGS"
  : >"$REPO/$FIXTURE_POLICY"
  [[ "$1" == E ]] && : >"$REPO/$FIXTURE_RULINGS"
  return 0
}

_fixture_config() { # shape queue-dir -> config.sh text on stdout
  local shape="$1" qdir="$2"
  case "$shape" in
    P) _fixture_config_p "$qdir" ;;
    D) _fixture_config_d "$qdir" ;;
    E) _fixture_config_e "$qdir" ;;
    *) echo "fixture: unknown shape $shape" >&2; return 1 ;;
  esac
}

_fixture_config_p() {
  cat <<E
WORK_BRANCH=feature/parity-queue
QUEUE_DIR='$1'
CUTOFF_HOUR=2
EXEC_ALLOWED_UNTRACKED='^\\.agent-notes/[^/]+\\.md\$'
E
}

_fixture_config_d() {
  cat <<E
WORK_BRANCH=chore/issue-queue
QUEUE_DIR='$1'
CUTOFF_HOUR=22
SETTINGS_FILE=$FIXTURE_SETTINGS
POLICY_FILES=($FIXTURE_POLICY)
WORKTREE_LINKS=(node_modules)
EXEC_ALLOWED_UNTRACKED=
E
}

_fixture_config_e() {
  cat <<E
WORK_BRANCH=chore/issue-queue
QUEUE_DIR='$1'
CUTOFF_HOUR=2
EXEC_TIMEOUT=24h
SETTINGS_FILE=$FIXTURE_SETTINGS
POLICY_FILES=($FIXTURE_POLICY $FIXTURE_RULINGS)
WORKTREE_LINKS=(node_modules .tools)
EXEC_ALLOWED_UNTRACKED='^\\.agent-notes/{mission}-planning\\.md\$'
E
}
