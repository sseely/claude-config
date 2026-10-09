---
name: commit
description: Stage and commit changes following Conventional Commits. Use when ready to commit — do not invoke automatically.
disable-model-invocation: true
allowed-tools: Bash
---

Stage and commit changes following Conventional Commits.

## Steps

1. Run `git status` to see what's changed. If nothing is staged or modified, stop and report. If anything is already staged, commit exactly the staged set and do not add other files unless the user asks.
2. Run `git diff --stat HEAD` to understand the scope of changes.
3. Draft a commit subject following Conventional Commits — see
   `~/.claude/rules/commits.md` for the type list, subject format, and
   character limits.
4. If nothing is staged, stage the specific changed files with `git add` (never `-A`); if something is staged, skip this step. Do not stage `.env`, credentials, or secrets.
5. Commit using a heredoc to preserve formatting:

```bash
git commit -m "$(cat <<'EOF'
<subject line>

<optional body — see rules/commits.md for wrap width and content>
EOF
)"
```

6. Run `git status` to confirm the commit succeeded.

## Rules

- Never use `--no-verify`
- Never amend an existing commit — always create a new one
- Never commit `.env`, credentials, or binary blobs
- No `Co-Authored-By:` trailer, generated-by footer, or session link (`rules/commits.md`)
- Body is optional but include it for non-trivial changes
