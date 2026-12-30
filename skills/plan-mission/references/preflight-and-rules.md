# Pre-flight, operational readiness and rules

Linked from `skills/plan-mission/SKILL.md`. Holds the Phase 8 checklist, the
Phase 4 question groups, and the Rules, Document hygiene and Model Routing
sections.

## Phase 8 checklist

Before handing off, verify:

- [ ] Every file in every task's write-set exists (Modify) or its parent
      directory exists (Create)
- [ ] The test command runs successfully right now (baseline green)
- [ ] The lint command runs successfully right now (baseline clean)
- [ ] The feature branch doesn't already exist
- [ ] No uncommitted changes in the working tree that would interfere
- [ ] Every task spec includes observability requirements (even "N/A")
- [ ] Every task spec includes rollback classification
- [ ] Any Irreversible change has explicit user acknowledgement recorded
      in `decisions.md`

Report results as one line per checklist item: `[x]`/`[ ]` + command +
result; no prose before or after. If anything fails, fix it or flag it. If
the test or lint baseline is red: stop, show the failing output, and ask the
user to (1) fix first, or (2) record it as a known baseline in
`decisions.md` with the exact failing test names so the executor's gate can
tell old from new failures. Never proceed silently.

### Creating the issues

Interactive runs only, after the checklist passes and only for the tree the
user approved in Phase 5. Follow
`~/.claude/docs/reference/issue-tracking.md`:

1. Skip any row that already has a number in `.plan-mission-progress.md`.
2. Create the rest, parents first. After each one, write its number to the
   progress file.
3. Put the numbers in the brief's `## GitHub issues` table and in the task
   specs.
4. If `gh` fails, keep the progress file, list the issues not created, and let
   the user choose to retry or to go ahead without them.

### Hand-off

In unattended mode, finish with the [Reporting](unattended-mode.md#reporting) line instead.
Otherwise, print the path to the generated brief, link the epic or issues, and
tell the user:

> Mission brief ready at `plans/[name]/README.md`.
> To start autonomous execution:
> 1. `~/.claude/hooks/autonomous-toggle.sh on .`
> 2. "Execute the mission brief at plans/[name]/README.md"
> Recommended execution model: `fable` (long-horizon, native 1M context).
> Note: the interactive planning phases you just went through (Phases 1-6, 8) ran on this session's `opus` model — this recommendation covers autonomous mission execution only.

## Phase 4 operational readiness questions

**Observability**
- What are the SLIs for this feature? (rate, error rate, latency
  for each key operation)
- What are the alert thresholds — i.e. what value of each SLI means
  "this is broken"?
- What traces need instrumentation? (every new service call, every
  background job)
- Is there an existing dashboard to update, or does one need to be
  created?

**Rollback strategy**
Classify the change as one of:
- **Reversible** — can be rolled back by reverting the deploy
- **Reversible with migration** — can be rolled back, but requires
  a compensating data migration
- **Irreversible** — cannot be rolled back once deployed to production

If Irreversible: flag it as a mission brief constraint and require
explicit user acknowledgement before proceeding.

**Scalability envelope**
- What is the expected load at launch? At 10x?
- Is there a component that becomes a bottleneck before 10x? (DB
  query, cache miss, external API rate limit, lock contention?)
- Is the feature gated behind a flag for gradual rollout?

**On-call story**
- What are the 2–3 most likely production failure modes?
- For each: how does an on-call engineer detect it (metric, log
  pattern, alert)? What is the immediate mitigation?
- Does this require a new runbook entry or `// on-call:` comment?

**Backwards compatibility**
- Does this change any API contract (request shape, response shape,
  status codes, field semantics)?
- Does this change any data schema visible to consumers?
- If yes: what is the migration strategy? (versioning, dual-write,
  deprecation period, coordinated deploy?)

## Rules

- Never skip a user confirmation step. Phases 2, 3, 4, 5, and 6
  each require explicit user approval. The only exception is an explicit
  `--unattended` run, which records each decision instead.
- If the user changes a decision, propagate the change to all
  affected tasks before moving forward.
- Keep task granularity small: one task is 5-15 minutes of AI work;
  split anything larger.
- Tests are part of the task: a task that writes `confirm.js` also
  writes `confirm.test.js`.
- Use the project's existing patterns (vitest not jest, snake_case not
  camelCase, if that is what the project uses).

## Document hygiene

Full rules (file length limits, front-loading, PlantUML usage,
one-concept-per-file, README as index not dump, directory nesting)
are in
[brief-structure.md#document-hygiene](brief-structure.md#document-hygiene).
They apply to every file generated in the plan directory during
Phase 7.

## Model Routing

The general model-alias table (which alias maps to which model, and when to
use each) lives in `~/.claude/rules/model-routing.md` — do not duplicate it
here. Use these phase-specific defaults when invoking agents during brief
generation:

| Phase | Task | Model |
|-------|------|-------|
| Brief execution (autonomous) | Long-horizon autonomous execution (this brief) | `fable` — native 1M context; use via autonomous-toggle |
| Phase 3 | Architecture decisions (multiple competing trade-offs) | Opus, effort `xhigh` (pass `effort: "xhigh"` on the Agent call when delegating Phase 3/5) |
| Phase 4 | Operational readiness questions | Sonnet |
| Phase 5 | Task decomposition | Opus, effort `xhigh` (pass `effort: "xhigh"` on the Agent call when delegating Phase 3/5) |
| Phase 7 | Brief file generation (mechanical writing) | Sonnet |

Phase 3/5 routing rationale: see `~/.claude/rules/model-routing.md`.
