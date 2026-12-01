# Post-Compaction Context (condensed; sources in rules/)
<!-- Code review: idle compaction can fire during long autonomous waits. Revisit if a mission loses state across an idle period. -->
## Autonomous Execution Recovery
Mission brief active (`plans/` dir referenced at session start)? Before
continuing, re-read from disk — never the compacted summary, which is not
the source of truth: (0) `~/.claude/docs/reference/autonomous-execution.md`,
(1) the brief's `README.md`, (2) `decision-journal.md`
for pre-compaction entries, (3) `[x]`/`[ ]` task state, (4) the current
batch's `overview.md`. Then (5) resume at the first incomplete task.
## Autonomous Restraint and Batch Close-Out
Two separate counters: (a) same location/approach fails the same check 3x
consecutively → STOP and log to the decision journal; (b) after 2 failed fix
attempts on one gate, stop *editing*, keep investigating until you can name
the cause, then STOP and log the diagnosis artifact (`rules/diagnosis.md`).
Run the brief's quality gates between every batch.
## Write-Set Discipline
Each file has exactly one writer per batch. A task that must write outside its
declared write-set stops and logs to the decision journal; it does not proceed.
