#!/usr/bin/env python3
"""Stop a test suite whose git fixtures would act on the caller's repo.

Git sets GIT_DIR and friends for hooks, and they override both cwd and
`git -C`. A fixture that inherits them commits to the real repo.
"""
import os
import sys

GIT_REPO_VARS = ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR")
REFUSED = 2


def refuse_inherited_git_env() -> None:
    """Exit with status 2 if git would ignore the fixture's own directory."""
    for name in GIT_REPO_VARS:
        if os.environ.get(name):
            print(f"refusing to run: {name} is set, so fixtures would hit a "
                  "real repo", file=sys.stderr)
            sys.exit(REFUSED)
