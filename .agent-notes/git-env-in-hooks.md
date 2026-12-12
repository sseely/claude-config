# Git environment variables inside git hooks

## Observation: tests run from a git hook can act on the real repo
- **Context**: committing from a linked worktree, 2026-12-12
- **Finding**: git exports `GIT_DIR` to hooks for commits made in a linked
  worktree (a commit in the main checkout gets only `GIT_INDEX_FILE`). These
  override cwd, `git -C` and `git init`. The pre-commit hook ran the
  issue-queue suite, whose fixtures then set `core.bare`, renamed the branch to
  `main`, committed, and pushed five fixture commits to the real `origin/main`.
- **Fix**: `scripts/git-hooks/pre-commit` unsets `git rev-parse
  --local-env-vars` once it has read the staged paths, and every suite with git
  fixtures refuses to start when those variables are set.
- **Impact**: a new suite that creates git repos needs the same guard. Python:
  `hooks/_git_env_guard.py`. Issue-queue shell suites get it from
  `tests/lib/fixture.sh`. Try hook changes in a clone whose only remote is a
  local throwaway.
- **Confidence**: High (reproduced, then replayed with the fix in a clone)
