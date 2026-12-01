# Copy notice

`skills/code-review/` here is a copy of `~/.claude/skills/code-review/`
(`SKILL.md` and `references/`; the skill's own `evals/` is not copied), taken
2026-11-30 at the state after T17 (commit c4752cc).

Why a copy and not a symlink: `claude plugin validate` (2.1.333) does not read
symlinked components ("1 entry here is a symlink and was not read"), so a
symlink leaves the skill unvalidated and "Provides" empty.

Drift risk: the copy does not follow later edits to the source skill. Check
before trusting a result:

    diff -r skills/code-review/SKILL.md evals/plugin-eval/code-review/skills/code-review/SKILL.md
    diff -r skills/code-review/references evals/plugin-eval/code-review/skills/code-review/references
