#!/usr/bin/env bash
# Queue tree: preparation, dirtiness policy and landing verification.
# The tree is the repo itself (QUEUE_DIR empty, "in place") or a worktree at
# QUEUE_DIR. Source this file; it has no top-level side effects.
#
# Expects from env.sh / config: IQ_REPO_DIR, WORK_BRANCH, QUEUE_DIR (may be
# empty), WORKTREE_LINKS (array, may be empty), EXEC_ALLOWED_UNTRACKED (ERE on
# porcelain paths, may be empty; {mission} -> brief name), say(),
# EXIT_BLOCKED, and halt_mission <issue> <reason> (used by verify_landed only).
# A failing `git status` or grep is an error, never a clean tree.

TREE_PROGRESS_PATTERN='^\?\? \.plan-mission-progress\.md$'
TREE_UNTRACKED_PREFIX='^\?\? '
TREE_MAIN_REF=origin/main
TREE_MISSION_TOKEN='{mission}'
TREE_NEVER_MATCH='^$'
TREE_BRIEF_FILE=/README.md
# A hung remote must not hang the queue; a failed fetch only warns (the
# existing origin refs are used).
TREE_FETCH_TIMEOUT=5m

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

# _tree_filter <ere> <lines>: the lines that do not match; grep's "no line"
# (1) is clean, anything above it is an error.
_tree_filter() {
  local rc=0
  [[ -n "$2" ]] || return 0
  grep -Ev -e "$1" <<<"$2" || rc=$?
  ((rc <= 1)) || { echo "tree check failed: grep exited $rc on pattern $1" >&2; return 2; }
}

# tree_dirty_report [brief] -> porcelain lines that make the tree dirty
# (empty when clean; non-zero when git or the pattern fails). Untracked files
# are listed one by one: porcelain otherwise collapses an untracked directory,
# which an allow pattern cannot match.
tree_dirty_report() {
  local pattern status
  pattern="$(_tree_join_alt "$TREE_PROGRESS_PATTERN" "$(tree_links_pattern)" \
    "$(allowed_untracked "${1:-}")")"
  status="$(git -C "$(tree_dir)" status --porcelain --untracked-files=all)" || return 2
  _tree_filter "$pattern" "$status"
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
    say "linked $name into $QUEUE_DIR"
  done
}

# ensure_worktree: in place, nothing. Otherwise create the worktree on the work
# branch (from origin/main when the branch is missing) once, and link
# WORKTREE_LINKS whether or not the worktree already existed.
ensure_worktree() {
  _tree_in_place && return 0
  if [[ ! -e "$QUEUE_DIR/.git" ]]; then
    _tree_fetch "$IQ_REPO_DIR"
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

_tree_fetch() { # <dir>
  timeout "$TREE_FETCH_TIMEOUT" git -C "$1" fetch --quiet origin ||
    say "warning: git fetch origin failed or timed out in $1; using the refs already there"
  return 0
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
    say "switching to $WORK_BRANCH (was $(git branch --show-current))"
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
  dirty="$(tree_dirty_report "${1:-}")" || {
    say "blocked: could not check whether $(tree_dir) is clean"
    exit "$EXIT_BLOCKED"
  }
  [[ -z "$dirty" ]] || _tree_refuse_dirty "$dirty"
  _tree_fetch .
  _tree_stand_on_branch
}

# landing_problem <base>: prints why the landing fails the checks (exactly one
# commit on <base>, on the work branch, tree clean apart from links) and
# returns 1; prints nothing and returns 0 when it passes. Run in the tree.
landing_problem() {
  local branch commits status
  branch="$(git branch --show-current)"
  commits="$(git rev-list --count "$1..HEAD" 2>/dev/null || echo '?')"
  status="$(git status --porcelain)" &&
    status="$(_tree_filter "$(tree_links_pattern)" "$status")" ||
    status='(git status failed)'
  [[ "$branch" == "$WORK_BRANCH" && "$commits" == 1 && -z "$status" ]] && return 0
  printf '%s' "reported done but left branch '$branch', $commits commits on $1, and tree: $(printf '%s\n' "$status" | head -n 3)"
  return 1
}

# verify_landed <issue> <base>: landing_problem, halting the mission on one.
verify_landed() {
  local problem
  problem="$(landing_problem "$2")" || halt_mission "$1" "$problem"
}
