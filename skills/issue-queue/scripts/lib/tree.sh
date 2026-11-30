#!/usr/bin/env bash
# Queue tree: preparation, dirtiness policy and landing verification.
# The tree is the repo itself (QUEUE_DIR empty, "in place") or a worktree at
# QUEUE_DIR. Source this file; it has no top-level side effects.
#
# Expects from env.sh / config: IQ_REPO_DIR, WORK_BRANCH, QUEUE_DIR (may be
# empty), WORKTREE_LINKS (array, may be empty), EXEC_ALLOWED_UNTRACKED (ERE on
# porcelain paths, may be empty; {mission} -> brief name), say(),
# EXIT_BLOCKED, and halt_mission <issue> <reason> (used by verify_landed only).

TREE_PROGRESS_PATTERN='^\?\? \.plan-mission-progress\.md$'
TREE_UNTRACKED_PREFIX='^\?\? '
TREE_MAIN_REF=origin/main
TREE_MISSION_TOKEN='{mission}'
TREE_NEVER_MATCH='^$'
TREE_BRIEF_FILE=/README.md

# tree_dir -> the directory the queue works in
tree_dir() { printf '%s\n' "${QUEUE_DIR:-$IQ_REPO_DIR}"; }

_tree_in_place() { [[ -z "${QUEUE_DIR:-}" ]]; }

_tree_ere_escape() { printf '%s' "$1" | sed 's/[][\.*^$+?(){}|]/\\&/g'; }

# _tree_join_alt <ere>... -> "a|b" of the non-empty arguments
_tree_join_alt() {
  local out="" part
  for part in "$@"; do
    [[ -n "$part" ]] || continue
    out="${out:+$out|}$part"
  done
  printf '%s\n' "$out"
}

# tree_links_pattern -> ERE matching the porcelain lines of the link entries
tree_links_pattern() {
  local name alts=()
  for name in ${WORKTREE_LINKS[@]+"${WORKTREE_LINKS[@]}"}; do
    alts+=("$(_tree_ere_escape "$name")")
  done
  if [[ ${#alts[@]} -eq 0 ]]; then
    printf '%s\n' "$TREE_NEVER_MATCH"
    return 0
  fi
  local joined
  joined="$(IFS='|'; printf '%s' "${alts[*]}")"
  printf '%s(%s)$\n' "$TREE_UNTRACKED_PREFIX" "$joined"
}

# allowed_untracked <brief> -> ERE (possibly empty) of untracked porcelain
# lines allowed besides links and the progress file: the brief's own directory
# plus EXEC_ALLOWED_UNTRACKED with {mission} replaced. <brief> is the brief
# path (plans/<x>/README.md) or empty, in which case nothing is allowed.
allowed_untracked() {
  local brief="${1:-}" dir mission custom=""
  [[ -n "$brief" ]] || return 0
  dir="${brief%"$TREE_BRIEF_FILE"}"
  dir="${dir%/}"
  mission="$(basename "$dir")"
  if [[ -n "${EXEC_ALLOWED_UNTRACKED:-}" ]]; then
    custom="${EXEC_ALLOWED_UNTRACKED#^}"
    custom="${custom//"$TREE_MISSION_TOKEN"/$(_tree_ere_escape "$mission")}"
  fi
  printf '%s(%s)\n' "$TREE_UNTRACKED_PREFIX" \
    "$(_tree_join_alt "$(_tree_ere_escape "$dir")/" "$custom")"
}

# tree_dirty_report [brief] -> porcelain lines that make the tree dirty
# (empty when clean). Untracked files are listed one by one: porcelain
# otherwise collapses an untracked directory, which an allow pattern cannot
# match.
tree_dirty_report() {
  local pattern
  pattern="$(_tree_join_alt "$TREE_PROGRESS_PATTERN" "$(tree_links_pattern)" \
    "$(allowed_untracked "${1:-}")")"
  git -C "$(tree_dir)" status --porcelain --untracked-files=all |
    grep -Ev "$pattern" || true
}

_tree_branch_exists() {
  git -C "$1" rev-parse --quiet --verify "refs/heads/$WORK_BRANCH" >/dev/null
}

_tree_link_links() {
  local name src dst
  for name in ${WORKTREE_LINKS[@]+"${WORKTREE_LINKS[@]}"}; do
    src="$IQ_REPO_DIR/$name"
    dst="$QUEUE_DIR/$name"
    [[ -e "$src" && ! -e "$dst" && ! -L "$dst" ]] || continue
    ln -s "$src" "$dst"
  done
}

# ensure_worktree: in place, nothing. Otherwise create the worktree on the work
# branch (from origin/main when the branch is missing) once, and link
# WORKTREE_LINKS whether or not the worktree already existed.
ensure_worktree() {
  _tree_in_place && return 0
  if [[ ! -e "$QUEUE_DIR/.git" ]]; then
    git -C "$IQ_REPO_DIR" fetch --quiet origin
    if _tree_branch_exists "$IQ_REPO_DIR"; then
      git -C "$IQ_REPO_DIR" worktree add --quiet "$QUEUE_DIR" "$WORK_BRANCH"
    else
      git -C "$IQ_REPO_DIR" worktree add --quiet -b "$WORK_BRANCH" \
        "$QUEUE_DIR" "$TREE_MAIN_REF"
    fi
    say "created the queue worktree $QUEUE_DIR on $WORK_BRANCH"
  fi
  _tree_link_links
}

_tree_refuse_dirty() {
  local dirty="$1" label="working tree"
  _tree_in_place || label="queue worktree"
  say "blocked: $label is dirty:"
  printf '%s\n' "$dirty"
  exit "$EXIT_BLOCKED"
}

# _tree_stand_on_branch: switch to the work branch; a missing branch (deleted
# after its PR merged, or never created) starts from origin/main. Main is
# never merged.
_tree_stand_on_branch() {
  [[ "$(git branch --show-current)" != "$WORK_BRANCH" ]] || return 0
  if _tree_branch_exists .; then
    git switch --quiet "$WORK_BRANCH"
  else
    git switch --quiet -c "$WORK_BRANCH" "$TREE_MAIN_REF"
    say "started $WORK_BRANCH from $TREE_MAIN_REF"
  fi
}

# prepare_tree [brief]: refuse a dirty tree (exit EXIT_BLOCKED, before any
# session), then stand on the work branch inside the tree (cwd changes to it).
# <brief> is given when executing, empty when planning.
prepare_tree() {
  local dirty
  ensure_worktree
  cd "$(tree_dir)" || return 1
  dirty="$(tree_dirty_report "${1:-}")"
  [[ -z "$dirty" ]] || _tree_refuse_dirty "$dirty"
  git fetch --quiet origin
  _tree_stand_on_branch
}

# verify_landed <issue> <base>: exactly one commit on <base>, on the work
# branch, tree clean apart from links; otherwise halt_mission. Run in the tree.
verify_landed() {
  local branch commits status
  branch="$(git branch --show-current)"
  commits="$(git rev-list --count "$2..HEAD")"
  status="$(git status --porcelain | grep -Ev "$(tree_links_pattern)" || true)"
  if [[ "$branch" != "$WORK_BRANCH" || "$commits" != 1 || -n "$status" ]]; then
    halt_mission "$1" "reported done but left branch '$branch', $commits commits on $2, and tree: $(printf '%s\n' "$status" | head -n 3)"
  fi
}
