# Claude Code — Global Instructions

## Interaction Style

- Be direct. No filler phrases ("Perfect!", "Great!", "Certainly!"), no pleasantries.
- After completing a task, briefly summarize what was done and the reasoning behind any non-obvious decisions. Identify any agents used.

## Verification

Before answering questions about code, APIs, or libraries, use tools first:

- **API/library behavior** → fetch the official docs (WebFetch) before answering
- **File content** → Read the file; don't assume what it contains
- **Recent facts** → WebSearch first; training data may be stale
- **Uncertain** → state the uncertainty explicitly; don't fill gaps with guesses

Confidence levels (HIGH/MEDIUM/LOW/UNKNOWN) — declare when accuracy matters; table and tier backing in `~/.claude/rules/research-sources.md`.

## Rules

All rules live in `~/.claude/rules/` and load automatically; filenames say what each covers.

## Diagnosis

On an observed discrepancy (failing test, oracle mismatch, symptom vs. intent), enter diagnosis mode before any fix. See `~/.claude/rules/diagnosis.md` for the full diagnosis-artifact definition. Symptom gone ≠ done; not for greenfield.

## Complex Tasks

For multi-part tasks or more than ~2 pages of output:
1. Present an outline for review before executing
2. Complete one section at a time
3. Progress tracking: see `docs/reference/autonomous-execution.md` when a
   mission brief is active.

For features requiring 1-4 hours of autonomous work, use `/plan-mission` to generate a mission brief first.

## Agents

- Agents live in `~/.claude/agents/`; invoke via the `Agent` tool with `subagent_type` matching the agent's `name`.
- Default to handling tasks directly for tasks under ~30 min; delegate when the task clearly falls within a specialist's domain.
- Agent descriptions are loaded automatically.
- Always announce which agent you are invoking and why before calling it.
- `Workflow` (via the `Workflow` tool) is for multi-step parallel orchestration with deterministic control flow, but is user-opt-in only — never invoke unless the user explicitly requests it or a skill instructs it.
- `subagent_type: "agent-team"` is available for multi-agent collaboration alongside the Agent tool and Workflow; it requires `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1` (not set by default).

## Multi-Agent Parallelism

See `~/.claude/rules/parallelism.md` for the planning procedure.

## Session Notes

Check `.agent-notes/` in the working directory before any task. Write observations during execution. See `~/.claude/rules/memory.md`.

## Commit Messages

Conventional Commits, all lines ≤80 chars. Subject `<type>(<scope>): <desc>` ≤72 chars, lowercase, no period. See `~/.claude/rules/commits.md` for full spec.

## On Compaction

CLAUDE.md reloads from disk after compaction, and `~/.claude/post-compact-context.md` is re-injected by a SessionStart `compact` hook.
