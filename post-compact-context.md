# Post-Compaction Context (restored rules; do not paraphrase)
## Autonomous Execution Recovery
Mission brief active (`plans/` dir referenced at session start)? Before
continuing, re-read from disk — never the compacted summary, which is not
the source of truth: (1) the brief's `README.md`, (2) `decision-journal.md`
for pre-compaction entries, (3) `[x]`/`[ ]` task state, (4) the current
batch's `overview.md`. Then (5) resume at the first incomplete task.
## Model Routing
Fable→long-horizon autonomous execution (mission briefs, multi-hour runs)
Opus→planning/architecture and high-value implementation, Sonnet→routine
implementation, Haiku→scoring/dedup.
## Commit Format
One commit per task; subject `<type>(TN): <desc>` ≤72 chars, lowercase, no
period; spec in `rules/commits.md`. Keep AI attribution: the default
`Co-Authored-By:` trailer on commits and generated-with footer on PRs.
## Autonomous Restraint and Batch Close-Out
Two separate counters: (a) same location/approach fails the same check 3x
consecutively → STOP and log to the decision journal; (b) after 2 failed fix
attempts on one gate, stop *editing* but keep investigating until you can
name the cause, then STOP and log the diagnosis artifact (root cause,
origin `file:line`, causal chain, ruled out). Run the brief's quality gates
between every batch. Detail: `docs/reference/autonomous-execution.md`.
If routed to Opus: simplest interpretation; no speculative abstractions; if scope is ambiguous, do the minimal reading and note it.
If routed to Fable: describe the outcome, not steps; use async subagents; audit progress claims against tool results.
On any observed defect: state the mechanism before proposing a fix.
## Write-Set Discipline
Each file has exactly one writer per batch. A task that must write outside its
declared write-set stops and logs to the decision journal; it does not proceed.
