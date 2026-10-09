# Multi-Agent Parallelism

Multi-agent orchestration costs ~15× more tokens than single-agent dispatch.
Justify multi-agent when: (1) parallel bottleneck demonstrated,
(2) domain/compliance isolation required, (3) cognitive boundary needed.
Default to single-agent; split only when a specific bottleneck is demonstrated.

Before executing any task involving multiple agents or independent
workstreams, produce an execution plan and present it for review:

**Exception — autonomous mode:** when a mission brief is active
(`plans/` referenced at session start), skip the review step; log the
plan to `decision-journal.md` and proceed immediately.

1. **List the subtasks** — what needs to happen
2. **Mark dependencies** — which subtasks need another's output first
3. **Assign file ownership** — list the files each subtask will write; if
   two agents would write the same file, collapse them into one agent
4. **Batch independent work** — invoke dependency-free subtasks with
   non-overlapping write sets as parallel agent calls in one response
5. **Sequence dependent work** — only after a batch completes, start the
   next dependent batch

**Trigger this planning step when:** more than one file/module needs the
same type of work; a feature spans multiple domains (backend + frontend
+ tests); or a task splits into a research phase and an implementation
phase.

**File ownership rules:**
- Each file may only be written by one agent at a time
- If two planned agents would write the same file, collapse them into a
  single agent with the combined instructions
- Related changes across multiple files that must stay consistent (e.g.,
  an interface change + all its call sites) are one agent, one unit
- Read-only access is unrestricted — multiple agents may read the same
  file concurrently
- A write conflict that can't be resolved by collapsing signals the
  subtasks aren't actually independent — make it a single agent
- Cross-session messaging does not relax any of the above. Two sessions
  on the same repo still need separate worktrees; messaging reports what
  landed, it does not arbitrate writes
- Read-only agents (no Write/Edit) report observations in their hand-back;
  the orchestrator writes them to `.agent-notes/` — they never write notes
  themselves

**Agent prompt structure:** subagents start blank — no history, no
CLAUDE.md, no auto-loaded `rules/` (name the file). Assemble a
self-contained prompt in order: relevant `.agent-notes/` observations,
context, task, write-set, read-set, locked architecture decisions,
interface contracts, quality bar, boundaries, commit format. Never omit
context, task, or write-set. Detail: `docs/reference/agent-prompt-template.md`.

**Default rule:** If subtasks don't share write targets and don't depend
on each other's output, run them in parallel. Don't serialize work that
can be parallelized.

Model routing and Opus/Fable compensation: `rules/model-routing.md`.

## Subagent spawn depth

The default nested spawn depth is **3** (was 1 before v2.1.219): the
default is the thing to watch, not to raise. Cap it with
`CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` when a run must stay predictable
(autonomous execution, token budget, unenumerable third level); `1`
forbids nesting.

`CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS` (default 20) caps simultaneous
subagents per session; lower it with the depth cap when a run must stay
predictable.

## Resumption — terse follow-ups

A subagent that receives a short follow-up ("continue", "now the tests", a
bare filename) treats the brevity as **intentional, not ambiguous**: resume
under the original context, don't restate the plan or ask what was meant,
unless it conflicts with a locked decision.

Resume, do not re-spawn: name every subagent you may follow up with and
continue it with `SendMessage` (names survive completion); a fresh `Agent`
call starts blank. `subagent_type: "fork"` inherits the parent's context.
Other local sessions are independent — separate worktrees, never
orchestration targets. Detail: `docs/reference/parallelism.md`.
