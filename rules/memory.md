# Agent Memory System

`.agent-notes/` (per project) is the committed, cross-session handoff.
Built-in auto memory (`autoMemoryEnabled`) is machine-local and
Claude-managed; do not duplicate content between them.

## Before Starting Any Task

Read `.agent-notes/`; treat each entry as a claim and check it against
current source before acting on it. Mark superseded notes; delete those whose
reason no longer holds. State what you found and how it affects your approach.

## During Task Execution

Write to `.agent-notes/{task-id}.md` (mission-brief task ID in autonomous
mode; a short topic slug like `auth-bug-2026-05` otherwise) when you find:

- Unexpected behavior in code, APIs, or infrastructure, incl. API usage
  diverging from documentation
- Undocumented conventions or implicit patterns
- Dependency quirks, version gotchas, compatibility issues
- Configuration deviating from defaults or documentation
- Error patterns and their root causes
- Performance characteristics observed during execution

Entry template (factual only; no opinions or speculation):

```markdown
## Observation: {short title}
- **Context**: What you were doing when you found this
- **Finding**: What you discovered
- **Impact**: Why this matters for future work
- **Confidence**: High / Medium / Low
```

After the task: review this session's notes; if none, confirm no novel
discoveries. Do not write task-specific context, temporary state, or anything
derivable from source/docs or `git log`; detail: `~/.claude/docs/reference/memory.md`.
