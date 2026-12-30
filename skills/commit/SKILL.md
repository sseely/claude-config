---
name: commit
description: Stage and commit changes following Conventional Commits. Use when ready to commit — do not invoke automatically.
disable-model-invocation: true
allowed-tools: Bash
---

Stage and commit changes following Conventional Commits.

## Steps

1. Run `git status` to see what's changed. If nothing is staged or modified, stop and report. If anything is already staged, commit exactly the staged set and do not add other files unless the user asks.
2. If nothing is staged, stage the specific changed files with `git add` (never `-A`); if something is staged, skip this step. Do not stage `.env`, credentials, or secrets.
3. Run `git diff --cached --stat` to see the scope of exactly what will be committed (`git diff --stat HEAD` mixes staged and unstaged changes).
4. Draft a commit subject following Conventional Commits — see
   `~/.claude/rules/commits.md` for the type list, subject format, and
   character limits.
5. Commit using a heredoc to preserve formatting:

```bash
git commit -m "$(cat <<'EOF'
<subject line>

<body — required per Rules below; omit only when none applies>

<Co-Authored-By trailer: the attribution line from the session's harness reminder>
EOF
)"
```

6. Run `git status` to confirm the commit succeeded.
7. If a pre-commit hook fails, the commit did not happen: fix the reported problem, re-stage, and make a new commit. Never `--amend` and never `--no-verify`.

## Rules

- Never use `--no-verify`
- Never amend an existing commit — always create a new one
- Never commit `.env`, credentials, or binary blobs
- Keep the harness-default `Co-Authored-By:` trailer unless the repo says otherwise (`rules/commits.md`)
- Body is required (`rules/commits.md`) when the change touches more than 3 files, is security-related, is breaking, or has a non-obvious design decision; wrap at 80 chars and explain why, not what
