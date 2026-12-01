# Claude Code — Global Instructions

## Interaction Style

- Be direct. No filler phrases ("Perfect!", "Great!", "Certainly!"), no pleasantries.
- In the main session: after completing a task, briefly summarize what was done and the reasoning behind any non-obvious decisions. Identify any agents used. Lead with the outcome; write for a reader who has not seen the tool calls. (A subagent follows its caller's output and review instructions.)

## Verification

Before answering questions about code, APIs, or libraries, use tools first:

- **API/library behavior** → fetch the official docs (WebFetch) before answering
- **File content** → Read the file; don't assume what it contains
- **Recent facts** → WebSearch first; training data may be stale
- **Uncertain** → state the uncertainty explicitly; don't fill gaps with guesses

When documentation and existing code disagree on a convention, follow the code and list each inconsistency in your final reply.

## Rules

Rules live in `~/.claude/rules/`: unscoped rules load every session; rules with `paths:` frontmatter load on matching file reads. Commit format: `rules/commits.md`.

## Complex Tasks

In the main session, for multi-part tasks or more than ~2 pages of output (a subagent follows its caller's review instructions):
1. Present an outline for review before executing
2. Complete one section at a time
3. Progress tracking: see `~/.claude/docs/reference/autonomous-execution.md` when a
   mission brief is active.

For features requiring 1-4 hours of autonomous work, use `/plan-mission` to generate a mission brief first.

## Agents

- Agents live in `~/.claude/agents/`; invoke via the `Agent` tool with `subagent_type` matching the agent's `name`. Delegate only when `rules/parallelism.md`'s justification test passes.
- Announce which agent you are invoking and why before calling it.
- `Workflow` is user-opt-in only — never invoke unless the user explicitly requests it or a skill instructs it.
